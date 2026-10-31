#!/usr/bin/env bash
# Install moonlight-asahi on Ubuntu Asahi (arm64).
#
#   curl -fsSL https://raw.githubusercontent.com/AFK-Automations/moonlight-asahi/main/install.sh | bash
#   ./install.sh                  # from a clone: uses dist/*.deb if present, otherwise the latest release
#   ./install.sh path/to/x.deb    # install a specific .deb
set -euo pipefail

REPO=AFK-Automations/moonlight-asahi

die() { echo "error: $*" >&2; exit 1; }

[ "$(uname -m)" = aarch64 ] || die "this package is for arm64 (Apple Silicon) only"
command -v apt-get >/dev/null || die "apt not found; v1 supports Ubuntu Asahi only"
case "$(uname -r)" in *asahi*) ;; *) echo "warning: kernel $(uname -r) is not an Asahi kernel; hardware decode needs the apple-avd driver" >&2 ;; esac

grep -qsx avd /sys/class/video4linux/video*/name || echo "warning: no Apple AVD decoder (/dev/videoN 'avd') found; Moonlight will fall back to software decode" >&2

DEB=${1:-}
TMP=
if [ -z "$DEB" ]; then
  HERE=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo .)
  DEB=$(ls -t "$HERE"/dist/moonlight-asahi_*_arm64.deb 2>/dev/null | head -1 || true)
fi
if [ -z "$DEB" ]; then
  command -v curl >/dev/null || die "curl is needed to download the release"
  echo "Downloading the latest release from github.com/$REPO ..."
  URL=$(curl -fsSL "https://api.github.com/repos/$REPO/releases?per_page=1" |
        grep -oE '"browser_download_url": *"[^"]+_arm64\.deb"' | head -1 | cut -d'"' -f4)
  [ -n "$URL" ] || die "no .deb found in the latest release of $REPO"
  TMP=$(mktemp -d)
  DEB=$TMP/$(basename "$URL")
  curl -fL --progress-bar -o "$DEB" "$URL"
fi

echo "Installing $DEB"
# apt needs a path with a slash to treat the argument as a file
case "$DEB" in /*|./*) ;; *) DEB=./$DEB ;; esac
# _apt can't read files in private dirs; copy to a readable location
STAGE=$(mktemp -d /tmp/moonlight-asahi.XXXXXX); chmod 755 "$STAGE"
cp "$DEB" "$STAGE/"; chmod 644 "$STAGE"/*.deb
sudo apt-get install -y "$STAGE/$(basename "$DEB")"
rm -rf "$STAGE" ${TMP:+"$TMP"}

cat <<'EOF'

Installed. Launch it from the app grid as "Moonlight (Asahi HW decode)", or run:

    moonlight-asahi

It shares settings and pairing with stock Moonlight. Your stock moonlight-qt is untouched.
Check that hardware decode is used: run moonlight-asahi from a terminal and look for
"Using V4L2 media driver avd" in the output when a stream starts.
EOF
