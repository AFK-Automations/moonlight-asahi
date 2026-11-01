#!/usr/bin/env bash
# Run one measured Moonlight stream to the paired host and summarise it.
# Usage: tools/stream-run.sh <seconds> <outdir> <moonlight-binary> <stream args...>
# Env: PKTDUMP=1 to capture packets to <outdir>/packets.bin; LD_LIBRARY_PATH passes through.
# Stops the client with SIGINT. Backs up Moonlight.conf first and checks its md5 afterwards.
set -u
SECS=$1 OUT=$2 BIN=$3; shift 3
mkdir -p "$OUT"
CONF="$HOME/.config/Moonlight Game Streaming Project/Moonlight.conf"
cp "$CONF" "$HOME/claude-work/Moonlight.conf.bak.$(date +%s)"
md5_before=$(md5sum < "$CONF")
pkill -x moonlight; sleep 1
HERE=$(cd "$(dirname "$0")" && pwd)
PRE=
[ "${PKTDUMP:-0}" = 1 ] && PRE="$HERE/pktdump/dump.so"
since=$(date '+%Y-%m-%d %H:%M:%S')
start_ms=$(date +%s%3N)
env XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-0 QT_QPA_PLATFORM=wayland \
    PKTDUMP_FILE="$OUT/packets.bin" ${PRE:+LD_PRELOAD=$PRE} \
    "$BIN" stream "$@" > >(python3 -Iu "$HERE/ts-ms.py" "$start_ms" > "$OUT/client.log") 2>&1 &
pid=$!
# CPU% of the client over each 2 s window from /proc (100 = one full core)
HZ=$(getconf CLK_TCK)
ticks() { awk '{print $14+$15}' "/proc/$pid/stat" 2>/dev/null; }
: > "$OUT/cpu.txt"
prev=$(ticks)
for ((t = 0; t < SECS; t += 2)); do
  sleep 2
  kill -0 $pid 2>/dev/null || break
  cur=$(ticks); [ -n "$cur" ] || break
  echo "scale=1; ($cur - $prev) * 100 / $HZ / 2" | bc >> "$OUT/cpu.txt"
  prev=$cur
done
kill -INT $pid 2>/dev/null
for _ in $(seq 20); do kill -0 $pid 2>/dev/null || break; sleep 0.5; done
kill -0 $pid 2>/dev/null && { kill -TERM $pid; sleep 2; }
sleep 1
journalctl -b -k --since "$since" --no-pager -q | grep -i avd > "$OUT/kernel-avd.txt"
md5_after=$(md5sum < "$CONF")
{
  echo "args: $*"
  echo "decoder: $(grep -m1 -E 'Using V4L2 media driver|decoder chosen' "$OUT/client.log" | sed 's/^.* - //')"
  fp=$(grep -m1 'Received first video packet' "$OUT/client.log" | grep -oE '^\[ *[0-9]+ ms\]' | grep -oE '[0-9]+')
  echo "first video packet: ${fp:-none} ms after launch"
  echo "idr_requests: $(grep -c "IDR frame request sent" "$OUT/client.log")"
  echo "capture_failures: $(grep -c 'Failed waiting on CAPTURE' "$OUT/client.log")"
  echo "send_packet_failures: $(grep -c 'avcodec_send_packet() failed' "$OUT/client.log")"
  echo "kernel_avd_lines: $(wc -l < "$OUT/kernel-avd.txt")"
  echo "network_drop_lines: $(grep -ciE 'network dropped|unrecoverable frame|frame loss' "$OUT/client.log")"
  sed 's/^\[ *[0-9]* ms\] //' "$OUT/client.log" | sed -n '/^Global video stats/,/^Average rendering time/p'
  sort -n "$OUT/cpu.txt" | awk '{a[NR]=$1} END{if(NR){printf "cpu_samples: %d  median: %s  max: %s\n", NR, a[int((NR+1)/2)], a[NR]} else print "cpu_samples: 0"}'
  echo "moonlight.conf unchanged: $([ "$md5_before" = "$md5_after" ] && echo yes || echo NO)"
} | tee "$OUT/summary.txt"
