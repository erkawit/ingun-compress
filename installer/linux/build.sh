#!/bin/bash
# Makes the AppImage, .deb and .rpm in dist/ from the built app. Runs on the
# oldest Ubuntu that Flutter builds on, 20.04 or, for ARM, 22.04: programs run on
# newer systems than the one they were built on, but not on older ones.
set -euo pipefail
cd "$(dirname "$0")/../.."
V=$(sed -n 's/^version: \([0-9.]*\).*/\1/p' pubspec.yaml)
ID=com.ingun.compress
ARCH=$(uname -m)
# The part that opens the AppImage. It needs nothing from the system, and unpacks
# the app to a temporary folder where FUSE is missing.
RUNTIME=https://github.com/VHSgunzo/uruntime/releases/download/v0.5.7/uruntime-appimage-squashfs-lite-$ARCH
case $ARCH in
  x86_64) FLUTTER=x64 DEB=amd64 SUM=160ead2a2f114c8f0a56640e238eb6082f7785cc025696b5f293c1551637ad20 ;;
  aarch64) FLUTTER=arm64 DEB=arm64 SUM=5a5a89cb637797fd08f35a9316ffaf1a03b894fd8d99b4545870a43026b540bd ;;
  *) echo "Flutter has no $ARCH" >&2; exit 1 ;;
esac
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
chmod 755 "$W"
mkdir -p dist

# The files as a system has them, the same in all three packages.
R=$W/root APP=$W/root/usr/lib/ingun-compress
mkdir -p "$APP" "$R/usr/bin"
cp -r "build/linux/$FLUTTER/release/bundle/." "$APP"
ln -s ../lib/ingun-compress/ingun_compress "$R/usr/bin/ingun-compress"
install -Dm644 installer/linux/$ID.desktop "$R/usr/share/applications/$ID.desktop"
install -Dm644 installer/linux/$ID.xml "$R/usr/share/mime/packages/$ID.xml"
install -Dm644 assets/icon.png "$R/usr/share/icons/hicolor/256x256/apps/$ID.png"
install -Dm644 design/logo-mark.png "$R/usr/share/icons/hicolor/512x512/apps/$ID.png"
# The build leaves its own folder in them as a place to look for libraries.
patchelf --set-rpath '$ORIGIN' "$APP"/lib/lib*_plugin.so
chmod -R u=rwX,go=rX "$R"

# Debian, Ubuntu, Mint and others.
LIBC=$(objdump -T "$APP/ingun_compress" "$APP"/lib/*.so | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1 | cut -d_ -f2)
D=$W/deb; cp -a "$R" "$D"; mkdir "$D/DEBIAN"
cat > "$D/DEBIAN/control" <<EOF
Package: ingun-compress
Version: $V
Architecture: $DEB
Maintainer: IngUn <noreply@ingun-compress.vercel.app>
Installed-Size: $(du -sk "$R" | cut -f1)
Depends: libc6 (>= $LIBC), libstdc++6, libgtk-3-0 (>= 3.24), libepoxy0, libegl1, libgl1, libgles2, libfontconfig1, libwayland-client0, libwayland-egl1
Recommends: xdg-utils
Section: utils
Priority: optional
Homepage: https://ingun-compress.vercel.app/
Description: Compress, open and lock files
 Creates and opens archives of all common kinds, makes pictures smaller, and
 locks files so that they are safe to send. Everything happens on the computer.
EOF
dpkg-deb --root-owner-group -Zxz --build "$D" "dist/IngUn-Compress-$DEB.deb"

# Fedora, RHEL, openSUSE and others. rpm finds the needed libraries by itself.
cat > "$W/app.spec" <<EOF
Name: ingun-compress
Version: $V
Release: 1
Summary: Compress, open and lock files
License: Proprietary
URL: https://ingun-compress.vercel.app/
Requires: libEGL.so.1()(64bit) libGL.so.1()(64bit) libGLESv2.so.2()(64bit)
Recommends: xdg-utils
%global __provides_exclude_from ^/usr/lib/ingun-compress/.*$
%global __requires_exclude ^lib(app|flutter_linux_gtk|ingun_core|.*_plugin)\\.so
%global _build_id_links none
%global __os_install_post %{nil}
%global debug_package %{nil}
%description
Creates and opens archives of all common kinds, makes pictures smaller, and
locks files so that they are safe to send. Everything happens on the computer.
%install
cp -a $R/. %{buildroot}
%files
/usr/bin/ingun-compress
/usr/lib/ingun-compress
/usr/share/applications/$ID.desktop
/usr/share/mime/packages/$ID.xml
/usr/share/icons/hicolor/*/apps/$ID.png
EOF
rpmbuild -bb --quiet --define "_topdir $W/rpm" --define '_binary_payload w7.xzdio' "$W/app.spec"
cp "$W"/rpm/RPMS/*/*.rpm "dist/IngUn-Compress-$ARCH.rpm"

# Every other system.
A=$W/appdir; cp -a "$R" "$A"; APP=$A/usr/lib/ingun-compress OWN=$A/usr/lib/ingun-compress/own
install -m755 installer/linux/AppRun "$A/AppRun"
cp installer/linux/$ID.desktop assets/icon.png "$A"
mv "$A/icon.png" "$A/$ID.png"; ln -s $ID.png "$A/.DirIcon"
mkdir -p "$OWN/none" "$OWN/schemas" "$OWN/licenses"
: > "$OWN/none/immodules"
LD=$(readelf -p .interp "$APP/ingun_compress" | grep -o '/lib.*')
install -m755 "$(readlink -f "$LD")" "$APP/ld.so"
LIBS=/lib/$ARCH-linux-gnu
# What reads the pictures of buttons and files. Without a folder in the list,
# they are looked for like other libraries.
PIX=$(pkg-config --variable=gdk_pixbuf_moduledir gdk-pixbuf-2.0)
# The one for PNG is part of the library itself in newer versions.
PIX=$(ls "$PIX"/libpixbufloader-{png,svg}.so 2>/dev/null || true)
"/usr/lib/$ARCH-linux-gnu/gdk-pixbuf-2.0/gdk-pixbuf-query-loaders" $PIX | sed 's|^"/.*/|"|' > "$OWN/loaders"
# All they load, and what the C library looks up names of servers with.
{ ldd "$APP/ingun_compress" "$APP"/lib/*.so $PIX | sed -n 's/.* => \(\/[^ ]*\) .*/\1/p' | grep -v "^$APP/"
  ls $PIX $LIBS/libnss_files.so.2 $LIBS/libnss_dns.so.2 $LIBS/libresolv.so.2; } | sort -u > "$W/libs"
while read -r f; do
  cp -L "$f" "$OWN/"
  P=$(dpkg -S "$f" 2>/dev/null || dpkg -S "$(readlink -f "$f")" 2>/dev/null || dpkg -S "/usr$f")
  P=${P%%:*}; cp -L "/usr/share/doc/$P/copyright" "$OWN/licenses/$P.txt"
done < "$W/libs"
cp /usr/share/glib-2.0/schemas/org.gtk.Settings.*.xml "$OWN/schemas/"
# GTK reads its own pictures only when it knows the types of files.
install -Dm644 /usr/share/mime/mime.cache "$OWN/share/mime/mime.cache"
cc -O2 -shared -fPIC -Wl,-soname,libEGL.so.1 -o "$OWN/libEGL.so.1" installer/linux/no_egl.c
glib-compile-schemas "$OWN/schemas"
curl -sSfL --retry 3 -o "$W/runtime" "$RUNTIME"
echo "$SUM  $W/runtime" | sha256sum -c --quiet
mksquashfs "$A" "$W/image" -root-owned -noappend -quiet -no-progress -comp zstd -Xcompression-level 19
cat "$W/runtime" "$W/image" > "dist/IngUn-Compress-$ARCH.AppImage"
chmod 755 "dist/IngUn-Compress-$ARCH.AppImage"
ls -l dist
