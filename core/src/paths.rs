//! File names: safe ones out of archives, free ones on disk, and half-written files.
use std::fs::{self, File};
use std::io;
use std::path::{Path, PathBuf};

/// Turns a name from an archive into a relative path that cannot leave its
/// folder. `None` when the name tries to. With `windows`, also changes what
/// Windows does not accept. Memory cards in Android do not accept most of it either.
pub fn safe_relative(name: &str, windows: bool) -> Option<PathBuf> {
    let mut out = PathBuf::new();
    for part in name.split(['/', '\\']) {
        match part {
            "" | "." => continue,
            ".." => return None,
            _ => {}
        }
        if part.contains('\0') {
            return None;
        }
        out.push(if windows { windows_name(part) } else { part.to_owned() });
    }
    (!out.as_os_str().is_empty()).then_some(out)
}

fn windows_name(part: &str) -> String {
    let mut s: String = part
        .chars()
        .map(|c| if c < ' ' || r#"<>:"|?*"#.contains(c) { '_' } else { c })
        .collect();
    let kept = s.trim_end_matches(['.', ' ']).len();
    if kept < s.len() {
        s.truncate(kept);
        s.push('_');
    }
    let stem = s.split('.').next().unwrap_or("").trim_end().to_ascii_uppercase();
    let port = stem.len() == 4 && (stem.starts_with("COM") || stem.starts_with("LPT")) && stem.as_bytes()[3].is_ascii_digit();
    if port || matches!(stem.as_str(), "CON" | "PRN" | "AUX" | "NUL") {
        s.insert(0, '_');
    }
    s
}

/// `name.zip`, or `name (2).zip` and so on when that is taken.
pub fn free_path(want: &Path) -> PathBuf {
    if want.symlink_metadata().is_err() {
        return want.to_owned();
    }
    let name = want.file_name().unwrap_or_default().to_string_lossy().into_owned();
    let (stem, ext) = split_ext(&name);
    (2..).map(|n| want.with_file_name(format!("{stem} ({n}){ext}"))).find(|p| p.symlink_metadata().is_err()).unwrap()
}

/// Splits before the extension and keeps pairs such as `.tar.gz` together.
pub fn split_ext(name: &str) -> (&str, &str) {
    let lower = name.to_ascii_lowercase();
    for e in [".tar.gz", ".tar.xz", ".tar.zst", ".tar.bz2"] {
        if lower.ends_with(e) && name.len() > e.len() {
            return name.split_at(name.len() - e.len());
        }
    }
    match name.rfind('.') {
        Some(i) if i > 0 => name.split_at(i),
        _ => (name, ""),
    }
}

/// A file that only gets its real name once it is complete.
pub struct Draft {
    want: PathBuf,
    temp: PathBuf,
    kept: bool,
}

impl Draft {
    pub fn new(want: &Path) -> io::Result<(Draft, File)> {
        if let Some(p) = want.parent() {
            fs::create_dir_all(p)?;
        }
        want.file_name().ok_or(io::ErrorKind::InvalidInput)?;
        // Not built from the name, which may already be as long as allowed.
        let mut n = 0;
        let (temp, file) = loop {
            let temp = want.with_file_name(format!(".ingun-{}-{n}.part", std::process::id()));
            match File::options().read(true).write(true).create_new(true).open(&temp) {
                Ok(f) => break (temp, f),
                // Several pictures are written at once.
                Err(e) if e.kind() == io::ErrorKind::AlreadyExists && n < 10_000 => n += 1,
                Err(e) => return Err(e),
            }
        };
        Ok((Draft { want: want.to_owned(), temp, kept: false }, file))
    }

    pub fn keep(mut self) -> io::Result<PathBuf> {
        // Two pictures may finish at once and want the same name.
        static ONE: std::sync::Mutex<()> = std::sync::Mutex::new(());
        let _one = ONE.lock().unwrap_or_else(|e| e.into_inner());
        let to = free_path(&self.want);
        fs::rename(&self.temp, &to)?;
        self.kept = true;
        Ok(to)
    }
}

impl Drop for Draft {
    fn drop(&mut self) {
        if !self.kept {
            let _ = fs::remove_file(&self.temp);
        }
    }
}

/// A folder that disappears unless its contents are moved out.
pub struct DraftDir(pub PathBuf);

impl DraftDir {
    pub fn new(parent: &Path) -> io::Result<DraftDir> {
        fs::create_dir_all(parent)?;
        let p = free_path(&parent.join(".ingun-open.part"));
        fs::create_dir(&p)?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            let set = fs::set_permissions(&p, fs::Permissions::from_mode(0o700));
            // Shared storage in Android has no permissions to set, and some versions say so.
            if !cfg!(target_os = "android") {
                set?;
            }
        }
        Ok(DraftDir(p))
    }
}

impl Drop for DraftDir {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_stay_inside() {
        assert_eq!(safe_relative("../x", false), None);
        assert_eq!(safe_relative("a/../../x", false), None);
        assert_eq!(safe_relative("a\\..\\..\\x", false), None);
        assert_eq!(safe_relative("/etc/passwd", false), Some("etc/passwd".into()));
        assert_eq!(safe_relative("./a//ไทย.txt", false), Some("a/ไทย.txt".into()));
        assert_eq!(safe_relative("C:/x", true), Some(Path::new("C_").join("x")));
        assert_eq!(safe_relative("con.txt", true), Some("_con.txt".into()));
        assert_eq!(safe_relative("a.txt:stream", true), Some("a.txt_stream".into()));
        assert_eq!(safe_relative("a. .", true), Some("a_".into()));
        assert_eq!(safe_relative("/", false), None);
    }

    #[test]
    fn free_names() {
        let d = tempfile::tempdir().unwrap();
        let p = d.path().join("a.tar.gz");
        assert_eq!(free_path(&p), p);
        fs::write(&p, "").unwrap();
        assert_eq!(free_path(&p), d.path().join("a (2).tar.gz"));
    }
}
