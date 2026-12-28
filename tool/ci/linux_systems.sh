#!/bin/bash
# Runs linux_smoke.sh on many systems, a few at a time. Fails if any fails.
set -uo pipefail
cd "$(dirname "$0")/../.."
D='export DEBIAN_FRONTEND=noninteractive; apt-get update -q && apt-get install -yq'
R=IngUn-Compress-$(uname -m).rpm
[ "$(uname -m)" = x86_64 ] && DEB=amd64 || DEB=arm64
# Name | image | what to install. Without it, the AppImage runs on its own libraries.
LIST="
ubuntu-22 | ubuntu:22.04 | $D /dist/IngUn-Compress-$DEB.deb
ubuntu-24 | ubuntu:24.04 | $D /dist/IngUn-Compress-$DEB.deb
ubuntu-new | ubuntu:rolling | $D /dist/IngUn-Compress-$DEB.deb
debian-12 | debian:12 | $D /dist/IngUn-Compress-$DEB.deb
debian-13 | debian:13 | $D /dist/IngUn-Compress-$DEB.deb
fedora | fedora:latest | dnf install -yq /dist/$R
rhel-9 | rockylinux:9 | dnf install -yq /dist/$R
opensuse-leap | opensuse/leap:16.0 | zypper -nq --no-gpg-checks install -y --allow-unsigned-rpm /dist/$R
opensuse-tumbleweed | opensuse/tumbleweed:latest | zypper -nq --no-gpg-checks install -y --allow-unsigned-rpm /dist/$R
ubuntu-24-appimage | ubuntu:24.04 | $D libgtk-3-0t64 libegl1 libgl1 libgles2
ubuntu-18 | ubuntu:18.04 |
rhel-8 | rockylinux:8 |
alpine | alpine:latest |
nixos | nixos/nix:latest |
"
# The package for ARM needs newer systems than these, and Arch and CentOS 7 are
# not on Docker for it. Debian took down the last updates of 11.
# The server of Leap 15.6, which has had its last updates, does not finish for ARM.
[ "$(uname -m)" = x86_64 ] && LIST+="
ubuntu-20 | ubuntu:20.04 | $D /dist/IngUn-Compress-$DEB.deb
debian-11 | debian:11 | sed -i /security/d /etc/apt/sources.list; $D /dist/IngUn-Compress-$DEB.deb
opensuse-leap-15 | opensuse/leap:15.6 | zypper -nq --no-gpg-checks install -y --allow-unsigned-rpm /dist/$R
arch | archlinux:latest | pacman -Syu --noconfirm --needed gtk3 mesa
centos-7 | centos:7 |
" || LIST+="
ubuntu-20 | ubuntu:20.04 |
debian-11 | debian:11 |
"
one() {
  IFS='|' read -r name image setup <<<"$1"
  bash tool/ci/linux_smoke.sh $name $image "$(echo $setup)" > "/tmp/$(echo $name).log" 2>&1 && tail -1 "/tmp/$(echo $name).log" && return
  echo "::group::$name FAILED"; tail -40 "/tmp/$(echo $name).log"; echo '::endgroup::'
  return 1
}
export -f one
grep '|' <<<"$LIST" | xargs -d '\n' -P 4 -I{} bash -c 'one "$1"' _ {}
