#!/bin/bash
# linux_smoke.sh NAME IMAGE [SETUP]: opens a file with the app in a container of
# another Linux, and pictures the window. SETUP prepares it, as by
# installing a package; without it, the AppImage has to bring everything.
# Needs docker, Xvfb, xdotool and ImageMagick.
set -euo pipefail
cd "$(dirname "$0")/../.."
NAME=$1 IMAGE=$2 SETUP=${3:-} PORT=$((100 + $$ % 30000)) BOX=ingun-$1-$$
mkdir -p shots
T=$(mktemp -d); cp test/data/locked.ingun "$T/ล็อก ไว้.ingun"; chmod -R a+rwX "$T"
Xvfb :$PORT -screen 0 1280x800x24 -ac >/dev/null 2>&1 & X=$!
trap 'docker rm -f "$BOX" >/dev/null 2>&1 || true; kill $X; rm -rf "$T"' EXIT
export DISPLAY=:$PORT
# The package where SETUP installs one, otherwise the AppImage.
[[ "$SETUP" == *IngUn-Compress* ]] && RUN=ingun-compress || RUN="/dist/IngUn-Compress-$(uname -m).AppImage"
# As the account that runs this, without FUSE, as many systems are.
docker run -d --name "$BOX" --network host --ipc host -e DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix \
  -v "$PWD/dist:/dist:ro" -v "$T:/t" ${SMOKE_ARGS:-} --entrypoint sh "$IMAGE" -c "{ ${SETUP:-:}
  } && touch /tmp/ready; sleep 900" >/dev/null
# Some servers of packages are slow.
for _ in $(seq 900); do docker exec "$BOX" test -e /tmp/ready 2>/dev/null && break; sleep 1; done
docker exec "$BOX" test -e /tmp/ready || { docker logs "$BOX" | tail -20; exit 1; }
docker exec -d -u "$(id -u)" -e HOME=/t -e DISPLAY "$BOX" sh -c "$RUN '/t/ล็อก ไว้.ingun' > /t/log 2>&1"
# xdotool ends when a window closes while it looks, as GTK's helpers do at the start.
for _ in $(seq 60); do W=$(xdotool search --onlyvisible --name '^IngUn Compress$' 2>/dev/null) && break; sleep 1; done
[ -n "$W" ] || { echo "$NAME: no window"; tail -5 "$T/log"; exit 1; }
sleep 4
import -window root "shots/$NAME.png"
# An empty window has a few colors at most.
COLORS=$(identify -format %k "shots/$NAME.png")
# Which libraries it runs on.
docker exec -u "$(id -u)" "$BOX" sh -c 'cat /proc/[0-9]*/maps 2>/dev/null; true' | grep '/own/libgtk-3' >/dev/null && OWN='its own' || OWN="the system's"
[ "$COLORS" -gt 200 ] || { echo "$NAME: the window is empty"; tail -5 "$T/log"; exit 1; }
echo "$NAME: works, on $OWN GTK"
