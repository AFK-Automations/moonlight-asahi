#!/usr/bin/env bash
# Decode every clip in tests/clips with a given ffmpeg + hwaccel and check that
# the Apple AVD hardware path was used with no kernel avd errors.
#
# Usage: tests/decode-test.sh <ffmpeg-binary> <v4l2request|vaapi> [VAR=value ...]
# PASS per clip = all frames decoded + hardware-path log line + 0 new kernel avd lines.
#
# Referee mode: tests/decode-test.sh --referee <clip>...
#   Decodes each clip three ways and prints one row per clip:
#   software (system ffmpeg) | GStreamer v4l2sl*dec on AVD | our ffmpeg -hwaccel v4l2request
#   A hardware column PASSes when it decodes as many frames as software with 0 kernel avd lines.
#   FFMPEG_HW selects the ffmpeg under test (default /opt/moonlight-asahi/bin/ffmpeg);
#   FFMPEG_HW_LD is used as its LD_LIBRARY_PATH (e.g. an uninstalled build tree).
#   The software and GStreamer columns always run without LD_LIBRARY_PATH.
#   Exit code: 0 only if the v4l2request column passes for every clip.
set -u

kernel_avd_since() { # "YYYY-mm-dd HH:MM:SS" -> count of kernel avd lines since then
  journalctl -b -k --since "$1" --no-pager -q 2>/dev/null | grep -ci 'avd' || true
}

referee() {
  local ld=${FFMPEG_HW_LD:-${LD_LIBRARY_PATH:-}}
  unset LD_LIBRARY_PATH
  local FF_HW=${FFMPEG_HW:-/opt/moonlight-asahi/bin/ffmpeg} rc=0
  printf '%-34s | %-9s | %-26s | %-26s\n' clip software "gstreamer v4l2sl" "ffmpeg v4l2request"
  for clip in "$@"; do
    local name codec sw since gst gk ff fk gcol fcol demux parse dec
    name=$(basename "$clip")
    codec=$(/usr/bin/ffprobe -v error -select_streams v:0 -show_entries stream=codec_name -of csv=p=0 "$clip")
    sw=$(/usr/bin/ffmpeg -nostdin -v error -i "$clip" -an -f framemd5 - 2>/dev/null | grep -vc '^#')
    case "$codec" in
      h264) parse=h264parse; dec=v4l2slh264dec ;;
      hevc) parse=h265parse; dec=v4l2slh265dec ;;
      *) echo "$name: unsupported codec $codec"; rc=1; continue ;;
    esac
    case "$clip" in *.mp4|*.mov) demux="qtdemux !" ;; *.mkv) demux="matroskademux !" ;; *) demux="" ;; esac

    sleep 1; since=$(date '+%Y-%m-%d %H:%M:%S')
    # shellcheck disable=SC2086
    gst=$(timeout 60 gst-launch-1.0 -v filesrc location="$clip" ! $demux $parse ! $dec ! \
          fakesink silent=false sync=false 2>&1 | grep -c 'fakesink0: last-message = chain')
    sleep 1; gk=$(kernel_avd_since "$since")

    since=$(date '+%Y-%m-%d %H:%M:%S')
    ff=$(LD_LIBRARY_PATH=$ld timeout 120 "$FF_HW" -nostdin -v error -hwaccel v4l2request -hwaccel_output_format drm_prime \
         -i "$clip" -an -vf hwdownload,format=nv12 -f framemd5 - 2>/dev/null | grep -vc '^#')
    sleep 1; fk=$(kernel_avd_since "$since")

    verdict() { [ "$1" -eq "$sw" ] && [ "$2" -eq 0 ] && echo PASS || echo FAIL; }
    gcol="$(verdict "$gst" "$gk") $gst/$sw avd=$gk"
    fcol="$(verdict "$ff" "$fk") $ff/$sw avd=$fk"
    [ "$(verdict "$ff" "$fk")" = PASS ] || rc=1
    printf '%-34s | %-9s | %-26s | %-26s\n' "$name" "$sw" "$gcol" "$fcol"
  done
  return $rc
}

if [ "${1:-}" = --referee ]; then
  shift
  referee "$@"
  exit $?
fi

FFMPEG=${1:?usage: $0 <ffmpeg-binary> <v4l2request|vaapi> [VAR=value ...]}
HWACCEL=${2:?usage: $0 <ffmpeg-binary> <v4l2request|vaapi> [VAR=value ...]}
shift 2
for kv in "$@"; do export "$kv"; done

HERE=$(cd "$(dirname "$0")" && pwd)
CLIPS=${CLIPS_DIR:-$HERE/clips}
LOGDIR=${LOGDIR:-$(mktemp -d)}
mkdir -p "$LOGDIR"
FFPROBE=${FFPROBE:-/usr/bin/ffprobe}

case "$HWACCEL" in
  v4l2request)
    HWARGS=(-hwaccel v4l2request -hwaccel_output_format drm_prime)
    HWLINE='Using V4L2 media driver' ;;
  vaapi)
    HWARGS=(-hwaccel vaapi -vaapi_device /dev/dri/renderD128 -hwaccel_output_format vaapi)
    HWLINE='VAAPI driver' ;;
  *) echo "unknown hwaccel: $HWACCEL" >&2; exit 2 ;;
esac

overall=0
shopt -s nullglob
for clip in "$CLIPS"/*.mp4 "$CLIPS"/*.h264 "$CLIPS"/*.h265 "$CLIPS"/*.hevc; do
  name=$(basename "$clip")
  log="$LOGDIR/$name.log"
  expected=$("$FFPROBE" -v error -select_streams v:0 -count_packets \
             -show_entries stream=nb_read_packets -of csv=p=0 "$clip" 2>/dev/null | tr -d ' ,')

  sleep 1
  since=$(date '+%Y-%m-%d %H:%M:%S')
  start=$(date +%s.%N)
  timeout 120 "$FFMPEG" -hide_banner -nostdin -loglevel verbose -benchmark \
    "${HWARGS[@]}" -i "$clip" -an -f null - >"$log" 2>&1
  rc=$?
  end=$(date +%s.%N)
  sleep 1
  klines=$(journalctl -b -k --since "$since" --no-pager -q 2>/dev/null | grep -i 'avd' || true)
  kcount=$( [ -n "$klines" ] && printf '%s\n' "$klines" | wc -l || echo 0)

  frames=$(tr '\r' '\n' <"$log" | grep -oE 'frame= *[0-9]+' | tail -1 | grep -oE '[0-9]+')
  frames=${frames:-0}
  wall=$(echo "$end - $start" | bc -l)
  fps=$(echo "scale=1; $frames / $wall" | bc -l)
  hwfound=$(grep -m1 -E "$HWLINE" "$log" || true)
  fallback=$(grep -m1 -E 'Failed setup for format|hwaccel initialisation returned error|Test decode failed' "$log" || true)

  status=PASS
  why=()
  [ "$rc" -ne 0 ] && { status=FAIL; why+=("ffmpeg rc=$rc"); }
  [ -n "$expected" ] && [ "$frames" -ne "$expected" ] && { status=FAIL; why+=("frames $frames/$expected"); }
  [ -z "$hwfound" ] && { status=FAIL; why+=("no hw-path line"); }
  [ -n "$fallback" ] && { status=FAIL; why+=("hwaccel fallback"); }
  [ "$kcount" -ne 0 ] && { status=FAIL; why+=("kernel avd lines=$kcount"); }

  printf '%s %-22s frames=%s/%s wall=%.2fs fps=%s kernel_avd=%s hw="%s"%s\n' \
    "$status" "$name" "$frames" "${expected:-?}" "$wall" "$fps" "$kcount" \
    "$(echo "$hwfound" | sed 's/^\[[^]]*\] *//' | cut -c1-70)" \
    "$( [ ${#why[@]} -gt 0 ] && echo " reason: ${why[*]}")"
  if [ "$status" = FAIL ]; then
    overall=1
    echo "  --- last 15 ffmpeg lines ($log)"
    tr '\r' '\n' <"$log" | grep -v '^$' | tail -15 | sed 's/^/  | /'
    if [ "$kcount" -ne 0 ]; then
      echo "  --- kernel avd lines"
      printf '%s\n' "$klines" | head -30 | sed 's/^/  | /'
    fi
  fi
done
echo "logs: $LOGDIR"
exit $overall
