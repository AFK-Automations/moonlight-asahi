#!/usr/bin/env bash
# Build moonlight-asahi from a clean checkout and produce dist/moonlight-asahi_<ver>_arm64.deb.
#
#   ./build.sh               build everything (upstream sources go to src/, objects to build/)
#   ./build.sh --deps        first install the apt build dependencies (needs sudo)
#
# Upstream sources are fetched at pinned commits; patches come from patches/.
set -euo pipefail

VERSION=0.1.1
FFMPEG_REPO=https://github.com/Kwiboo/FFmpeg
FFMPEG_BRANCH=v4l2-request-n8.1
FFMPEG_COMMIT=b57fbbe50c9b2656fad86a1a7eeabfd2b2a50935
MOONLIGHT_REPO=https://github.com/moonlight-stream/moonlight-qt
MOONLIGHT_TAG=v6.2.0
MOONLIGHT_COMMIT=de2467e433821664cdd2224aad8c89a625be1ad9
PREFIX=/opt/moonlight-asahi

ROOT=$(cd "$(dirname "$0")" && pwd)
SRC=$ROOT/src
BUILD=$ROOT/build
STAGE=$BUILD/ffmpeg-stage          # FFmpeg installed here, used to build Moonlight
PKGROOT=$BUILD/pkgroot             # contents of the .deb
DIST=$ROOT/dist
JOBS=$(nproc)

log() { printf '\n==> %s\n' "$*"; }

[ "$(dpkg --print-architecture)" = arm64 ] || { echo "arm64 only" >&2; exit 1; }

if [ "${1:-}" = --deps ]; then
  log "Installing build dependencies"
  sudo apt-get update
  # shellcheck disable=SC2046
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y $(grep -v '^#' "$ROOT/packaging/build-deps.txt")
fi

mkdir -p "$SRC" "$BUILD" "$DIST"

# --- sources at pinned commits ------------------------------------------------
fetch() { # dir repo ref commit
  local dir=$1 repo=$2 ref=$3 commit=$4
  if [ ! -d "$dir/.git" ]; then
    git clone --branch "$ref" "$repo" "$dir"
  fi
  git -C "$dir" fetch --quiet origin "$ref" || true
  git -C "$dir" -c advice.detachedHead=false checkout --quiet --force "$commit"
}

log "FFmpeg $FFMPEG_BRANCH @ ${FFMPEG_COMMIT:0:7} + patches/ffmpeg"
fetch "$SRC/ffmpeg-kwiboo" "$FFMPEG_REPO" "$FFMPEG_BRANCH" "$FFMPEG_COMMIT"
git -C "$SRC/ffmpeg-kwiboo" -c user.name=build -c user.email=build@localhost \
  am --quiet --committer-date-is-author-date "$ROOT"/patches/ffmpeg/*.patch

log "Moonlight $MOONLIGHT_TAG @ ${MOONLIGHT_COMMIT:0:7}"
fetch "$SRC/moonlight-qt" "$MOONLIGHT_REPO" "$MOONLIGHT_TAG" "$MOONLIGHT_COMMIT"
git -C "$SRC/moonlight-qt" submodule update --init --recursive --quiet
if compgen -G "$ROOT/patches/moonlight/*.patch" >/dev/null; then
  git -C "$SRC/moonlight-qt" apply "$ROOT"/patches/moonlight/*.patch
fi

# --- FFmpeg -------------------------------------------------------------------
log "Building FFmpeg"
cd "$SRC/ffmpeg-kwiboo"
ARGS=$(tr '\n' ' ' < "$ROOT/packaging/ffmpeg-configure.args")
if [ ! -f "$BUILD/ffmpeg.configured" ] || [ "$(cat "$BUILD/ffmpeg.configured")" != "$ARGS" ] || [ ! -f ffbuild/config.mak ]; then
  # shellcheck disable=SC2086
  ./configure $ARGS > "$BUILD/ffmpeg-configure.log"
  echo "$ARGS" > "$BUILD/ffmpeg.configured"
fi
make -j"$JOBS" > "$BUILD/ffmpeg-make.log"
rm -rf "$STAGE"
make install DESTDIR="$STAGE" > /dev/null

# pkg-config files that point at the staged copy, for building Moonlight
PC=$BUILD/ffmpeg-pc
rm -rf "$PC"; mkdir -p "$PC"
for f in "$STAGE$PREFIX"/lib/pkgconfig/*.pc; do
  sed -e "s|^prefix=.*|prefix=$STAGE$PREFIX|" -e "s|^libdir=.*|libdir=$STAGE$PREFIX/lib|" \
      -e "s|^includedir=.*|includedir=$STAGE$PREFIX/include|" "$f" > "$PC/$(basename "$f")"
done

# --- Moonlight ----------------------------------------------------------------
log "Building Moonlight"
rm -rf "$BUILD/moonlight"; mkdir -p "$BUILD/moonlight"
cd "$BUILD/moonlight"
PKG_CONFIG_PATH=$PC qmake6 "$SRC/moonlight-qt/moonlight-qt.pro" \
  "QMAKE_LFLAGS+=-Wl,-rpath,$PREFIX/lib -Wl,-rpath-link,$STAGE$PREFIX/lib" > "$BUILD/moonlight-qmake.log"
PKG_CONFIG_PATH=$PC make release -j"$JOBS" > "$BUILD/moonlight-make.log"
BIN=$BUILD/moonlight/app/moonlight
readelf -d "$BIN" | grep -q "RUNPATH.*\[$PREFIX/lib\]" || { echo "moonlight is missing RUNPATH $PREFIX/lib" >&2; exit 1; }

# --- package ------------------------------------------------------------------
log "Packaging"
rm -rf "$PKGROOT"
mkdir -p "$PKGROOT$PREFIX/bin" "$PKGROOT$PREFIX/lib"
cp -a "$STAGE$PREFIX"/lib/*.so* "$PKGROOT$PREFIX/lib/"
install -m755 "$STAGE$PREFIX/bin/ffmpeg" "$STAGE$PREFIX/bin/ffprobe" "$PKGROOT$PREFIX/bin/"
install -m755 "$BIN" "$PKGROOT$PREFIX/bin/moonlight"
install -Dm755 "$ROOT/packaging/moonlight-asahi.sh" "$PKGROOT/usr/bin/moonlight-asahi"
install -Dm644 "$ROOT/packaging/moonlight-asahi.desktop" "$PKGROOT/usr/share/applications/moonlight-asahi.desktop"
install -Dm644 "$SRC/moonlight-qt/app/res/moonlight.svg" "$PKGROOT/usr/share/icons/hicolor/scalable/apps/moonlight-asahi.svg"
install -Dm644 "$ROOT/LICENSE" "$PKGROOT/usr/share/doc/moonlight-asahi/copyright"
strip --strip-unneeded "$PKGROOT$PREFIX"/bin/* "$PKGROOT$PREFIX"/lib/*.so.*.* 2>/dev/null || true

# Runtime library dependencies from the ELF files (our own libs are in the package)
SHL=$BUILD/shlibdeps
rm -rf "$SHL"; mkdir -p "$SHL/debian"
printf 'Source: moonlight-asahi\n\nPackage: moonlight-asahi\nArchitecture: arm64\n' > "$SHL/debian/control"
SHLIBS=$(cd "$SHL" && dpkg-shlibdeps -O --ignore-missing-info -l"$PKGROOT$PREFIX/lib" \
  "$PKGROOT$PREFIX"/bin/* "$PKGROOT$PREFIX"/lib/*.so.*.* 2>/dev/null | sed -n 's/^shlibs:Depends=//p' |
  tr ',' '\n' | sed 's/^ *//' | grep -vE '^lib(avcodec|avdevice|avfilter|avformat|avutil|swresample|swscale|postproc)[0-9]' |
  paste -sd, | sed 's/,/, /g')  # FFmpeg libs are bundled in /opt, not the distro packages
# QML modules and the Wayland platform plugin are loaded at runtime, so shlibdeps can't see them
EXTRA=$(grep -v '^#' "$ROOT/packaging/runtime-deps.txt" | paste -sd, | sed 's/,/, /g')

mkdir -p "$PKGROOT/DEBIAN"
sed -e "s|@VERSION@|$VERSION|" -e "s|@DEPENDS@|$SHLIBS, $EXTRA|" \
    -e "s|@SIZE@|$(du -sk "$PKGROOT" | cut -f1)|" \
    "$ROOT/packaging/debian/control.in" > "$PKGROOT/DEBIAN/control"
install -m755 "$ROOT/packaging/debian/postinst" "$PKGROOT/DEBIAN/postinst"

DEB=$DIST/moonlight-asahi_${VERSION}_arm64.deb
dpkg-deb --root-owner-group --build "$PKGROOT" "$DEB" >/dev/null
log "Built $DEB"
dpkg-deb --field "$DEB" Package Version Depends
