fn main() {
    // The RAR reader is C++, and its crate names the runtime only on desktops.
    match std::env::var("CARGO_CFG_TARGET_OS").as_deref() {
        Ok("android") => println!("cargo:rustc-link-lib=static=c++_static\ncargo:rustc-link-lib=static=c++abi"),
        Ok("ios") => println!("cargo:rustc-link-lib=c++"),
        _ => {}
    }
    println!("cargo:rerun-if-changed=build.rs");
}
