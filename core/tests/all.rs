//! Every format there and back, what must fail, and what other programs say.
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};
use std::sync::{Mutex, MutexGuard};

use serde_json::{Value, json};

static JOB: AtomicU64 = AtomicU64::new(1);
/// Unlocked keys are shared by the whole program.
static KEYS: Mutex<()> = Mutex::new(());

fn keys() -> MutexGuard<'static, ()> {
    let g = KEYS.lock().unwrap_or_else(|e| e.into_inner());
    ask(json!({"do": "key_lock_all"})).unwrap();
    g
}

fn ask(mut v: Value) -> Result<Value, String> {
    v["job"] = json!(JOB.fetch_add(1, Relaxed));
    let mut r: Value = serde_json::from_str(&ingun_core::call(&v.to_string())).unwrap();
    match r.get("error") {
        Some(e) => {
            eprintln!("{r}");
            Err(e.as_str().unwrap().into())
        }
        None => Ok(r["ok"].take()),
    }
}

fn sample(d: &Path) -> PathBuf {
    let s = d.join("งาน 2026");
    fs::create_dir_all(s.join("ย่อย/ว่าง")).unwrap();
    fs::write(s.join("รายงาน.txt"), "สวัสดี ".repeat(20000)).unwrap();
    fs::write(s.join("empty.dat"), "").unwrap();
    let mut x = 1u32;
    let noise: Vec<u8> = (0..3_000_000).map(|_| { x ^= x << 13; x ^= x >> 17; x ^= x << 5; x as u8 }).collect();
    fs::write(s.join("ย่อย/noise.jpg"), noise).unwrap();
    let long = "ยาว".repeat(28);
    fs::write(s.join("ย่อย").join(&long), "long").unwrap();
    s
}

fn tree(p: &Path) -> Vec<(String, Option<Vec<u8>>)> {
    let mut v: Vec<_> = walkdir::WalkDir::new(p).into_iter().map(|e| e.unwrap()).map(|e| {
        let n = e.path().strip_prefix(p).unwrap().to_string_lossy().replace('\\', "/");
        (n, e.path().is_file().then(|| fs::read(e.path()).unwrap()))
    }).collect();
    v.sort();
    v
}

fn pack(src: &[&Path], out: PathBuf, format: &str, lock: Value) -> Result<PathBuf, String> {
    let r = ask(json!({"do": "pack", "inputs": src, "output": out, "format": format, "level": "normal", "lock": lock}))?;
    Ok(PathBuf::from(r["path"].as_str().unwrap()))
}

fn open(p: &Path, dest: &Path, password: Option<&str>) -> Result<Value, String> {
    ask(json!({"do": "unpack", "path": p, "dest": dest, "password": password}))
}

fn nothing_left(d: &Path) {
    let l: Vec<_> = fs::read_dir(d).map(|r| r.map(|e| e.unwrap().file_name()).collect()).unwrap_or_default();
    assert!(l.is_empty(), "left behind: {l:?}");
}

#[test]
fn formats_there_and_back() {
    let d = tempfile::tempdir().unwrap();
    let s = sample(d.path());
    for f in ["zip", "7z", "tar", "tar.gz", "tar.xz", "tar.zst"] {
        for level in ["fast", "normal", "max"] {
            let out = d.path().join(format!("{level}.{f}"));
            ask(json!({"do": "pack", "inputs": [&s], "output": out, "format": f, "level": level})).unwrap();
            let i = ask(json!({"do": "inspect", "path": out})).unwrap();
            assert_eq!((i["kind"].as_str().unwrap(), i["lock"].as_str().unwrap()), (f, "none"));
            let to = d.path().join(format!("{level}-{f}"));
            let r = open(&out, &to, None).unwrap();
            assert_eq!(r["files"], 4, "{f}");
            assert_eq!(tree(&s), tree(Path::new(r["path"].as_str().unwrap())), "{f}");
            let t = |p: &Path| p.join("รายงาน.txt").metadata().unwrap().modified().unwrap().duration_since(std::time::UNIX_EPOCH).unwrap().as_secs();
            assert!(t(&s).abs_diff(t(Path::new(r["path"].as_str().unwrap()))) <= 2, "time in {f}");
        }
    }
}

#[test]
fn passwords() {
    let d = tempfile::tempdir().unwrap();
    let s = sample(d.path());
    for f in ["zip", "7z", "ingun"] {
        let out = pack(&[&s], d.path().join(format!("a.{f}")), f, json!({"password": "รหัสผ่าน-9 é"})).unwrap();
        let i = ask(json!({"do": "inspect", "path": out})).unwrap();
        assert_eq!(i["lock"], "password", "{f}");
        assert_eq!(i["entries"].is_null(), f != "zip", "{f} hides names");
        let to = d.path().join(format!("out-{f}"));
        assert_eq!(open(&out, &to, None).unwrap_err(), "need_password", "{f}");
        assert_eq!(open(&out, &to, Some("wrong")).unwrap_err(), "wrong_password", "{f}");
        nothing_left(&to);
        // é typed as two code points, the way a Mac may send it
        let r = open(&out, &to, Some("รหัสผ่าน-9 e\u{301}")).unwrap();
        assert_eq!(tree(&s), tree(Path::new(r["path"].as_str().unwrap())), "{f}");
        if f != "zip" {
            let raw = fs::read(&out).unwrap();
            let needle: Vec<u8> = "รายงาน".bytes().collect();
            assert!(!raw.windows(needle.len()).any(|w| w == needle));
        }
    }
    assert_eq!(pack(&[&s], d.path().join("b.tar"), "tar", json!({"password": "x"})).unwrap_err(), "unsupported");
    assert_eq!(pack(&[&s], d.path().join("b.zip"), "zip", json!({"password": ""})).unwrap_err(), "need_password");
}

struct Person {
    file: PathBuf,
    key: String,
    id: String,
}

fn person(d: &Path, name: &str) -> Person {
    let file = d.join(format!("{name}.ingunkey"));
    let k = ask(json!({"do": "key_create", "file": file, "name": name, "password": "correct horse"})).unwrap();
    Person { file, key: k["key"].as_str().unwrap().into(), id: k["id"].as_str().unwrap().into() }
}

fn only(p: &Person) {
    ask(json!({"do": "key_lock_all"})).unwrap();
    ask(json!({"do": "key_unlock", "file": p.file, "password": "correct horse"})).unwrap();
}

#[test]
fn two_people_only() {
    let _g = keys();
    let d = tempfile::tempdir().unwrap();
    let s = sample(d.path());
    let (a, b, c) = (person(d.path(), "a"), person(d.path(), "b"), person(d.path(), "c"));
    only(&a);
    let f = pack(&[&s], d.path().join("mail.ingun"), "ingun", json!({"person": {"to": b.key, "me": a.id}})).unwrap();
    assert_eq!(ask(json!({"do": "inspect", "path": f})).unwrap()["lock"], "key");
    for p in [&b, &a] {
        only(p);
        let r = open(&f, &d.path().join("ok"), None).unwrap();
        assert_eq!(r["from"]["id"], a.id.as_str());
        assert_eq!(tree(&s), tree(Path::new(r["path"].as_str().unwrap())));
        assert!(!Path::new(r["path"].as_str().unwrap()).join(".ingun-signature").exists());
    }
    let no = d.path().join("no");
    only(&c);
    assert_eq!(open(&f, &no, None).unwrap_err(), "not_for_you");
    ask(json!({"do": "key_lock_all"})).unwrap();
    assert_eq!(open(&f, &no, None).unwrap_err(), "key_locked");
    // A changed byte or a missing end anywhere is noticed.
    only(&b);
    let good = fs::read(&f).unwrap();
    let bad = d.path().join("bad.ingun");
    for at in [30, 200, 2000, good.len() / 2, good.len() - 1] {
        let mut x = good.clone();
        x[at] ^= 1;
        fs::write(&bad, x).unwrap();
        assert!(open(&bad, &no, None).is_err(), "changed at {at}");
    }
    for len in [100, good.len() / 2, good.len() - 1, good.len() - 17] {
        fs::write(&bad, &good[..len]).unwrap();
        assert!(open(&bad, &no, None).is_err(), "cut to {len}");
    }
    nothing_left(&no);
}

/// Builds `.ingun` files the way an attacker would, with b's public key only.
#[test]
fn forged_senders() {
    use ingun_core::{keys::{KeyFile, PublicKey}, sealed::Signed};
    use sha2::{Digest, Sha512};
    use std::io::Write;
    let _g = keys();
    let d = tempfile::tempdir().unwrap();
    let (a, b, m) = (person(d.path(), "a"), person(d.path(), "b"), person(d.path(), "m"));
    let secret = |p: &Person| KeyFile::read(&p.file).unwrap().open("correct horse").unwrap();
    let to_b = PublicKey::parse(&b.key).unwrap();
    let entry = |name: &str, data: &[u8]| {
        let mut h = tar::Header::new_gnu();
        h.set_size(data.len() as u64);
        h.set_mode(0o644);
        let mut t = tar::Builder::new(Vec::new());
        t.append_data(&mut h, name, data).unwrap();
        let mut v = t.into_inner().unwrap();
        v.truncate(v.len() - 1024);
        v
    };
    let seal = |parts: &[Vec<u8>]| {
        let e = age::Encryptor::with_recipients(std::iter::once(&to_b.lock as _)).unwrap();
        let mut w = e.wrap_output(Vec::new()).unwrap();
        let mut t = parts.concat();
        t.extend([0; 1024]);
        w.write_all(&zstd::encode_all(&t[..], 1).unwrap()).unwrap();
        let p = d.path().join("forged.ingun");
        fs::write(&p, w.finish().unwrap()).unwrap();
        p
    };
    let sig = |over: &[u8], who: &Person, to: &Person| {
        let s = Signed::new(&Sha512::digest(over), &secret(who), &[PublicKey::parse(&to.key).unwrap()]);
        entry(".ingun-signature", &serde_json::to_vec(&s).unwrap())
    };
    only(&b);
    let out = d.path().join("out");
    let (x, y) = (entry("x.txt", b"pay 100"), entry("x.txt", b"pay 999"));
    // The honest one opens, so the failures below have the reason they claim.
    assert_eq!(open(&seal(&[x.clone(), sig(&x, &a, &b)]), &out, None).unwrap()["from"]["id"], a.id.as_str());
    fs::remove_dir_all(&out).unwrap();
    let cases = [
        ("unsigned", vec![x.clone()]),
        ("other contents", vec![y.clone(), sig(&x, &a, &b)]),
        ("entry after the signature", vec![x.clone(), sig(&x, &a, &b), y.clone()]),
        ("passed on from m, who got it from a", vec![x.clone(), sig(&x, &a, &m)]),
        ("two signatures", vec![x.clone(), sig(&x, &m, &b), sig(&x, &a, &b)]),
    ];
    for (why, parts) in cases {
        assert_eq!(open(&seal(&parts), &out, None).unwrap_err(), "bad_signature", "{why}");
    }
    // m's name replaced by a's key
    let mut s = serde_json::to_value(Signed::new(&Sha512::digest(&x), &secret(&m), &[to_b.clone()])).unwrap();
    s["from"] = json!(a.key);
    assert_eq!(open(&seal(&[x.clone(), entry(".ingun-signature", s.to_string().as_bytes())]), &out, None).unwrap_err(), "bad_signature");
    nothing_left(&out);
}

#[test]
fn key_files() {
    let _g = keys();
    let d = tempfile::tempdir().unwrap();
    let (a, b) = (person(d.path(), "สมชาย"), person(d.path(), "b"));
    let text = fs::read_to_string(&a.file).unwrap();
    assert!(!text.contains("AGE-SECRET"));
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        assert_eq!(a.file.metadata().unwrap().permissions().mode() & 0o777, 0o600);
    }
    let un = |p: &str| ask(json!({"do": "key_unlock", "file": a.file, "password": p}));
    assert_eq!(un("nope").unwrap_err(), "wrong_password");
    ask(json!({"do": "key_password", "file": a.file, "old": "correct horse", "new": "ใหม่"})).unwrap();
    assert_eq!(un("correct horse").unwrap_err(), "wrong_password");
    assert_eq!(un("ใหม่").unwrap()["id"], a.id.as_str());
    assert_eq!(ask(json!({"do": "key_read", "file": a.file})).unwrap()["name"], "สมชาย");
    // The public half swapped for someone else's
    fs::write(&a.file, fs::read_to_string(&a.file).unwrap().replace(&a.key, &b.key)).unwrap();
    assert_eq!(un("ใหม่").unwrap_err(), "bad_key");
    // Keys survive line breaks from email, but not a changed letter.
    let wrapped: String = b.key.as_bytes().chunks(70).map(|c| std::str::from_utf8(c).unwrap().to_owned() + "\r\n ").collect();
    let read = |t: &str| ask(json!({"do": "public_read", "text": t}));
    assert_eq!(read(&format!("my key:\n{wrapped}")).unwrap()["id"], b.id.as_str());
    let named = json!({"name": "บี", "key": b.key}).to_string();
    assert_eq!(read(&named).unwrap()["name"], "บี");
    let mut c = b.key.clone().into_bytes();
    c[300] = if c[300] == b'q' { b'p' } else { b'q' };
    assert_eq!(read(std::str::from_utf8(&c).unwrap()).unwrap_err(), "bad_key");
    assert_eq!(read(&b.key[..500]).unwrap_err(), "bad_key");
}

#[test]
fn hostile_archives() {
    let d = tempfile::tempdir().unwrap();
    let mut t = tar::Builder::new(Vec::new());
    let mut raw = |name: &[u8], kind: tar::EntryType, link: &str, data: &[u8]| {
        let mut h = tar::Header::new_gnu();
        h.as_mut_bytes()[..name.len()].copy_from_slice(name);
        h.set_entry_type(kind);
        h.set_size(data.len() as u64);
        h.set_mode(0o4755);
        if !link.is_empty() {
            h.set_link_name(link).unwrap();
        }
        h.set_cksum();
        t.append(&h, data).unwrap();
    };
    use tar::EntryType as E;
    raw(b"../../escape.txt", E::Regular, "", b"x");
    raw(b"/abs.txt", E::Regular, "", b"x");
    raw(b"link", E::Symlink, "/tmp", b"");
    raw(b"link/through.txt", E::Regular, "", b"x");
    raw(b"hard", E::Link, "/etc/passwd", b"");
    raw(b"same.txt", E::Regular, "", b"1");
    raw(b"same.txt", E::Regular, "", b"2");
    let p = d.path().join("evil.tar");
    fs::write(&p, t.into_inner().unwrap()).unwrap();
    let to = d.path().join("a/b/c");
    let r = open(&p, &to, None).unwrap();
    assert_eq!(r["skipped"], json!(["../../escape.txt", "link", "hard"]));
    let names: Vec<_> = tree(&to).into_iter().map(|x| x.0).collect();
    assert_eq!(names, ["", "evil", "evil/abs.txt", "evil/link", "evil/link/through.txt", "evil/same (2).txt", "evil/same.txt"]);
    assert!(!d.path().join("a/escape.txt").exists() && !Path::new("/tmp/through.txt").exists());
    fs::write(&p, "just text").unwrap();
    assert_eq!(open(&p, &to, None).unwrap_err(), "unsupported");
    assert_eq!(open(&d.path().join("gone.zip"), &to, None).unwrap_err(), "not_found");
}

#[test]
fn never_overwrites_and_never_packs_itself() {
    let d = tempfile::tempdir().unwrap();
    let s = sample(d.path());
    let first = pack(&[&s], s.join("x.zip"), "zip", json!("none")).unwrap();
    let second = pack(&[&s], s.join("x.zip"), "zip", json!("none")).unwrap();
    assert_eq!(second, s.join("x (2).zip"));
    assert_eq!(ask(json!({"do": "inspect", "path": first})).unwrap()["count"], 7);
    assert_eq!(ask(json!({"do": "inspect", "path": second})).unwrap()["count"], 8);
    // Same names from two folders
    let (a, b) = (d.path().join("1"), d.path().join("2"));
    for p in [&a, &b] {
        fs::create_dir(p).unwrap();
        fs::write(p.join("n.txt"), p.to_str().unwrap()).unwrap();
    }
    let z = pack(&[&a.join("n.txt"), &b.join("n.txt")], d.path().join("n.zip"), "zip", json!("none")).unwrap();
    let r = open(&z, &d.path().join("n"), None).unwrap();
    assert_eq!(fs::read_dir(r["path"].as_str().unwrap()).unwrap().count(), 2);
}

#[test]
fn longest_name() {
    let d = tempfile::tempdir().unwrap();
    let f = d.path().join("ก".repeat(83) + ".txt");
    fs::write(&f, "x").unwrap();
    let z = pack(&[&f], d.path().join("ก".repeat(83) + ".zip"), "zip", json!("none")).unwrap();
    open(&z, &d.path().join("o"), None).unwrap();
}

#[test]
fn cancel_leaves_nothing() {
    let d = tempfile::tempdir().unwrap();
    let s = sample(d.path());
    let out = d.path().join("out");
    for f in ["zip", "7z", "tar.xz", "ingun"] {
        ingun_core::job::job(9_000_000).cancel.store(true, Relaxed);
        let v = json!({"do": "pack", "job": 9_000_000, "inputs": [&s], "output": out.join(format!("c.{f}")), "format": f, "level": "normal",
            "lock": if f == "ingun" { json!({"password": "x"}) } else { json!("none") }});
        let r: Value = serde_json::from_str(&ingun_core::call(&v.to_string())).unwrap();
        assert_eq!(r["error"], "cancelled", "{f}");
    }
    nothing_left(&out);
}

fn has(cmd: &str) -> bool {
    let there = Command::new(cmd).arg("--help").output().is_ok();
    assert!(there || std::env::var_os("INGUN_NEED_TOOLS").is_none(), "{cmd} is missing");
    there
}

fn sh(c: &mut Command) {
    let o = c.output().unwrap();
    assert!(o.status.success(), "{c:?}\n{}{}", String::from_utf8_lossy(&o.stdout), String::from_utf8_lossy(&o.stderr));
}

#[test]
fn other_programs_agree() {
    let d = tempfile::tempdir().unwrap();
    let s = sample(d.path());
    if has("7z") {
        for (f, lock) in [("zip", json!("none")), ("7z", json!("none")), ("zip", json!({"password": "pw 1"})), ("7z", json!({"password": "pw 1"})), ("tar.xz", json!("none")), ("tar.gz", json!("none"))] {
            let p = pack(&[&s], d.path().join(format!("a.{f}")), f, lock).unwrap();
            sh(Command::new("7z").args(["t", "-ppw 1"]).arg(&p));
        }
        for (f, extra) in [("7z", vec!["-mhe=on"]), ("7z", vec![]), ("zip", vec!["-mem=AES256"]), ("zip", vec!["-mem=ZipCrypto"])] {
            let p = d.path().join(format!("theirs{}.{f}", extra.len() + JOB.fetch_add(1, Relaxed) as usize));
            sh(Command::new("7z").args(["a", "-psecret"]).args(&extra).arg(&p).arg(&s));
            let to = d.path().join("theirs");
            assert_eq!(open(&p, &to, None).unwrap_err(), "need_password", "{f} {extra:?}");
            assert_eq!(open(&p, &to, Some("no")).unwrap_err(), "wrong_password", "{f} {extra:?}");
            let r = open(&p, &to, Some("secret")).unwrap();
            assert_eq!(tree(&s), tree(Path::new(r["path"].as_str().unwrap())), "{f} {extra:?}");
        }
        let p = d.path().join("one.txt.bz2");
        sh(Command::new("7z").arg("a").arg(&p).arg(s.join("รายงาน.txt")));
        let r = open(&p, &d.path().join("one"), None).unwrap();
        assert_eq!(fs::read(r["path"].as_str().unwrap()).unwrap(), fs::read(s.join("รายงาน.txt")).unwrap());
    }
}

#[test]
fn takes_only_what_was_chosen() {
    let d = tempfile::tempdir().unwrap();
    let s = sample(d.path());
    for (format, lock) in [("zip", json!("none")), ("7z", json!("none")), ("tar.gz", json!("none")), ("zip", json!({"password": "p@ss"})), ("7z", json!({"password": "p@ss"}))] {
        let out = d.path().join("x").with_extension(format);
        let f = pack(&[&s], out, format, lock).unwrap();
        for (only, files) in [("งาน 2026/รายงาน.txt", 1), ("งาน 2026/ย่อย/", 2), ("งาน 2026\\empty.dat", 1), ("งาน 2026/รายงาน", 0)] {
            let to = tempfile::tempdir().unwrap();
            let r = ask(json!({"do": "unpack", "path": f, "dest": to.path(), "password": "p@ss", "only": [only]}));
            if files == 0 {
                assert_eq!(r.unwrap_err(), "empty", "{format} {only}");
                nothing_left(to.path());
            } else {
                assert_eq!(r.unwrap()["files"], files, "{format} {only}");
                assert!(to.path().join(only.trim_end_matches('/').replace('\\', "/")).exists(), "{format} {only}");
            }
        }
    }
}

#[test]
fn lists_folders() {
    let d = tempfile::tempdir().unwrap();
    let s = sample(d.path());
    let l = ask(json!({"do": "list", "path": s})).unwrap();
    let report = l.as_array().unwrap().iter().find(|e| e["name"] == "รายงาน.txt").unwrap();
    assert_eq!((report["dir"].as_bool(), report["time"].as_u64().unwrap() > 1_700_000_000), (Some(false), true));
    assert!(report["size"].as_u64().unwrap() > 100_000);
    assert!(l.as_array().unwrap().iter().any(|e| e["name"] == "ย่อย" && e["dir"] == true));
    assert_eq!(ask(json!({"do": "list", "path": s.join("ไม่มี")})).unwrap_err(), "not_found");
    let p = ask(json!({"do": "places"})).unwrap();
    assert!(p.as_array().unwrap().iter().any(|e| e["kind"] == "drive"));
}

/// The README promises that the standard tools open these files as well.
#[test]
fn age_agrees() {
    let new = Command::new("age").arg("--version").output().is_ok_and(|o| String::from_utf8_lossy(&o.stdout).trim() >= "v1.3");
    if !new {
        return eprintln!("skipped: needs age 1.3");
    }
    use age::secrecy::ExposeSecret;
    let _g = keys();
    let d = tempfile::tempdir().unwrap();
    let s = sample(d.path());
    let (a, b) = (person(d.path(), "a"), person(d.path(), "b"));
    only(&a);
    let f = pack(&[&s], d.path().join("x.ingun"), "ingun", json!({"person": {"to": b.key, "me": a.id}})).unwrap();
    let id = ingun_core::keys::KeyFile::read(&b.file).unwrap().open("correct horse").unwrap().open.to_string();
    fs::write(d.path().join("id.txt"), id.expose_secret()).unwrap();
    let tar = d.path().join("x.tar.zst");
    sh(Command::new("age").arg("-d").arg("-i").arg(d.path().join("id.txt")).arg("-o").arg(&tar).arg(&f));
    let r = open(&tar, &d.path().join("o"), None).unwrap();
    assert_eq!(r["files"], 5, "four files and the signature");
}

#[test]
fn thai_names_from_old_windows() {
    let d = tempfile::tempdir().unwrap();
    // "ไทย.txt" in code page 874, without the UTF-8 mark
    let name = [0xE4, 0xB7, 0xC2, b'.', b't', b'x', b't'];
    let mut v = Vec::new();
    let crc = 0x8587_D865u32; // of "abcde"
    let head = |v: &mut Vec<u8>, central: bool| {
        v.extend(if central { &b"PK\x01\x02\x14\0"[..] } else { &b"PK\x03\x04"[..] });
        v.extend([20, 0, 0, 0, 0, 0, 0, 0, 0x21, 0x50]);
        v.extend(crc.to_le_bytes());
        v.extend(5u32.to_le_bytes());
        v.extend(5u32.to_le_bytes());
        v.extend([name.len() as u8, 0, 0, 0]);
        if central {
            v.extend([0; 14]);
        }
        v.extend(name);
    };
    head(&mut v, false);
    v.extend(b"abcde");
    let at = v.len() as u32;
    head(&mut v, true);
    let size = v.len() as u32 - at;
    v.extend(b"PK\x05\x06\0\0\0\0\x01\0\x01\0");
    v.extend(size.to_le_bytes());
    v.extend(at.to_le_bytes());
    v.extend([0, 0]);
    let p = d.path().join("old.zip");
    fs::write(&p, v).unwrap();
    let r = open(&p, &d.path().join("o"), None).unwrap();
    assert!(r["path"].as_str().unwrap().ends_with("ไทย.txt"), "{r}");
}

#[test]
fn rar_files() {
    let data = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/data");
    let d = tempfile::tempdir().unwrap();
    let r = open(&data.join("version.rar"), d.path(), None).unwrap();
    assert_eq!(fs::read_to_string(r["path"].as_str().unwrap()).unwrap(), "unrar-0.4.0");
    assert_eq!(ask(json!({"do": "inspect", "path": data.join("version.rar")})).unwrap()["entries"][0]["name"], "VERSION");
    for f in ["crypted.rar", "comment-hpw-password.rar"] {
        let p = data.join(f);
        let to = d.path().join(f);
        assert_eq!(ask(json!({"do": "inspect", "path": p})).unwrap()["lock"], "password", "{f}");
        assert_eq!(open(&p, &to, None).unwrap_err(), "need_password", "{f}");
        assert_eq!(open(&p, &to, Some("nope")).unwrap_err(), "wrong_password", "{f}");
        nothing_left(&to);
    }
    let r = open(&data.join("crypted.rar"), &d.path().join("c"), Some("unrar")).unwrap();
    assert_eq!(r["files"], 1);
}

fn shrink(inputs: &[&Path], to: &Path, format: &str, max: u32, keep: bool) -> Vec<Value> {
    let v = ask(json!({"do": "pictures", "inputs": inputs, "dest": to, "options": {"format": format, "quality": 75, "max_side": max, "keep_info": keep}}));
    v.unwrap().as_array().unwrap().clone()
}

#[test]
fn pictures() {
    use image::{ImageFormat as F, Rgba, RgbaImage};
    let d = tempfile::tempdir().unwrap();
    let mut img = RgbaImage::from_fn(1200, 800, |x, y| Rgba([(x / 5) as u8, (y / 4) as u8, ((x * y) / 4000) as u8, 255]));
    let mut paths = vec![];
    for (n, f) in [("a.jpg", F::Jpeg), ("a.png", F::Png), ("a.webp", F::WebP), ("a.bmp", F::Bmp), ("a.tiff", F::Tiff), ("a.gif", F::Gif), ("a.ico", F::Ico)] {
        let p = d.path().join(n);
        let i = image::DynamicImage::ImageRgba8(img.clone());
        let i = if f == F::Ico { i.thumbnail(200, 200) } else { i };
        let i = if f == F::Jpeg { i.to_rgb8().into() } else { i };
        i.save_with_format(&p, f).unwrap();
        paths.push(p);
    }
    let refs: Vec<&Path> = paths.iter().map(|p| &**p).collect();
    for (format, max) in [("same", 0), ("jpg", 0), ("webp", 600), ("png", 600)] {
        for r in shrink(&refs, &d.path().join(format), format, max, false) {
            let p = r["path"].as_str().unwrap_or_else(|| panic!("{r}"));
            let i = image::ImageReader::open(p).unwrap().with_guessed_format().unwrap();
            if format != "same" {
                assert_eq!(i.format(), F::from_extension(format), "{r}");
            }
            let i = i.decode().unwrap();
            assert!(max == 0 || i.width() <= max, "{r}");
            // JPG smooths these gradients by a few steps at most.
            if max == 0 && i.width() == 1200 && !r["source"].as_str().unwrap().ends_with("gif") {
                let (a, b) = (i.to_rgb8(), &img);
                let off: u64 = a.pixels().zip(b.pixels()).map(|(a, b)| (0..3).map(|c| a[c].abs_diff(b[c]) as u64).sum::<u64>()).sum();
                assert!(off / (1200 * 800 * 3) < 8, "{r} differs by {off}");
            }
        }
    }
    let names: std::collections::HashSet<_> = fs::read_dir(d.path().join("webp")).unwrap().map(|e| e.unwrap().file_name()).collect();
    assert_eq!(names.len(), paths.len(), "one replaced another: {names:?}");
    // Half transparent red becomes pink on white.
    img.pixels_mut().for_each(|p| *p = Rgba([255, 0, 0, 128]));
    let p = d.path().join("t.png");
    img.save(&p).unwrap();
    let r = &shrink(&[&p], &d.path().join("t"), "jpg", 0, false)[0];
    let c = image::open(r["path"].as_str().unwrap()).unwrap().to_rgb8()[(50, 50)];
    assert!(c[0] > 250 && c[1].abs_diff(127) < 6, "{c:?}");
    fs::write(&p, b"\x89PNG\r\n\x1a\nnope").unwrap();
    let r = shrink(&[&p, &paths[0]], &d.path().join("u"), "same", 0, false);
    assert_eq!(r[0]["state"], "damaged");
    assert!(r[1]["path"].is_string());
}

#[test]
fn photos_turn_upright_and_lose_their_place() {
    use img_parts::{Bytes, ImageEXIF, jpeg::Jpeg};
    let d = tempfile::tempdir().unwrap();
    // Left half red, right half blue, marked "turn right by 90°"
    let img = image::RgbImage::from_fn(400, 200, |x, _| image::Rgb(if x < 200 { [220, 0, 0] } else { [0, 0, 220] }));
    let mut b = Vec::new();
    img.write_to(&mut std::io::Cursor::new(&mut b), image::ImageFormat::Jpeg).unwrap();
    let mut j = Jpeg::from_bytes(Bytes::from(b)).unwrap();
    let mut e = b"II*\0\x08\0\0\0\x02\0".to_vec();
    e.extend([0x12, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0]);
    e.extend([0x0F, 1, 2, 0, 9, 0, 0, 0, 38, 0, 0, 0]);
    e.extend([0; 4]);
    e.extend(b"GPS-HOME\0");
    j.set_exif(Some(Bytes::from(e)));
    let p = d.path().join("photo.JPG");
    fs::write(&p, j.encoder().bytes()).unwrap();
    for (format, keep) in [("same", false), ("same", true), ("webp", false), ("webp", true), ("png", false), ("png", true)] {
        let r = &shrink(&[&p], &d.path().join("o"), format, 0, keep)[0];
        let out = PathBuf::from(r["path"].as_str().unwrap());
        let raw = fs::read(&out).unwrap();
        assert_eq!(raw.windows(8).any(|w| w == b"GPS-HOME"), keep, "{format} {keep}");
        let mut dec = image::ImageReader::open(&out).unwrap().with_guessed_format().unwrap().into_decoder().unwrap();
        let turn = image::ImageDecoder::orientation(&mut dec).unwrap();
        let mut i = image::DynamicImage::from_decoder(dec).unwrap();
        i.apply_orientation(turn);
        assert_eq!((i.width(), i.height()), (200, 400), "{format} {keep} {r}");
        let i = i.to_rgb8();
        assert!(i[(100, 50)][0] > 180 && i[(100, 350)][2] > 180, "{format} {keep} is upside down");
    }
}

#[test]
fn a_new_version_must_be_signed() {
    use ingun_core::update;
    let list = include_str!("data/update/update.json");
    let sig = include_str!("data/update/update.json.sig");
    let key = include_str!("data/update/test.pub");
    let r = update::read(list, sig, key).unwrap();
    assert_eq!(r.version, "9.9.9");
    assert_eq!(update::read(&list.replace("9.9.9", "9.9.8"), sig, key).unwrap_err().code, "bad_update");
    assert_eq!(update::read(list, "", key).unwrap_err().code, "bad_update");
    // The app itself trusts only the release key.
    assert_eq!(update::read(list, sig, update::KEY).unwrap_err().detail, "signature");
    let d = tempfile::tempdir().unwrap();
    let f = d.path().join("a.bin");
    std::fs::write(&f, "abc").unwrap();
    update::check_file(&f, &r.files["a.bin"].sha256).unwrap();
    std::fs::write(&f, "abd").unwrap();
    assert_eq!(update::check_file(&f, &r.files["a.bin"].sha256).unwrap_err().code, "bad_update");
}
