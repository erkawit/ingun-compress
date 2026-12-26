//! Key pairs. A pair holds an age post-quantum hybrid key (ML-KEM-768 with
//! X25519), which opens files, and an Ed25519 key, which proves who made them.
use std::collections::HashMap;
use std::io::{Read, Write};
use std::path::Path;
use std::str::FromStr;
use std::sync::{Arc, LazyLock, Mutex};

use age::secrecy::{ExposeSecret, SecretString};
use base64::Engine;
use base64::prelude::{BASE64_STANDARD, BASE64_URL_SAFE_NO_PAD};
use ed25519_dalek::{Signature, SigningKey, VerifyingKey};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use unicode_normalization::UnicodeNormalization;
use zeroize::Zeroizing;

use crate::job::{Fail, Res, fail};

const PREFIX: &str = "ingun-pub-1.";
/// scrypt with N = 2^17: about 128 MB and a fraction of a second.
const WORK: u8 = 17;
const MAX_WORK: u8 = 20;

#[derive(Clone)]
pub struct PublicKey {
    pub text: String,
    pub lock: age::pq::Recipient,
    pub verify: VerifyingKey,
}

impl PublicKey {
    fn new(lock: age::pq::Recipient, verify: VerifyingKey) -> Self {
        let body = format!("{}.{}", BASE64_URL_SAFE_NO_PAD.encode(verify.as_bytes()), lock);
        let sum = &hex(&Sha256::digest(body.as_bytes()))[..8];
        PublicKey { text: format!("{PREFIX}{body}.{sum}"), lock, verify }
    }

    /// Reads a key on its own, wrapped by an email program, or inside a key file.
    pub fn parse(input: &str) -> Res<Self> {
        let clean: String = input.chars().filter(|c| !c.is_whitespace()).collect();
        let bad = || Fail { code: "bad_key", detail: "not a public key".into() };
        let at = clean.find(PREFIX).ok_or_else(bad)?;
        let rest = &clean[at + PREFIX.len()..];
        let mut parts = rest.split('.');
        let (sign, lock, sum) = (parts.next().ok_or_else(bad)?, parts.next().ok_or_else(bad)?, parts.next().ok_or_else(bad)?);
        let sum = sum.get(..8).ok_or_else(bad)?;
        if hex(&Sha256::digest(format!("{sign}.{lock}").as_bytes()))[..8] != *sum {
            return fail("bad_key", "the key is incomplete or changed");
        }
        let sign: [u8; 32] = BASE64_URL_SAFE_NO_PAD.decode(sign).ok().and_then(|b| b.try_into().ok()).ok_or_else(bad)?;
        let verify = VerifyingKey::from_bytes(&sign).map_err(|_| bad())?;
        if verify.is_weak() {
            return Err(bad());
        }
        Ok(PublicKey::new(age::pq::Recipient::from_str(lock).map_err(|_| bad())?, verify))
    }

    pub fn id(&self) -> String {
        hex(&Sha256::digest(self.text.as_bytes()))
    }

    /// 80 bits, short enough to read out on the phone.
    pub fn fingerprint(&self) -> String {
        let id = self.id().to_uppercase();
        (0..5).map(|i| &id[i * 4..i * 4 + 4]).collect::<Vec<_>>().join(" ")
    }
}

pub struct KeyPair {
    pub open: age::pq::Identity,
    pub sign: SigningKey,
    pub public: PublicKey,
}

/// The key file. Only `secret` is confidential, and it is encrypted.
#[derive(Serialize, Deserialize)]
pub struct KeyFile {
    app: String,
    r#type: String,
    pub name: String,
    pub created: String,
    pub public: String,
    secret: String,
}

#[derive(Serialize, Deserialize)]
struct Secret {
    open: String,
    sign: String,
}

static UNLOCKED: LazyLock<Mutex<HashMap<String, Arc<KeyPair>>>> = LazyLock::new(Default::default);

pub fn unlocked(id: &str) -> Res<Arc<KeyPair>> {
    match UNLOCKED.lock().unwrap().get(id) {
        Some(k) => Ok(k.clone()),
        None => fail("key_locked", ""),
    }
}

pub fn all_unlocked() -> Vec<Arc<KeyPair>> {
    UNLOCKED.lock().unwrap().values().cloned().collect()
}

pub fn lock_all() {
    UNLOCKED.lock().unwrap().clear();
}

impl KeyPair {
    pub fn generate() -> Res<Self> {
        let mut seed = Zeroizing::new([0u8; 32]);
        getrandom::fill(seed.as_mut()).map_err(|e| Fail { code: "internal", detail: e.to_string() })?;
        Ok(Self::new(age::pq::Identity::generate(), SigningKey::from_bytes(&seed)))
    }

    fn new(open: age::pq::Identity, sign: SigningKey) -> Self {
        let public = PublicKey::new(open.to_public(), sign.verifying_key());
        KeyPair { open, sign, public }
    }

    fn seal(&self, passphrase: &str) -> Res<String> {
        let secret = Secret {
            open: self.open.to_string().expose_secret().to_owned(),
            sign: BASE64_STANDARD.encode(self.sign.to_bytes()),
        };
        let plain = Zeroizing::new(serde_json::to_vec(&secret).unwrap());
        let mut sealed = Vec::new();
        let mut w = password_lock(passphrase)?.wrap_output(&mut sealed)?;
        w.write_all(&plain)?;
        w.finish()?;
        Ok(BASE64_STANDARD.encode(sealed))
    }
}

impl KeyFile {
    pub fn create(name: &str, passphrase: &str, pair: &KeyPair) -> Res<Self> {
        Ok(KeyFile {
            app: "IngUn Compress".into(),
            r#type: "private-key".into(),
            name: name.into(),
            created: chrono::Utc::now().to_rfc3339_opts(chrono::SecondsFormat::Secs, true),
            public: pair.public.text.clone(),
            secret: pair.seal(passphrase)?,
        })
    }

    pub fn read(path: &Path) -> Res<Self> {
        if std::fs::metadata(path)?.len() > 1 << 20 {
            return fail("bad_key", "too large");
        }
        match serde_json::from_slice::<KeyFile>(&std::fs::read(path)?) {
            Ok(k) if k.r#type == "private-key" => Ok(k),
            _ => fail("bad_key", "not a private key file"),
        }
    }

    /// Replaces the file in one step, so a crash never leaves half a key.
    pub fn write(&self, path: &Path) -> Res<()> {
        if let Some(p) = path.parent() {
            std::fs::create_dir_all(p)?;
        }
        let temp = path.with_extension("tmp");
        let _ = std::fs::remove_file(&temp);
        let mut o = std::fs::File::options();
        o.write(true).create_new(true);
        #[cfg(unix)]
        std::os::unix::fs::OpenOptionsExt::mode(&mut o, 0o600);
        let mut f = o.open(&temp)?;
        f.write_all(&serde_json::to_vec_pretty(self).unwrap())?;
        f.sync_all()?;
        drop(f);
        std::fs::rename(&temp, path)?;
        Ok(())
    }

    pub fn open(&self, passphrase: &str) -> Res<KeyPair> {
        let bad = || Fail { code: "bad_key", detail: "damaged private key".into() };
        let sealed = BASE64_STANDARD.decode(&self.secret).map_err(|_| bad())?;
        let mut plain = Zeroizing::new(Vec::new());
        password_open(&sealed[..], passphrase)?.take(1 << 16).read_to_end(&mut plain)?;
        let s: Secret = serde_json::from_slice(&plain).map_err(|_| bad())?;
        let seed: [u8; 32] = BASE64_STANDARD.decode(&s.sign).ok().and_then(|b| b.try_into().ok()).ok_or_else(bad)?;
        let pair = KeyPair::new(age::pq::Identity::from_str(&s.open).map_err(|_| bad())?, SigningKey::from_bytes(&seed));
        // Someone could have swapped the readable part to redirect future files.
        if pair.public.text != self.public {
            return fail("bad_key", "the public half does not belong to this private key");
        }
        Ok(pair)
    }

    pub fn unlock(&self, passphrase: &str) -> Res<String> {
        let pair = self.open(passphrase)?;
        let id = pair.public.id();
        UNLOCKED.lock().unwrap().insert(id.clone(), Arc::new(pair));
        Ok(id)
    }

    pub fn change_passphrase(&mut self, old: &str, new: &str) -> Res<()> {
        self.secret = self.open(old)?.seal(new)?;
        Ok(())
    }
}

/// The same password typed on two systems can differ in bytes; NFC settles that.
pub fn password(p: &str) -> String {
    p.nfc().collect()
}

pub fn password_lock(p: &str) -> Res<age::Encryptor> {
    let mut r = age::scrypt::Recipient::new(SecretString::from(password(p)));
    r.set_work_factor(WORK);
    age::Encryptor::with_recipients(std::iter::once(&r as _)).map_err(|e| Fail { code: "internal", detail: e.to_string() })
}

pub fn password_open<R: Read>(input: R, p: &str) -> Res<age::stream::StreamReader<R>> {
    let d = age::Decryptor::new(input).map_err(age_fail)?;
    if !d.is_scrypt() {
        return fail("damaged", "not locked with a password");
    }
    let mut id = age::scrypt::Identity::new(SecretString::from(password(p)));
    id.set_max_work_factor(MAX_WORK);
    d.decrypt(std::iter::once(&id as _)).map_err(age_fail)
}

pub fn age_fail(e: age::DecryptError) -> Fail {
    use age::DecryptError::*;
    let code = match &e {
        DecryptionFailed | KeyDecryptionFailed => "wrong_password",
        NoMatchingKeys => "not_for_you",
        UnknownFormat => "unsupported",
        ExcessiveWork { .. } => "unsupported",
        Io(_) | InvalidHeader | InvalidMac => "damaged",
        _ => "unsupported",
    };
    Fail { code, detail: e.to_string() }
}

pub fn verify(key: &VerifyingKey, message: &[u8], sig: &[u8]) -> bool {
    Signature::from_slice(sig).is_ok_and(|s| key.verify_strict(message, &s).is_ok())
}

pub fn hex(b: &[u8]) -> String {
    b.iter().map(|b| format!("{b:02x}")).collect()
}
