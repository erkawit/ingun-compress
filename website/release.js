// Single place for facts about the app. Edit this file when the app changes; the pages read everything from here.
// published: false shows "download coming soon" and hides every download link.
window.RELEASE = {
  published: true,
  version: "1.3.0",
  sums: "download/1.3.0/SHA256SUMS.txt",
  // Windows and Mac installers are offered as .zip: browsers often refuse a direct .exe or .dmg.
  windows: { url: "download/1.3.0/IngUn-Compress-Windows.zip", size: "13.9 MB", portable: "download/1.3.0/IngUn-Compress-Portable.zip", portableSize: "17.4 MB", requires: "Windows 10 (1809)+ 64-bit" },
  mac: { url: "download/1.3.0/IngUn-Compress-Mac.zip", size: "27.4 MB", requires: "macOS 12+, Apple silicon / Intel" },
  android: { url: "download/1.3.0/IngUn-Compress.apk", size: "36.6 MB", requires: "Android 7+" },
  // Served by the GitHub release itself. The first is the main button; the others are listed under it.
  linux: { url: "https://github.com/erkawit/ingun-compress/releases/download/v1.3.0/IngUn-Compress-x86_64.AppImage", size: "42.3 MB", requires: "64-bit Intel/AMD, ARM64", files: [
    ["Intel/AMD", [["AppImage", "https://github.com/erkawit/ingun-compress/releases/download/v1.3.0/IngUn-Compress-x86_64.AppImage"], [".deb", "https://github.com/erkawit/ingun-compress/releases/download/v1.3.0/IngUn-Compress-amd64.deb"], [".rpm", "https://github.com/erkawit/ingun-compress/releases/download/v1.3.0/IngUn-Compress-x86_64.rpm"]]],
    ["ARM64", [["AppImage", "https://github.com/erkawit/ingun-compress/releases/download/v1.3.0/IngUn-Compress-aarch64.AppImage"], [".deb", "https://github.com/erkawit/ingun-compress/releases/download/v1.3.0/IngUn-Compress-arm64.deb"], [".rpm", "https://github.com/erkawit/ingun-compress/releases/download/v1.3.0/IngUn-Compress-aarch64.rpm"]]]
  ] },
  // From release v1.3.0, 2026-12-29.
  // Images: ICO, TIFF, BMP and GIF are read and written as JPG, PNG or WebP. Animated pictures are left as they are.
  formats: {
    create: [".ingun", "ZIP", "7Z", "TAR", "TAR.GZ", "TAR.XZ", "TAR.ZST"],
    open: ["RAR", "TAR.BZ2", "GZ", "BZ2", "XZ", "ZST"],
    images: ["JPG", "PNG", "WEBP", "GIF", "BMP", "TIFF", "ICO"]
  }
};
