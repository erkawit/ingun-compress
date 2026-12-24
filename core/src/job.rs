//! Progress, cancelling and errors shared by every task.
use std::collections::HashMap;
use std::io::{self, Read};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering::Relaxed};
use std::sync::{Arc, LazyLock, Mutex};

/// What went wrong, as a code the interface translates, plus technical detail.
#[derive(Debug)]
pub struct Fail {
    pub code: &'static str,
    pub detail: String,
}

pub type Res<T> = Result<T, Fail>;

pub fn fail<T>(code: &'static str, detail: impl ToString) -> Res<T> {
    Err(Fail { code, detail: detail.to_string() })
}

impl From<io::Error> for Fail {
    fn from(e: io::Error) -> Self {
        let code = match e.kind() {
            io::ErrorKind::StorageFull | io::ErrorKind::QuotaExceeded => "disk_full",
            io::ErrorKind::PermissionDenied => "no_access",
            io::ErrorKind::NotFound => "not_found",
            _ => "io",
        };
        Fail { code, detail: e.to_string() }
    }
}

#[derive(Default)]
pub struct Job {
    pub done: AtomicU64,
    pub total: AtomicU64,
    pub cancel: AtomicBool,
    pub name: Mutex<String>,
}

static JOBS: LazyLock<Mutex<HashMap<u64, Arc<Job>>>> = LazyLock::new(Default::default);

/// Finds the job with this number, or makes it. Either side may ask first.
pub fn job(id: u64) -> Arc<Job> {
    JOBS.lock().unwrap().entry(id).or_default().clone()
}

pub fn forget(id: u64) {
    JOBS.lock().unwrap().remove(&id);
}

impl Job {
    pub fn check(&self) -> io::Result<()> {
        if self.cancel.load(Relaxed) { Err(io::Error::other("cancelled")) } else { Ok(()) }
    }

    pub fn start(&self, name: &str) -> io::Result<()> {
        *self.name.lock().unwrap() = name.to_owned();
        self.check()
    }

    pub fn add(&self, n: u64) {
        self.done.fetch_add(n, Relaxed);
    }

    pub fn read<R: Read>(&self, inner: R) -> Track<'_, R> {
        Track { inner, job: self }
    }
}

/// Counts what passes through and stops when the job is cancelled.
pub struct Track<'a, R> {
    inner: R,
    job: &'a Job,
}

impl<R: Read> Read for Track<'_, R> {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        self.job.check()?;
        let n = self.inner.read(buf)?;
        self.job.add(n as u64);
        Ok(n)
    }
}

impl<R: io::Seek> io::Seek for Track<'_, R> {
    fn seek(&mut self, to: io::SeekFrom) -> io::Result<u64> {
        self.inner.seek(to)
    }
}

pub fn threads() -> usize {
    let n = std::thread::available_parallelism().map_or(1, |n| n.get());
    if MOBILE { n.min(3) } else { n.min(16) }
}

pub const MOBILE: bool = cfg!(any(target_os = "android", target_os = "ios"));
