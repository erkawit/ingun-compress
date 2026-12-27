//! Decides whether a new version really comes from the maker of this app.
//!
//! A release has a list of its files, signed with the key that also signs the
//! APK. Its public half is in `release.pub`.
use std::collections::BTreeMap;
use std::fs::File;
use std::io;
use std::path::Path;

use base64::{Engine, prelude::BASE64_STANDARD};
use rsa::pkcs1v15::{Signature, VerifyingKey};
use rsa::pkcs8::DecodePublicKey;
use rsa::signature::Verifier;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

use crate::job::{Res, fail};

pub const KEY: &str = include_str!("../release.pub");

#[derive(Serialize, Deserialize, Debug)]
pub struct Release {
    pub version: String,
    pub files: BTreeMap<String, Entry>,
}

#[derive(Serialize, Deserialize, Debug)]
pub struct Entry {
    pub size: u64,
    pub sha256: String,
}

/// Reads the list after checking its signature against `key`, a public key in PEM.
pub fn read(text: &str, signature: &str, key: &str) -> Res<Release> {
    let bad = |what: &str| fail("bad_update", what);
    let der = key.lines().filter(|l| !l.starts_with("-----")).collect::<String>();
    let Ok(key) = BASE64_STANDARD.decode(der) else { return bad("key") };
    let Ok(key) = rsa::PublicKey::from_public_key_der(&key) else { return bad("key") };
    let Ok(sig) = BASE64_STANDARD.decode(signature.split_whitespace().collect::<String>()) else { return bad("signature") };
    let Ok(sig) = Signature::try_from(sig.as_slice()) else { return bad("signature") };
    if VerifyingKey::<Sha256>::new(key).verify(text.as_bytes(), &sig).is_err() {
        return bad("signature");
    }
    serde_json::from_str(text).or_else(|e| fail("bad_update", e))
}

/// Fails unless the downloaded file is the one the list names.
pub fn check_file(path: &Path, sha256: &str) -> Res<()> {
    let mut hash = Sha256::new();
    io::copy(&mut File::open(path)?, &mut HashWriter(&mut hash))?;
    let got = hash.finalize().iter().map(|b| format!("{b:02x}")).collect::<String>();
    if got == sha256.to_lowercase() { Ok(()) } else { fail("bad_update", "the file differs") }
}

struct HashWriter<'a>(&'a mut Sha256);

impl io::Write for HashWriter<'_> {
    fn write(&mut self, buf: &[u8]) -> io::Result<usize> {
        self.0.update(buf);
        Ok(buf.len())
    }
    fn flush(&mut self) -> io::Result<()> {
        Ok(())
    }
}
