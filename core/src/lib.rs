//! The part of IngUn Compress that handles files. The app talks to it through
//! three C functions and JSON.
pub mod folders;
pub mod job;
pub mod keys;
pub mod pack;
pub mod paths;
pub mod pictures;
pub mod sealed;
pub mod unpack;
pub mod update;

use std::ffi::{CStr, CString, c_char};
use std::path::PathBuf;
use std::sync::atomic::Ordering::Relaxed;

use serde::Deserialize;
use serde_json::{Value, json};

use job::{Fail, Res, fail};
use keys::{KeyFile, KeyPair, PublicKey};

#[derive(Deserialize)]
#[serde(tag = "do", rename_all = "snake_case")]
enum Ask {
    Pack {
        job: u64,
        inputs: Vec<PathBuf>,
        output: PathBuf,
        format: String,
        level: pack::Level,
        #[serde(default)]
        lock: pack::Lock,
    },
    Inspect { path: PathBuf },
    Unpack { job: u64, path: PathBuf, dest: PathBuf, password: Option<String>, #[serde(default)] only: Vec<String> },
    /// The usual folders and the drives.
    Places,
    /// What is in a folder.
    List { path: PathBuf },
    Pictures { job: u64, inputs: Vec<PathBuf>, dest: Option<PathBuf>, options: pictures::Options },
    KeyCreate { file: PathBuf, name: String, password: String },
    KeyRead { file: PathBuf },
    KeyUnlock { file: PathBuf, password: String },
    KeyPassword { file: PathBuf, old: String, new: String },
    KeyLockAll,
    PublicRead { text: String },
    /// The files of a release, if its signature is right.
    UpdateRead { text: String, signature: String },
    UpdateFile { path: PathBuf, sha256: String },
    Version,
}

fn public(k: &PublicKey) -> Value {
    json!({ "id": k.id(), "key": k.text, "fingerprint": k.fingerprint() })
}

fn run(ask: Ask) -> Res<Value> {
    let ok = |v: Value| Ok(v);
    match ask {
        Ask::Pack { job: id, inputs, output, format, level, lock } => {
            let j = job::job(id);
            let r = pack::pack(&inputs, &output, &format, level, &lock, &j);
            if j.cancel.load(Relaxed) && r.is_err() {
                return fail("cancelled", "");
            }
            let m = r?;
            ok(json!({ "path": m.path, "from": m.from, "to": m.to, "skipped": m.skipped }))
        }
        Ask::Inspect { path } => ok(serde_json::to_value(unpack::inspect(&path)?).unwrap()),
        Ask::Places => ok(serde_json::to_value(folders::places()).unwrap()),
        Ask::List { path } => ok(serde_json::to_value(folders::list(&path)?).unwrap()),
        Ask::Unpack { job: id, path, dest, password, only } => {
            ok(serde_json::to_value(unpack::unpack(&path, &dest, password.as_deref(), &only, &job::job(id))?).unwrap())
        }
        Ask::Pictures { job: id, inputs, dest, options } => {
            ok(serde_json::to_value(pictures::shrink_all(&inputs, dest.as_deref(), &options, &job::job(id))?).unwrap())
        }
        Ask::KeyCreate { file, name, password } => {
            if file.exists() {
                return fail("io", "the key file exists");
            }
            let pair = KeyPair::generate()?;
            let k = KeyFile::create(&name, &password, &pair)?;
            k.write(&file)?;
            // Proves that the saved file opens before anyone relies on it.
            KeyFile::read(&file)?.unlock(&password)?;
            ok(public(&pair.public))
        }
        Ask::KeyRead { file } => {
            let k = KeyFile::read(&file)?;
            let mut v = public(&PublicKey::parse(&k.public)?);
            v["name"] = json!(k.name);
            v["created"] = json!(k.created);
            ok(v)
        }
        Ask::KeyUnlock { file, password } => ok(json!({ "id": KeyFile::read(&file)?.unlock(&password)? })),
        Ask::KeyPassword { file, old, new } => {
            let mut k = KeyFile::read(&file)?;
            k.change_passphrase(&old, &new)?;
            k.write(&file)?;
            ok(json!({}))
        }
        Ask::KeyLockAll => {
            keys::lock_all();
            ok(json!({}))
        }
        Ask::PublicRead { text } => {
            let mut v = public(&PublicKey::parse(&text)?);
            // A key file also carries the name its owner chose.
            if let Ok(f) = serde_json::from_str::<Value>(&text) {
                v["name"] = f["name"].clone();
            }
            ok(v)
        }
        Ask::UpdateRead { text, signature } => {
            ok(serde_json::to_value(update::read(&text, &signature, update::KEY)?).unwrap())
        }
        Ask::UpdateFile { path, sha256 } => {
            update::check_file(&path, &sha256)?;
            ok(json!({}))
        }
        Ask::Version => ok(json!({ "version": env!("CARGO_PKG_VERSION") })),
    }
}

/// Answers `{"ok": …}` or `{"error": code, "detail": …}`.
pub fn call(text: &str) -> String {
    let r = match serde_json::from_str::<Ask>(text) {
        Ok(a) => std::panic::catch_unwind(|| run(a)).unwrap_or_else(|_| fail("internal", "unexpected failure")),
        Err(e) => fail("internal", e),
    };
    match r {
        Ok(v) => json!({ "ok": v }),
        Err(Fail { code, detail }) => json!({ "error": code, "detail": detail }),
    }
    .to_string()
}

fn give(s: String) -> *mut c_char {
    CString::new(s.replace('\0', "")).unwrap().into_raw()
}

/// Does one task and returns when it is finished. Free the answer with [`ingun_free`].
///
/// # Safety
/// `ask` must be a valid zero-terminated string.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ingun_call(ask: *const c_char) -> *mut c_char {
    give(match unsafe { CStr::from_ptr(ask) }.to_str() {
        Ok(s) => call(s),
        Err(e) => json!({ "error": "internal", "detail": e.to_string() }).to_string(),
    })
}

/// How far a job is. `what`: 0 looks, 1 cancels, 2 forgets the job.
#[unsafe(no_mangle)]
pub extern "C" fn ingun_job(id: u64, what: i32) -> *mut c_char {
    if what == 2 {
        job::forget(id);
        return give("{}".into());
    }
    let j = job::job(id);
    if what == 1 {
        j.cancel.store(true, Relaxed);
    }
    give(json!({ "done": j.done.load(Relaxed), "total": j.total.load(Relaxed), "name": *j.name.lock().unwrap() }).to_string())
}

/// # Safety
/// `s` must come from this library and be freed once.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ingun_free(s: *mut c_char) {
    if !s.is_null() {
        drop(unsafe { CString::from_raw(s) });
    }
}
