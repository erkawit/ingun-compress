//! What the app's own file browser shows.
use std::fs;
use std::path::{Path, PathBuf};
use std::time::UNIX_EPOCH;

use serde::Serialize;

use crate::job::Res;

#[derive(Serialize)]
pub struct Place {
    /// `home`, `desktop`, `downloads`, `documents`, `pictures` or `drive`
    pub kind: &'static str,
    pub path: PathBuf,
}

/// The usual folders wherever the person has moved them, then the drives.
pub fn places() -> Vec<Place> {
    let usual = [
        ("home", dirs::home_dir()),
        ("desktop", dirs::desktop_dir()),
        ("downloads", dirs::download_dir()),
        ("documents", dirs::document_dir()),
        ("pictures", dirs::picture_dir()),
    ];
    let usual = usual.into_iter().filter_map(|(kind, p)| Some(Place { kind, path: p? }));
    usual.chain(drives().into_iter().map(|path| Place { kind: "drive", path })).collect()
}

/// Asks only which letters exist, since touching a lost network drive can take a minute.
#[cfg(windows)]
fn drives() -> Vec<PathBuf> {
    #[link(name = "kernel32")]
    unsafe extern "system" {
        fn GetLogicalDrives() -> u32;
    }
    let mask = unsafe { GetLogicalDrives() };
    (0..26u8).filter(|i| mask & (1 << i) != 0).map(|i| PathBuf::from(format!("{}:\\", (b'A' + i) as char))).collect()
}

#[cfg(not(windows))]
fn drives() -> Vec<PathBuf> {
    let mut all = vec![PathBuf::from("/")];
    if cfg!(target_os = "macos") {
        let more = fs::read_dir("/Volumes").into_iter().flatten().flatten();
        // The start disk is there too, as a link to "/".
        let mut more: Vec<_> = more.filter(|e| e.file_type().is_ok_and(|t| t.is_dir())).map(|e| e.path()).collect();
        more.sort();
        all.extend(more);
    }
    all
}

#[derive(Serialize)]
pub struct Item {
    pub name: String,
    pub path: PathBuf,
    pub dir: bool,
    pub size: u64,
    /// Seconds since 1970
    pub time: Option<u64>,
}

/// Everything but hidden files. What cannot be looked at closely is still named.
pub fn list(path: &Path) -> Res<Vec<Item>> {
    let mut all = vec![];
    for e in fs::read_dir(path)?.flatten() {
        // Names that are not proper Unicode cannot travel to the app and back.
        let Some(name) = e.file_name().to_str().map(str::to_owned) else { continue };
        let own = e.metadata().ok();
        if hidden(&name, own.as_ref()) {
            continue;
        }
        let link = own.as_ref().is_some_and(|m| m.file_type().is_symlink());
        let m = if link { fs::metadata(e.path()).ok() } else { own };
        let time = m.as_ref().and_then(|m| m.modified().ok()).and_then(|t| t.duration_since(UNIX_EPOCH).ok()).map(|d| d.as_secs());
        let dir = m.as_ref().is_some_and(|m| m.is_dir());
        all.push(Item { name, path: e.path(), dir, size: if dir { 0 } else { m.map_or(0, |m| m.len()) }, time });
    }
    Ok(all)
}

#[cfg(windows)]
fn hidden(_: &str, m: Option<&fs::Metadata>) -> bool {
    use std::os::windows::fs::MetadataExt;
    // Hidden or system
    m.is_some_and(|m| m.file_attributes() & 6 != 0)
}

#[cfg(not(windows))]
fn hidden(name: &str, _: Option<&fs::Metadata>) -> bool {
    name.starts_with('.')
}
