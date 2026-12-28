<img src="design/logo-mark.png" width="120" alt="">

# IngUn Compress

แอพบีบอัดไฟล์ทุกนามสกุล ลดขนาดรูปภาพ และล็อกไฟล์ให้ส่งทางอีเมลได้อย่างปลอดภัย สำหรับ Windows, Mac, Linux และ Android พร้อมโปรเจกต์สำหรับ iOS

Compresses any file, makes pictures smaller, and locks files so they are safe to email. For Windows 10/11, macOS 12+, Linux and Android 7+, with an iOS 15+ project. One Flutter interface over a Rust core. Everything runs on the device; the app goes online only to look for and download new versions of itself.

ดาวน์โหลดและคู่มือ / Downloads and guide: https://ingun-compress.vercel.app/

## What it does

| | |
| --- | --- |
| Creates | ZIP, 7Z, TAR, TAR.GZ, TAR.XZ, TAR.ZST, .ingun |
| Opens | the above, RAR, TAR.BZ2, and single GZ, BZ2, XZ, ZST files |
| Pictures in | JPG, PNG, WebP, GIF, BMP, TIFF, ICO |
| Pictures out | JPG, PNG, WebP. Animated ones are left alone |
| Password | .ingun, ZIP (AES-256), 7Z (AES-256) |
| One person | .ingun, with public and private keys |
| Extracts to | A folder of choice. Beside the archive on computers and Download/IngUn Compress on Android unless another is chosen; always the app's own folder on iOS |
| Folders | On computers and Android the app starts in its own file browser, and can look inside archives and take out single files. Android asks the person to allow access to all files first; without it, files are chosen through the system |

## How locking works

A `.ingun` file is a zstd-compressed tar inside a standard [age](https://age-encryption.org/v1) file. No cryptography was invented here.

- **Password**: scrypt (N = 2^17) and ChaCha20-Poly1305.
- **One person**: age's post-quantum recipients, ML-KEM-768 with X25519. The file opens for the recipient and the sender, nobody else.
- **Sender**: files for one person carry an Ed25519 signature over all contents and over the list of recipients. Without a valid one, nothing is extracted.
- **Private key**: kept on the device, encrypted with its password, and never shown or sent. It locks itself after 15 minutes without use.
- **Public key**: safe to send anywhere. Compare the check code by phone once, since email alone cannot prove whose key it is.

What it does not hide: the name of the `.ingun` file, its rough size, and the email's subject and text. ZIP with a password also shows the names of the files inside. A forgotten password or lost private key cannot be recovered; the Keys page makes a backup.

The key-locked format can be opened without this app: `age -d -i key.txt file.ingun | zstd -d | tar x`, given the age identity.

## Updates

Once a day, when it opens, the app reads `update.json` from the latest GitHub release and offers a newer version. This can be turned off under Settings. The list is signed with the same key as the APK, and the app installs nothing unless that signature (`core/release.pub`) and the file's SHA-256 are right.

| | |
| --- | --- |
| Windows | Runs the installer silently and opens again. A portable copy leads to the website instead |
| macOS | Replaces the app and opens again, or opens the disk image where it may not change Applications |
| Linux | Replaces the AppImage and opens again. The .deb and .rpm lead to the website instead |
| Android | Hands the APK to the system, which may ask to confirm |

## Main app for archives

Settings shows which archive types open with this app. macOS lets the app change that, after asking on newer versions, and Linux at once. Windows and Android let only the person choose, so the button leads to the system's own page.

## IngUn Explorer

Where [IngUn Explorer](https://github.com/erkawit/ingun-explorer) is installed, on Windows, macOS and Android, results and the files in the app's own list open there. Elsewhere the system's file manager shows them.

## Linux

For 64-bit Intel/AMD and ARM computers. Flutter has no 32-bit Linux.

| | |
| --- | --- |
| .deb | Debian 11, Ubuntu 20.04, Mint 20 and newer. On ARM: Debian 12, Ubuntu 22.04 and newer |
| .rpm | Fedora, RHEL 9, openSUSE Leap 15.6 and newer |
| AppImage | Everything else, also Arch, Alpine, NixOS and older systems. Allow it to run in its properties, or with `chmod +x`, then double-click |

The AppImage uses the system's GTK 3 and OpenGL. Where they are missing or too old, it uses its own copies, down to the C library, and draws without the graphics card, which is slower. `INGUN_OWN=1` makes it do so anywhere. The licenses of these copies are inside, in `own/licenses`.

## Build

Needs Flutter 3.50 and Rust through rustup. Flutter builds `core/` by itself (`hook/build.dart`).

```
flutter pub get
flutter build windows --release     # then installer\ingun.iss
flutter build macos --release && bash installer/mac/build.sh
flutter build linux --release       # then installer/linux/build.sh, on Ubuntu 20.04, or 22.04 for ARM
flutter build apk --release         # then tool/sign_apk.sh
flutter build ios --release         # needs an Apple Developer team in Xcode
(cd core && cargo test --release) && flutter test
```

| Folder | |
| --- | --- |
| `core/` | Formats, encryption and pictures, in Rust |
| `lib/` | The interface |
| `installer/`, `tool/` | Installers, signing, icons and checks |

The website and the files it offers are in the branch `website`, which Vercel serves. They are kept out of this branch because the installers are large.

Publishing a release on GitHub, tagged like `v1.0.0`, builds, tests and attaches the installers and the signed `update.json`. The tag must match the version in `pubspec.yaml`, which is also in `lib/update.dart`, `core/Cargo.toml` and `installer/ingun.iss`. The APK is signed with the key in the Actions secret `INGUN_SIGNING_KEY`; its public certificate is `android/signing/cert.pem`.

Publish it as a pre-release first: apps keep seeing the previous release until the files are attached. Then make it the latest release, and run the workflow *Update test*, in which the previous version updates itself to it.

### iOS

The project builds and starts in the simulator. To ship it: open `ios/Runner.xcworkspace`, choose a team under Signing, archive, and upload. Answer the App Store's encryption question with yes, standard algorithms.

## Parts

UnRAR source code by Alexander Roshal opens RAR files. It may not be used to develop a RAR compatible archiver. Its license and those of all other parts are in the app under Settings.
