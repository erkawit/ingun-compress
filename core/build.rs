use std::{env, fs};

fn main() {
    // The RAR reader is C++, and what its crate links to suits only some systems.
    match env::var("CARGO_CFG_TARGET_OS").as_deref() {
        Ok("android") => {
            println!("cargo:rustc-cdylib-link-arg=-lc++_static\ncargo:rustc-cdylib-link-arg=-lc++abi");
            // Threads are part of Android's C library, so the libpthread it asks for is empty.
            let out = env::var("OUT_DIR").unwrap();
            fs::write(format!("{out}/libpthread.a"), "!<arch>\n").unwrap();
            println!("cargo:rustc-link-search=native={out}");
        }
        Ok("ios") => println!("cargo:rustc-link-lib=c++"),
        // For its registry and random number calls.
        Ok("windows") => println!("cargo:rustc-link-lib=advapi32"),
        _ => {}
    }
    println!("cargo:rerun-if-changed=build.rs");
}
