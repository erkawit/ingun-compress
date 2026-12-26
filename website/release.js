// Single place for facts about the app. Edit this file when the app changes; the pages read everything from here.
// published: false shows "download coming soon" and hides every download link.
window.RELEASE = {
  published: true,
  version: "1.1.0",
  sums: "download/1.1.0/SHA256SUMS.txt",
  // Windows and Mac installers are offered as .zip: browsers often refuse a direct .exe or .dmg.
  windows: { url: "download/1.1.0/IngUn-Compress-Windows.zip", size: "13.8 MB", portable: "download/1.1.0/IngUn-Compress-Portable.zip", portableSize: "17.3 MB", requires: "Windows 10 (1809)+ 64-bit" },
  mac: { url: "download/1.1.0/IngUn-Compress-Mac.zip", size: "27.0 MB", requires: "macOS 12+, Apple silicon / Intel" },
  android: { url: "download/1.1.0/IngUn-Compress.apk", size: "35.9 MB", requires: "Android 7+" },
  // From the 1.1.0 build, 2026-12-24. The APK is from release v1.1.0, 2026-12-26, signed with a new key.
  // Images: ICO, TIFF, BMP and GIF are read and written as JPG, PNG or WebP. Animated pictures are left as they are.
  formats: {
    create: [".ingun", "ZIP", "7Z", "TAR", "TAR.GZ", "TAR.XZ", "TAR.ZST"],
    open: ["RAR", "TAR.BZ2", "GZ", "BZ2", "XZ", "ZST"],
    images: ["JPG", "PNG", "WEBP", "GIF", "BMP", "TIFF", "ICO"]
  }
};
