//! Making archives.
use std::fs::File;
use std::io::{self, BufWriter, Read, Seek, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::Ordering::Relaxed;
use std::time::UNIX_EPOCH;

use serde::Deserialize;
use sha2::Digest;
use walkdir::WalkDir;

use crate::job::{Fail, Job, MOBILE, Res, Track, fail, threads};
use crate::keys::{self, PublicKey};
use crate::paths::Draft;
use crate::sealed::{HashWriter, SIGNATURE, Signed};

#[derive(Deserialize, Clone, Copy, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Level {
    Fast,
    Normal,
    Max,
}

#[derive(Deserialize, Default)]
#[serde(rename_all = "snake_case")]
pub enum Lock {
    #[default]
    None,
    Password(String),
    /// Opens for `to` and for the sender, nobody else.
    Person { to: String, me: String },
}

pub struct Item {
    pub path: PathBuf,
    pub name: String,
    pub dir: bool,
    pub size: u64,
}

pub struct Listing {
    pub items: Vec<Item>,
    /// Links and special files, which are left out.
    pub skipped: Vec<String>,
    pub bytes: u64,
}

/// Lists everything to pack before the archive exists, so it cannot pack itself.
pub fn collect(inputs: &[PathBuf], job: &Job) -> Res<Listing> {
    let mut l = Listing { items: vec![], skipped: vec![], bytes: 0 };
    let mut tops = std::collections::HashSet::new();
    for input in inputs {
        let base = input.file_name().map(|n| n.to_string_lossy().into_owned());
        let base = base.unwrap_or_else(|| "files".into());
        // Two chosen files may have the same name in different folders.
        let (stem, ext) = crate::paths::split_ext(&base);
        let top = std::iter::once(base.clone())
            .chain((2..).map(|n| format!("{stem} ({n}){ext}")))
            .find(|n| tops.insert(n.to_lowercase()))
            .unwrap();
        for e in WalkDir::new(input).sort_by_file_name() {
            job.check()?;
            let e = e.map_err(|e| Fail::from(io::Error::from(e)))?;
            let rel = e.path().strip_prefix(input).unwrap_or(Path::new(""));
            let mut name = top.clone();
            for c in rel.components() {
                name.push('/');
                name.push_str(&c.as_os_str().to_string_lossy());
            }
            // A link chosen by hand is followed; links found inside folders are not.
            let meta = if e.depth() == 0 { e.path().metadata()? } else { e.path().symlink_metadata()? };
            if !meta.is_dir() && !meta.is_file() {
                l.skipped.push(name);
                continue;
            }
            let size = if meta.is_file() { meta.len() } else { 0 };
            l.bytes += size;
            l.items.push(Item { path: e.path().to_owned(), name, dir: meta.is_dir(), size });
        }
    }
    if l.items.is_empty() {
        return fail("empty", "nothing to compress");
    }
    Ok(l)
}

/// Already compressed; trying again only costs time.
fn dense(name: &str) -> bool {
    let ext = name.rsplit('.').next().unwrap_or("").to_ascii_lowercase();
    const D: &[&str] = &[
        "jpg", "jpeg", "png", "webp", "gif", "heic", "heif", "avif", "mp4", "m4v", "mov", "mkv", "webm", "avi", "3gp", "mp3", "m4a",
        "aac", "ogg", "opus", "flac", "wma", "wmv", "zip", "7z", "rar", "gz", "xz", "zst", "bz2", "ingun", "docx", "xlsx", "pptx",
        "odt", "ods", "odp", "apk", "jar", "epub", "woff", "woff2",
    ];
    D.contains(&ext.as_str())
}

pub struct Made {
    pub path: PathBuf,
    pub from: u64,
    pub to: u64,
    pub skipped: Vec<String>,
}

pub fn pack(inputs: &[PathBuf], output: &Path, format: &str, level: Level, lock: &Lock, job: &Job) -> Res<Made> {
    if matches!(lock, Lock::Password(p) if p.is_empty()) {
        return fail("need_password", "");
    }
    let l = collect(inputs, job)?;
    job.total.store(l.bytes, Relaxed);
    let (draft, file) = Draft::new(output)?;
    let mut out = BufWriter::with_capacity(1 << 18, file);
    match (format, lock) {
        ("zip", Lock::None | Lock::Password(_)) => out = zip(&l, out, level, lock, job)?,
        ("7z", Lock::None | Lock::Password(_)) => out = seven(&l, out, level, lock, job)?,
        ("ingun", _) => out = ingun(&l, out, level, lock, job)?,
        ("tar", Lock::None) => out = tar(&l, out, job)?,
        ("tar.gz", Lock::None) => {
            let level = [1, 6, 9][level as usize];
            out = tar(&l, flate2::write::GzEncoder::new(out, flate2::Compression::new(level)), job)?.finish()?;
        }
        ("tar.xz", Lock::None) => {
            let stream = liblzma::stream::MtStreamBuilder::new()
                .preset(lzma_level(level))
                .threads(threads() as u32)
                .check(liblzma::stream::Check::Crc64)
                .encoder()
                .map_err(io::Error::from)?;
            out = tar(&l, liblzma::write::XzEncoder::new_stream(out, stream), job)?.finish()?;
        }
        ("tar.zst", Lock::None) => out = tar(&l, zstd_writer(out, level)?, job)?.finish()?,
        _ => return fail("unsupported", "this format cannot be locked that way"),
    }
    let file = out.into_inner().map_err(|e| e.into_error())?;
    file.sync_all()?;
    let to = file.metadata()?.len();
    drop(file);
    job.check()?;
    Ok(Made { path: draft.keep()?, from: l.bytes, to, skipped: l.skipped })
}

fn lzma_level(level: Level) -> u32 {
    // Preset 9 needs hundreds of megabytes per thread, too much for a phone.
    [1, 6, if MOBILE { 7 } else { 9 }][level as usize]
}

fn zstd_writer<'a, W: Write>(out: W, level: Level) -> io::Result<zstd::Encoder<'a, W>> {
    let mut z = zstd::Encoder::new(out, [3, 9, 19][level as usize])?;
    z.multithread(threads() as u32)?;
    z.include_checksum(true)?;
    Ok(z)
}

/// Opens a file for packing. A file that shrinks meanwhile would damage the archive.
fn open<'a>(i: &Item, job: &'a Job) -> io::Result<Exact<Track<'a, File>>> {
    job.start(&i.name)?;
    Ok(Exact { inner: job.read(File::open(&i.path)?), left: i.size })
}

struct Exact<R> {
    inner: R,
    left: u64,
}

impl<R: Read> Read for Exact<R> {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        let max = buf.len().min(self.left.min(usize::MAX as u64) as usize);
        if max == 0 {
            return Ok(0);
        }
        let n = self.inner.read(&mut buf[..max])?;
        if n == 0 {
            return Err(io::Error::other("a file changed while it was being compressed"));
        }
        self.left -= n as u64;
        Ok(n)
    }
}

fn mtime(p: &Path) -> Option<u64> {
    Some(p.metadata().ok()?.modified().ok()?.duration_since(UNIX_EPOCH).ok()?.as_secs())
}

fn mode(p: &Path, dir: bool) -> u32 {
    #[cfg(unix)]
    if let Ok(m) = p.metadata() {
        use std::os::unix::fs::PermissionsExt;
        return m.permissions().mode() & 0o777;
    }
    let _ = p;
    if dir { 0o755 } else { 0o644 }
}

fn zip<W: Write + Seek>(l: &Listing, out: W, level: Level, lock: &Lock, job: &Job) -> Res<W> {
    use zip::{AesMode, CompressionMethod as M, write::SimpleFileOptions};
    let bad = |e: zip::result::ZipError| match e {
        zip::result::ZipError::Io(e) => Fail::from(e),
        e => Fail { code: "io", detail: e.to_string() },
    };
    let pass = if let Lock::Password(p) = lock { Some(keys::password(p)) } else { None };
    let mut z = zip::ZipWriter::new(out);
    for i in &l.items {
        let mut o = SimpleFileOptions::default().unix_permissions(mode(&i.path, i.dir)).large_file(i.size >= u32::MAX as u64 - (1 << 24));
        if let Some(t) = mtime(&i.path).and_then(zip_time) {
            o = o.last_modified_time(t);
        }
        if i.dir {
            z.add_directory(&*i.name, o).map_err(bad)?;
            continue;
        }
        o = if dense(&i.name) {
            o.compression_method(M::Stored)
        } else {
            o.compression_method(M::Deflated).compression_level(Some([1, 6, 9][level as usize]))
        };
        if let Some(p) = &pass {
            o = o.with_aes_encryption(AesMode::Aes256, p);
        }
        z.start_file(&*i.name, o).map_err(bad)?;
        io::copy(&mut open(i, job)?, &mut z)?;
    }
    z.finish().map_err(bad)
}

/// ZIP keeps local time without a time zone.
fn zip_time(unix: u64) -> Option<zip::DateTime> {
    use chrono::{Datelike, Local, TimeZone, Timelike};
    let t = Local.timestamp_opt(unix as i64, 0).single()?;
    let (y, mo, d) = (t.year().try_into().ok()?, t.month() as u8, t.day() as u8);
    zip::DateTime::from_date_and_time(y, mo, d, t.hour() as u8, t.minute() as u8, t.second() as u8).ok()
}

fn seven<W: Write + Seek>(l: &Listing, out: W, level: Level, lock: &Lock, job: &Job) -> Res<W> {
    use sevenz_rust2::{ArchiveEntry, ArchiveWriter, encoder_options::*};
    let bad = |e: sevenz_rust2::Error| match e {
        sevenz_rust2::Error::Io(e, _) => Fail::from(e),
        e => Fail { code: "io", detail: e.to_string() },
    };
    let mut z = ArchiveWriter::new(out).map_err(bad)?;
    let lzma = Lzma2Options::from_level_mt(lzma_level(level), threads() as u32, 32 << 20);
    let mut methods = vec![lzma.into()];
    if let Lock::Password(p) = lock {
        methods.insert(0, AesEncoderOptions::new(keys::password(p).as_str().into()).into());
        z.set_encrypt_header(true);
    }
    z.set_content_methods(methods);
    for i in l.items.iter().filter(|i| i.dir || i.size == 0) {
        z.push_archive_entry::<io::Empty>(ArchiveEntry::from_path(&i.path, i.name.clone()), None).map_err(bad)?;
    }
    // Small files share a block, which packs better; big ones get their own.
    let mut block: Vec<&Item> = vec![];
    let mut bytes = 0;
    let mut rest = l.items.iter().filter(|i| !i.dir && i.size > 0).peekable();
    while let Some(i) = rest.next() {
        block.push(i);
        bytes += i.size;
        if bytes < 64 << 20 && block.len() < 4096 && rest.peek().is_some() {
            continue;
        }
        let entries = block.iter().map(|i| ArchiveEntry::from_path(&i.path, i.name.clone())).collect();
        let readers = block.iter().map(|i| Lazy { item: i, job, open: None, over: false }.into()).collect();
        z.push_archive_entries(entries, readers).map_err(bad)?;
        block.clear();
        bytes = 0;
    }
    Ok(z.finish()?)
}

/// Opens its file on first use and closes it at the end, since thousands
/// cannot be open at once.
struct Lazy<'a> {
    item: &'a Item,
    job: &'a Job,
    open: Option<Exact<Track<'a, File>>>,
    over: bool,
}

impl Read for Lazy<'_> {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        if self.over {
            return Ok(0);
        }
        if self.open.is_none() {
            self.open = Some(open(self.item, self.job)?);
        }
        let n = self.open.as_mut().unwrap().read(buf)?;
        if n == 0 && !buf.is_empty() {
            self.open = None;
            self.over = true;
        }
        Ok(n)
    }
}

fn tar_items<W: Write>(l: &Listing, b: &mut tar::Builder<W>, job: &Job) -> Res<()> {
    for i in &l.items {
        // Written by hand to leave out the user's name and number.
        let mut h = tar::Header::new_gnu();
        h.set_mode(mode(&i.path, i.dir));
        h.set_mtime(mtime(&i.path).unwrap_or(0));
        h.set_size(i.size);
        if i.dir {
            h.set_entry_type(tar::EntryType::Directory);
            b.append_data(&mut h, format!("{}/", i.name), io::empty())?;
        } else {
            h.set_entry_type(tar::EntryType::Regular);
            b.append_data(&mut h, &i.name, open(i, job)?)?;
        }
    }
    Ok(())
}

fn tar<W: Write>(l: &Listing, out: W, job: &Job) -> Res<W> {
    let mut b = tar::Builder::new(out);
    tar_items(l, &mut b, job)?;
    Ok(b.into_inner()?)
}

fn ingun<W: Write>(l: &Listing, out: W, level: Level, lock: &Lock, job: &Job) -> Res<W> {
    let mut signer = None;
    let enc = match lock {
        Lock::None => return fail("need_password", "an .ingun file is always locked"),
        Lock::Password(p) => keys::password_lock(p)?,
        Lock::Person { to, me } => {
            let me = keys::unlocked(me)?;
            let mut people = vec![PublicKey::parse(to)?];
            if people[0].text != me.public.text {
                people.push(me.public.clone());
            }
            let enc = age::Encryptor::with_recipients(people.iter().map(|p| &p.lock as _));
            signer = Some((me, people));
            enc.map_err(|e| Fail { code: "internal", detail: e.to_string() })?
        }
    };
    let z = zstd_writer(enc.wrap_output(out)?, level)?;
    let mut b = tar::Builder::new(HashWriter { inner: z, hash: sha2::Sha512::new() });
    tar_items(l, &mut b, job)?;
    if let Some((me, people)) = signer {
        let hash = b.get_ref().hash.clone().finalize();
        let json = serde_json::to_vec(&Signed::new(&hash, &me, &people)).unwrap();
        let mut h = tar::Header::new_gnu();
        h.set_mode(0o644);
        h.set_size(json.len() as u64);
        b.append_data(&mut h, SIGNATURE, &json[..])?;
    }
    Ok(b.into_inner()?.inner.finish()?.finish()?)
}
