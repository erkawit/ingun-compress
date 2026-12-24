//! The `.ingun` container: a zstd-compressed tar inside a standard age file.
//!
//! Files locked for a person end with one more tar entry, a signature over all
//! tar bytes before it, the sender's key and the list of people it was locked
//! for. That list stops a recipient from locking the signed contents again for
//! someone else in the sender's name.
use std::io::{self, Read, Write};

use base64::Engine;
use base64::prelude::BASE64_STANDARD;
use ed25519_dalek::Signer;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha512};

use crate::job::{Res, fail};
use crate::keys::{KeyPair, PublicKey, verify};

pub const SIGNATURE: &str = ".ingun-signature";
pub const MAGIC: &[u8] = b"age-encryption.org/";

#[derive(Serialize, Deserialize)]
pub struct Signed {
    v: u32,
    pub from: String,
    pub to: Vec<String>,
    sig: String,
}

fn message(hash: &[u8], from: &str, to: &[String]) -> Vec<u8> {
    let mut m = b"ingun-compress signature v1\n".to_vec();
    m.extend_from_slice(hash);
    m.extend_from_slice(from.as_bytes());
    for t in to {
        m.push(b'\n');
        m.extend_from_slice(t.as_bytes());
    }
    m
}

impl Signed {
    pub fn new(hash: &[u8], me: &KeyPair, to: &[PublicKey]) -> Self {
        let to: Vec<String> = to.iter().map(|k| k.id()).collect();
        let from = me.public.text.clone();
        let sig = me.sign.sign(&message(hash, &from, &to));
        Signed { v: 1, sig: BASE64_STANDARD.encode(sig.to_bytes()), from, to }
    }

    /// Who sent it, or an error when anything does not fit together.
    pub fn check(&self, hash: &[u8], me: &PublicKey) -> Res<PublicKey> {
        let from = PublicKey::parse(&self.from)?;
        let sig = BASE64_STANDARD.decode(&self.sig).unwrap_or_default();
        if self.v != 1 || from.text != self.from || !verify(&from.verify, &message(hash, &self.from, &self.to), &sig) {
            return fail("bad_signature", "the signature does not match");
        }
        if !self.to.contains(&me.id()) {
            return fail("bad_signature", "signed for someone else");
        }
        Ok(from)
    }
}

pub struct HashWriter<W> {
    pub inner: W,
    pub hash: Sha512,
}

impl<W: Write> Write for HashWriter<W> {
    fn write(&mut self, buf: &[u8]) -> io::Result<usize> {
        let n = self.inner.write(buf)?;
        self.hash.update(&buf[..n]);
        Ok(n)
    }
    fn flush(&mut self) -> io::Result<()> {
        self.inner.flush()
    }
}

/// Hashes everything except the last 512 bytes read: once the header of the
/// signature entry has arrived, the hash covers exactly what came before it.
pub struct LagHash<R> {
    inner: R,
    pub hash: Sha512,
    held: Vec<u8>,
}

impl<R> LagHash<R> {
    pub fn new(inner: R) -> Self {
        LagHash { inner, hash: Sha512::new(), held: Vec::with_capacity(1024) }
    }
    pub fn before_header(&self) -> Vec<u8> {
        self.hash.clone().finalize().to_vec()
    }
}

impl<R: Read> Read for LagHash<R> {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        let n = self.inner.read(buf)?;
        self.held.extend_from_slice(&buf[..n]);
        if self.held.len() > 512 {
            let cut = self.held.len() - 512;
            self.hash.update(&self.held[..cut]);
            self.held.drain(..cut);
        }
        Ok(n)
    }
}
