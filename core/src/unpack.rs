//! Looking into archives and opening them.
use std::fs::{self, File};
use std::io::{self, BufReader, Read, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::Ordering::Relaxed;

use serde::Serialize;

use crate::job::{Fail, Job, Res, fail};
use crate::keys::{self, PublicKey};
use crate::paths::{DraftDir, free_path, safe_relative};
use crate::sealed::{LagHash, MAGIC, SIGNATURE, Signed};

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Kind {
    Zip,
    Seven,
    Rar,
    Ingun,
    Tar(Squeeze),
    /// One compressed file without a tar inside.
    Single(Squeeze),
}

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Squeeze {
    None,
    Gz,
    Bz2,
    Xz,
    Zst,
}

impl Kind {
    pub fn name(self) -> &'static str {
        use Squeeze::*;
        match self {
            Kind::Zip => "zip",
            Kind::Seven => "7z",
            Kind::Rar => "rar",
            Kind::Ingun => "ingun",
            Kind::Tar(None) => "tar",
            Kind::Tar(Gz) => "tar.gz",
            Kind::Tar(Bz2) => "tar.bz2",
            Kind::Tar(Xz) => "tar.xz",
            Kind::Tar(Zst) => "tar.zst",
            Kind::Single(Gz) => "gz",
            Kind::Single(Bz2) => "bz2",
            Kind::Single(Xz) => "xz",
            Kind::Single(Zst) => "zst",
            Kind::Single(None) => "",
        }
    }
}

fn is_tar(head: &[u8]) -> bool {
    head.len() >= 512 && &head[257..262] == b"ustar"
}

/// Goes by content, since extensions lie.
pub fn detect(path: &Path) -> Res<Kind> {
    let mut head = Vec::new();
    File::open(path)?.take(512).read_to_end(&mut head)?;
    let squeeze = match &head[..] {
        [b'P', b'K', 3, 4, ..] | [b'P', b'K', 5, 6, ..] => return Ok(Kind::Zip),
        [b'7', b'z', 0xBC, 0xAF, 0x27, 0x1C, ..] => return Ok(Kind::Seven),
        [b'R', b'a', b'r', b'!', 0x1A, 7, ..] => return Ok(Kind::Rar),
        h if h.starts_with(MAGIC) => return Ok(Kind::Ingun),
        h if is_tar(h) => return Ok(Kind::Tar(Squeeze::None)),
        [0x1F, 0x8B, ..] => Squeeze::Gz,
        [b'B', b'Z', b'h', ..] => Squeeze::Bz2,
        [0xFD, b'7', b'z', b'X', b'Z', 0, ..] => Squeeze::Xz,
        [0x28, 0xB5, 0x2F, 0xFD, ..] => Squeeze::Zst,
        _ => return fail("unsupported", "unknown kind of file"),
    };
    let mut inner = Vec::new();
    // A damaged start is reported when the file is opened.
    let _ = expand(File::open(path)?, squeeze)?.take(512).read_to_end(&mut inner);
    Ok(if is_tar(&inner) { Kind::Tar(squeeze) } else { Kind::Single(squeeze) })
}

fn expand<'a, R: Read + 'a>(r: R, s: Squeeze) -> io::Result<Box<dyn Read + 'a>> {
    let r = BufReader::with_capacity(1 << 17, r);
    Ok(match s {
        Squeeze::None => Box::new(r),
        Squeeze::Gz => Box::new(flate2::bufread::MultiGzDecoder::new(r)),
        Squeeze::Bz2 => Box::new(bzip2::bufread::MultiBzDecoder::new(r)),
        Squeeze::Xz => {
            // 1 GB covers every preset; more would only serve to exhaust memory.
            let s = liblzma::stream::Stream::new_stream_decoder(1 << 30, liblzma::stream::CONCATENATED)?;
            Box::new(liblzma::bufread::XzDecoder::new_stream(r, s))
        }
        Squeeze::Zst => Box::new(zstd::Decoder::with_buffer(r)?),
    })
}

#[derive(Serialize, Clone)]
pub struct Entry {
    pub name: String,
    pub size: u64,
    pub dir: bool,
}

#[derive(Serialize)]
pub struct Info {
    pub kind: &'static str,
    /// `none`, `password` or `key`
    pub lock: &'static str,
    /// Missing when names are hidden or finding them means unpacking everything.
    pub entries: Option<Vec<Entry>>,
    pub count: usize,
    pub bytes: u64,
}

const SHOWN: usize = 50_000;

pub fn inspect(path: &Path) -> Res<Info> {
    let kind = detect(path)?;
    let mut all: Vec<Entry> = vec![];
    let mut lock = "none";
    let mut known = true;
    match kind {
        Kind::Zip => {
            let z = zip::ZipArchive::new(BufReader::new(File::open(path)?)).map_err(zip_fail)?;
            let m = z.metadata();
            for i in 0..z.len() {
                let f = m.entry(i).map_err(zip_fail)?;
                if f.encrypted() {
                    lock = "password";
                }
                all.push(Entry { name: zip_name(f.name_raw()), size: f.size(), dir: f.is_dir() });
            }
        }
        Kind::Seven => match sevenz_rust2::Archive::open(path) {
            Ok(a) => {
                if (0..a.files.len()).any(|i| a.is_file_encrypted(i)) {
                    lock = "password";
                }
                all.extend(a.files.iter().map(|f| Entry { name: f.name.clone(), size: f.size, dir: f.is_directory }));
            }
            Err(e) => match seven_fail(e, false) {
                f if f.code == "need_password" => (lock, known) = ("password", false),
                f => return Err(f),
            },
        },
        Kind::Rar => match rar_list(path) {
            Ok((l, locked)) => {
                all = l;
                if locked {
                    lock = "password";
                }
            }
            Err(f) if f.code == "need_password" => (lock, known) = ("password", false),
            Err(f) => return Err(f),
        },
        Kind::Ingun => {
            let d = age::Decryptor::new(BufReader::new(File::open(path)?)).map_err(keys::age_fail)?;
            (lock, known) = (if d.is_scrypt() { "password" } else { "key" }, false);
        }
        Kind::Tar(Squeeze::None) => {
            let mut a = tar::Archive::new(BufReader::new(File::open(path)?));
            for e in a.entries_with_seek().map_err(damaged)? {
                let e = e.map_err(damaged)?;
                let dir = e.header().entry_type().is_dir();
                all.push(Entry { name: String::from_utf8_lossy(&e.path_bytes()).into_owned(), size: e.size(), dir });
            }
        }
        Kind::Tar(_) | Kind::Single(_) => known = false,
    }
    let count = all.len();
    let bytes = all.iter().fold(0u64, |a, e| a.saturating_add(e.size));
    all.truncate(SHOWN);
    Ok(Info { kind: kind.name(), lock, entries: known.then_some(all), count, bytes })
}

#[derive(Serialize)]
pub struct Sender {
    pub key: String,
    pub id: String,
    pub fingerprint: String,
}

#[derive(Serialize)]
pub struct Opened {
    pub path: PathBuf,
    pub files: usize,
    pub bytes: u64,
    /// Links, unsafe names and other things that were left out.
    pub skipped: Vec<String>,
    /// `Some` once a valid signature was found.
    pub from: Option<Sender>,
    pub lock: &'static str,
}

/// Unpacks into a hidden folder first, so a wrong password, a bad signature or
/// a damaged archive leaves nothing behind.
/// With `only`, takes just those files and folders.
pub fn unpack(path: &Path, dest: &Path, password: Option<&str>, only: &[String], job: &Job) -> Res<Opened> {
    let r = unpack_inner(path, dest, password, only, job);
    if job.cancel.load(Relaxed) { fail("cancelled", "") } else { r }
}

fn unpack_inner(path: &Path, dest: &Path, password: Option<&str>, only: &[String], job: &Job) -> Res<Opened> {
    let kind = detect(path)?;
    let password = password.filter(|p| !p.is_empty()).map(keys::password);
    let password = password.as_deref();
    job.total.store(fs::metadata(path)?.len(), Relaxed);
    let temp = DraftDir::new(dest)?;
    let only = only.iter().map(|n| plain(n)).collect();
    let mut to = Target { root: temp.0.clone(), only, job, files: 0, bytes: 0, skipped: vec![], times: vec![] };
    let (mut from, mut lock) = (None, "none");
    let file = || -> io::Result<_> { Ok(job.read(File::open(path)?)) };
    let name = path.file_name().unwrap_or_default().to_string_lossy().into_owned();
    match kind {
        Kind::Zip => {
            if zip(path, password, &mut to)? {
                lock = "password";
            }
        }
        Kind::Seven => {
            if seven(path, password, &mut to)? {
                lock = "password";
            }
        }
        Kind::Rar => {
            if rar(path, password, &mut to)? {
                lock = "password";
            }
        }
        Kind::Ingun => (from, lock) = ingun(file()?, password, &mut to)?,
        Kind::Tar(s) => {
            tar(&mut tar::Archive::new(expand(file()?, s)?), &mut to, |_, _| Ok(false))?;
        }
        Kind::Single(s) => {
            let stem = name.rfind('.').filter(|i| *i > 0).map_or(name.clone() + ".out", |i| name[..i].to_owned());
            to.file(&stem, None, None, &mut expand(file()?, s)?).map_err(|f| if f.code == "io" { Fail { code: "damaged", ..f } } else { f })?;
        }
    }
    job.check()?;
    if to.files == 0 && fs::read_dir(&temp.0)?.next().is_none() {
        return fail("empty", to.skipped.join(", "));
    }
    to.set_times();
    // One item goes straight to the destination; more get a folder of their own.
    let tops: Vec<_> = fs::read_dir(&temp.0)?.collect::<io::Result<_>>()?;
    let path = if let [one] = &tops[..] {
        let end = free_path(&dest.join(one.file_name()));
        fs::rename(one.path(), &end)?;
        end
    } else {
        let end = free_path(&dest.join(crate::paths::split_ext(&name).0));
        fs::rename(&temp.0, &end)?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            let _ = fs::set_permissions(&end, fs::Permissions::from_mode(0o755));
        }
        end
    };
    Ok(Opened { path, files: to.files, bytes: to.bytes, skipped: to.skipped, from, lock })
}

/// Where entries go. Creates plain files and folders only, never links.
struct Target<'a> {
    root: PathBuf,
    only: Vec<String>,
    job: &'a Job,
    files: usize,
    bytes: u64,
    skipped: Vec<String>,
    times: Vec<(PathBuf, i64)>,
}

/// A name inside an archive without the differences that archivers make.
fn plain(name: &str) -> String {
    name.split(['/', '\\']).filter(|p| !p.is_empty() && *p != ".").collect::<Vec<_>>().join("/")
}

impl Target<'_> {
    fn wants(&self, name: &str) -> bool {
        let n = plain(name);
        self.only.is_empty() || self.only.iter().any(|o| n.strip_prefix(o.as_str()).is_some_and(|rest| rest.is_empty() || rest.starts_with('/')))
    }

    fn place(&mut self, name: &str) -> Option<PathBuf> {
        let p = safe_relative(name, cfg!(any(windows, target_os = "android"))).map(|r| self.root.join(r));
        if p.is_none() {
            self.skip(name);
        }
        p
    }

    fn skip(&mut self, name: &str) {
        if self.wants(name) {
            self.skipped.push(name.to_owned());
        }
    }

    fn dir(&mut self, name: &str) -> Res<()> {
        // "./" is common and harmless.
        if plain(name).is_empty() || !self.wants(name) {
            return Ok(());
        }
        if let Some(p) = self.place(name) {
            fs::create_dir_all(p)?;
        }
        Ok(())
    }

    fn file(&mut self, name: &str, mode: Option<u32>, time: Option<i64>, from: &mut dyn Read) -> Res<()> {
        self.job.start(name)?;
        if !self.wants(name) {
            // A solid archive has to be read through to reach what follows.
            io::copy(from, &mut io::sink())?;
            return Ok(());
        }
        let Some(p) = self.place(name) else { return Ok(()) };
        if let Some(d) = p.parent() {
            fs::create_dir_all(d)?;
        }
        let p = free_path(&p);
        let mut f = File::options().write(true).create_new(true).open(&p)?;
        self.bytes += io::copy(from, &mut f)?;
        f.flush()?;
        #[cfg(unix)]
        if mode.is_some_and(|m| m & 0o111 != 0) {
            use std::os::unix::fs::PermissionsExt;
            let _ = fs::set_permissions(&p, fs::Permissions::from_mode(0o755));
        }
        let _ = mode;
        self.files += 1;
        if let Some(t) = time.filter(|t| *t > 0) {
            self.times.push((p, t));
        }
        Ok(())
    }

    fn set_times(&mut self) {
        for (p, t) in self.times.drain(..) {
            let _ = filetime::set_file_mtime(p, filetime::FileTime::from_unix_time(t, 0));
        }
    }
}

fn damaged(e: impl Into<io::Error>) -> Fail {
    let e = e.into();
    match Fail::from(e) {
        f if f.code == "io" => Fail { code: "damaged", ..f },
        f => f,
    }
}

// ---- ZIP

/// Old Windows programs in Thailand store names in code page 874 without saying so.
fn zip_name(raw: &[u8]) -> String {
    match std::str::from_utf8(raw) {
        Ok(s) => s.to_owned(),
        Err(_) => encoding_rs::WINDOWS_874.decode_without_bom_handling(raw).0.into_owned(),
    }
}

fn zip_fail(e: zip::result::ZipError) -> Fail {
    use zip::result::ZipError::*;
    match e {
        Io(e) => damaged(e),
        InvalidPassword => Fail { code: "wrong_password", detail: String::new() },
        CompressionMethodNotSupported(_) => Fail { code: "unsupported", detail: e.to_string() },
        UnsupportedArchive(s) if s.to_lowercase().contains("password") => Fail { code: "need_password", detail: s.into() },
        UnsupportedArchive(_) => Fail { code: "unsupported", detail: e.to_string() },
        _ => Fail { code: "damaged", detail: e.to_string() },
    }
}

fn zip(path: &Path, password: Option<&str>, to: &mut Target) -> Res<bool> {
    let mut z = zip::ZipArchive::new(BufReader::new(File::open(path)?)).map_err(zip_fail)?;
    let (mut locked, mut total) = (false, 0u64);
    let m = z.metadata();
    for i in 0..z.len() {
        let e = m.entry(i).map_err(zip_fail)?;
        locked |= e.encrypted();
        total = total.saturating_add(e.size());
    }
    to.job.total.store(total, Relaxed);
    if locked && password.is_none() {
        return fail("need_password", "");
    }
    for i in 0..z.len() {
        let (name, crypt) = {
            let e = m.entry(i).map_err(zip_fail)?;
            (zip_name(e.name_raw()), e.encrypted())
        };
        let f = if crypt { z.by_index_decrypt(i, password.unwrap().as_bytes()) } else { z.by_index(i) };
        let f = f.map_err(zip_fail)?;
        if !to.wants(&name) {
            to.job.add(f.size());
        } else if f.is_dir() {
            to.dir(&name)?;
        } else if f.is_symlink() {
            to.skip(&name);
        } else {
            let time = f.last_modified().and_then(|t| {
                use chrono::TimeZone;
                chrono::Local
                    .with_ymd_and_hms(t.year().into(), t.month().into(), t.day().into(), t.hour().into(), t.minute().into(), t.second().into())
                    .earliest()
                    .map(|t| t.timestamp())
            });
            let mode = f.unix_mode();
            let job = to.job;
            to.file(&name, mode, time, &mut job.read(f)).map_err(|e| match e.code {
                // The old ZIP cipher notices most wrong passwords only here.
                "io" if crypt => Fail { code: "wrong_password", ..e },
                "io" => Fail { code: "damaged", ..e },
                _ => e,
            })?;
        }
    }
    Ok(locked)
}

// ---- 7z

fn seven_fail(e: sevenz_rust2::Error, tried: bool) -> Fail {
    use sevenz_rust2::Error::*;
    let detail = e.to_string();
    match e {
        PasswordRequired | MaybeBadPassword(_) => Fail { code: if tried { "wrong_password" } else { "need_password" }, detail },
        Io(e, _) | FileOpen(e, _) => damaged(e),
        UnsupportedVersion { .. } | UnsupportedCompressionMethod(_) | Unsupported(_) | ExternalUnsupported | MaxMemLimited { .. } => {
            Fail { code: "unsupported", detail }
        }
        _ => Fail { code: "damaged", detail },
    }
}

fn seven(path: &Path, password: Option<&str>, to: &mut Target) -> Res<bool> {
    let tried = password.is_some();
    let mut a = sevenz_rust2::ArchiveReader::open(path, password.unwrap_or("").into()).map_err(|e| {
        let f = seven_fail(e, tried);
        // With a wrong password the hidden list of names decrypts to noise.
        let hidden = f.code == "damaged" && tried && sevenz_rust2::Archive::open(path).is_err_and(|e| seven_fail(e, false).code == "need_password");
        if hidden { Fail { code: "wrong_password", ..f } } else { f }
    })?;
    a.set_thread_count(crate::job::threads() as u32);
    let files = &a.archive().files;
    let hidden = tried && sevenz_rust2::Archive::open(path).is_err();
    let locked = hidden || (0..files.len()).any(|i| a.archive().is_file_encrypted(i));
    if locked && !tried {
        return fail("need_password", "");
    }
    to.job.total.store(files.iter().fold(0u64, |s, f| s.saturating_add(f.size)), Relaxed);
    let mut stop = None;
    let r = a.for_each_entries(|e, r| {
        let job = to.job;
        let done = if e.is_anti_item {
            Ok(())
        } else if e.is_directory {
            to.dir(&e.name)
        } else {
            // The high half holds the Unix mode when bit 15 is set.
            let mode = (e.has_windows_attributes && e.windows_attributes & 0x8000 != 0).then_some(e.windows_attributes >> 16);
            if mode.is_some_and(|m| m & 0o170000 == 0o120000) {
                to.skip(&e.name);
                Ok(())
            } else {
                let t = e.has_last_modified_date.then(|| std::time::SystemTime::from(e.last_modified_date));
                let t = t.and_then(|t| t.duration_since(std::time::UNIX_EPOCH).ok()).map(|d| d.as_secs() as i64);
                to.file(&e.name, mode, t, &mut job.read(r))
            }
        };
        match done {
            Ok(()) => Ok(true),
            Err(f) => {
                stop = Some(f);
                Err(sevenz_rust2::Error::Other("stopped".into()))
            }
        }
    });
    if let Err(e) = r {
        let f = stop.unwrap_or_else(|| seven_fail(e, tried));
        return Err(if locked && matches!(f.code, "io" | "damaged") { Fail { code: "wrong_password", ..f } } else { f });
    }
    Ok(locked)
}

// ---- RAR

fn rar_fail(e: unrar::error::UnrarError) -> Fail {
    use unrar::error::Code::*;
    let code = match e.code {
        MissingPassword => "need_password",
        BadPassword => "wrong_password",
        ECreate | EWrite => "io",
        UnknownFormat => "unsupported",
        EOpen => "missing_part",
        _ => "damaged",
    };
    Fail { code, detail: e.to_string() }
}

fn rar_list(path: &Path) -> Res<(Vec<Entry>, bool)> {
    let mut locked = false;
    let mut l = vec![];
    for e in unrar::Archive::new(path).open_for_listing().map_err(rar_fail)? {
        let e = e.map_err(rar_fail)?;
        locked |= e.is_encrypted();
        l.push(Entry { name: e.filename.to_string_lossy().into_owned(), size: e.unpacked_size, dir: e.is_directory() });
    }
    Ok((l, locked))
}

fn rar(path: &Path, password: Option<&str>, to: &mut Target) -> Res<bool> {
    let hidden = match rar_list(path) {
        Ok((l, locked)) => {
            to.job.total.store(l.iter().fold(0u64, |s, e| s.saturating_add(e.size)), Relaxed);
            locked
        }
        Err(f) if f.code == "need_password" => true,
        Err(f) => return Err(f),
    };
    if hidden && password.is_none() {
        return fail("need_password", "");
    }
    let a = match password {
        Some(p) => unrar::Archive::with_password(path, p),
        None => unrar::Archive::new(path),
    };
    let wrong = |e| match rar_fail(e) {
        f if hidden && matches!(f.code, "damaged" | "need_password") => Fail { code: "wrong_password", ..f },
        f => f,
    };
    let mut open = a.open_for_processing().map_err(wrong)?;
    while let Some(at) = open.read_header().map_err(wrong)? {
        let e = at.entry();
        let (name, size, dir) = (e.filename.to_string_lossy().into_owned(), e.unpacked_size, e.is_directory());
        to.job.start(&name)?;
        open = if dir {
            to.dir(&name)?;
            at.skip().map_err(wrong)?
        } else if !to.wants(&name) {
            at.skip().map_err(wrong)?
        } else if let Some(p) = to.place(&name) {
            fs::create_dir_all(p.parent().unwrap())?;
            let p = free_path(&p);
            let next = at.extract_to(&p).map_err(wrong)?;
            // The library makes links itself; take them away again.
            match p.symlink_metadata() {
                Ok(m) if m.is_file() && !shared(&m) => {
                    to.files += 1;
                    to.bytes += m.len();
                }
                Ok(m) if !m.is_dir() => {
                    fs::remove_file(&p)?;
                    to.skip(&name);
                }
                _ => to.skip(&name),
            }
            next
        } else {
            at.skip().map_err(wrong)?
        };
        to.job.add(size);
    }
    Ok(hidden)
}

fn shared(m: &fs::Metadata) -> bool {
    #[cfg(unix)]
    return std::os::unix::fs::MetadataExt::nlink(m) > 1;
    #[cfg(not(unix))]
    {
        let _ = m;
        false
    }
}

// ---- tar and .ingun

/// `special` may claim an entry and return true; it gets the name and the contents.
fn tar<R: Read>(a: &mut tar::Archive<R>, to: &mut Target, mut special: impl FnMut(&str, &mut dyn Read) -> Res<bool>) -> Res<()> {
    for e in a.entries().map_err(damaged)? {
        let mut e = e.map_err(damaged)?;
        let name = String::from_utf8_lossy(&e.path_bytes()).into_owned();
        if special(&name, &mut e)? {
            continue;
        }
        let (mode, time) = (e.header().mode().ok(), e.header().mtime().ok().map(|t| t as i64));
        match e.header().entry_type() {
            tar::EntryType::Directory => to.dir(&name)?,
            tar::EntryType::Regular | tar::EntryType::Continuous | tar::EntryType::GNUSparse => {
                to.file(&name, mode, time, &mut e).map_err(|f| if f.code == "io" { Fail { code: "damaged", ..f } } else { f })?
            }
            tar::EntryType::XGlobalHeader => {}
            _ => to.skip(&name),
        }
    }
    Ok(())
}

fn ingun<R: Read>(file: R, password: Option<&str>, to: &mut Target) -> Res<(Option<Sender>, &'static str)> {
    let d = age::Decryptor::new(BufReader::with_capacity(1 << 17, file)).map_err(keys::age_fail)?;
    if d.is_scrypt() {
        let Some(p) = password else { return fail("need_password", "") };
        let mut id = age::scrypt::Identity::new(age::secrecy::SecretString::from(p.to_owned()));
        id.set_max_work_factor(20);
        let plain = d.decrypt(std::iter::once(&id as _)).map_err(keys::age_fail)?;
        let mut a = tar::Archive::new(zstd::Decoder::new(plain)?);
        tar(&mut a, to, |_, _| Ok(false))?;
        drain(a.into_inner())?;
        return Ok((None, "password"));
    }
    let mine = keys::all_unlocked();
    if mine.is_empty() {
        return fail("key_locked", "");
    }
    // Each key is tried alone, to know which one the file was meant for.
    let me = std::cell::Cell::new(None);
    let tries: Vec<Tell> = mine.iter().enumerate().map(|(i, k)| Tell { inner: &k.open, i, hit: &me }).collect();
    let plain = d.decrypt(tries.iter().map(|t| t as _)).map_err(keys::age_fail)?;
    let me: &PublicKey = &mine[me.get().unwrap()].public;
    let hash = std::rc::Rc::new(std::cell::RefCell::new(LagHash::new(zstd::Decoder::new(plain)?)));
    let mut a = tar::Archive::new(Shared(hash.clone()));
    let mut signed: Option<(Signed, Vec<u8>)> = None;
    tar(&mut a, to, |name, body| {
        if signed.is_some() {
            return fail("bad_signature", "something follows the signature");
        }
        if name != SIGNATURE {
            return Ok(false);
        }
        let before = hash.borrow().before_header();
        let mut json = Vec::new();
        body.take(1 << 16).read_to_end(&mut json).map_err(damaged)?;
        let s = serde_json::from_slice(&json).map_err(|e| Fail { code: "bad_signature", detail: e.to_string() })?;
        signed = Some((s, before));
        Ok(true)
    })?;
    drain(a.into_inner())?;
    let Some((s, before)) = signed else { return fail("bad_signature", "no signature") };
    let from = s.check(&before, me)?;
    Ok((Some(Sender { id: from.id(), fingerprint: from.fingerprint(), key: from.text }), "key"))
}

/// Reads on to the true end, where cut-off files are noticed.
fn drain(mut r: impl Read) -> Res<()> {
    io::copy(&mut r, &mut io::sink()).map(|_| ()).map_err(damaged)
}

struct Shared<R>(std::rc::Rc<std::cell::RefCell<LagHash<R>>>);

impl<R: Read> Read for Shared<R> {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        self.0.borrow_mut().read(buf)
    }
}

struct Tell<'a> {
    inner: &'a age::pq::Identity,
    i: usize,
    hit: &'a std::cell::Cell<Option<usize>>,
}

impl age::Identity for Tell<'_> {
    fn unwrap_stanza(&self, s: &age_core::format::Stanza) -> Option<Result<age_core::format::FileKey, age::DecryptError>> {
        let r = self.inner.unwrap_stanza(s);
        if matches!(r, Some(Ok(_))) {
            self.hit.set(Some(self.i));
        }
        r
    }
}
