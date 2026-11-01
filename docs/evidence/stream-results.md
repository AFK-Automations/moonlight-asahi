# moonlight-asahi v0.1.0-ubuntu-asahi: live streaming results

Client: MacBook Pro 16" M1 Pro (T6000), Ubuntu Asahi 26.04.1, kernel 7.2.0-1001-asahi-arm, avd 7.2.12, avd-fw c870554, GNOME 50 Wayland, built-in 3456x2234 120 Hz panel.
Host: RTX 4070 SUPER, Apollo 0.4.6 (NVENC), wired LAN, Desktop app. Package: moonlight-asahi 0.1.0 (FFmpeg patches 0001-0007), installed from the .deb.
Each run: 60 s, measured with tools/stream-run.sh. CPU is the moonlight process from /proc, sampled every 2 s (100% = one core of 10). fps and decode time are Moonlight's own exit statistics. Run date 2026-11-01.

| # | Codec | Resolution | fps req | Bitrate | Decoder | First packet | IDR req | CAPTURE fails | Kernel avd | Net drops | fps net / decode / render | Avg decode | CPU median / max |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | HEVC | 1920x1080 | 120 | 40 Mbps | hevc_v4l2request (avd S265) | 1375 ms | 1 | 0 | 0 | 0.00% | 118.55 / 118.55 / 118.53 | 1.51 ms | 9.0% / 36.0% |
| 2 | HEVC | 3456x2234 | 120 | 80 Mbps | hevc_v4l2request (avd S265) | 1312 ms | 1 | 0 | 0 | 0.00% | 114.75 / 114.75 / 114.75 | 4.34 ms | 10.0% / 36.0% |
| 3 | HEVC | 3840x2160 | 60 | 80 Mbps | hevc_v4l2request (avd S265) | 1323 ms | 1 | 0 | 0 | 0.00% | 59.77 / 59.77 / 59.77 | 5.90 ms | 7.0% / 33.0% |
| 4 | HEVC | 3840x2160 | 120 | 80 Mbps | hevc_v4l2request (avd S265) | 1282 ms | 1 | 0 | 0 | 0.00% | 107.20 / 107.20 / 107.20 | 4.76 ms | 10.0% / 34.5% |
| 5 | H.264 | 3456x2234 | 120 | 80 Mbps | h264_v4l2request (avd S264) | 1376 ms | 1 | 0 | 0 | 0.00% | 118.52 / 118.52 / 118.52 | 5.64 ms | 10.0% / 36.0% |
| 6 | H.264 | 3840x2160 | 120 | 80 Mbps | h264_v4l2request (avd S264) | 1335 ms | 2 | 0 | 0 | 0.00% | 118.75 / 118.75 / 118.75 | 6.14 ms | 10.5% / 36.0% |

"First packet" is ms from launching the client to Moonlight's "Received first video packet". IDR requests of 1-2 are the normal start-of-stream requests.
Moonlight.conf md5 was unchanged after every run.

## Reading the numbers
- Every run decoded every frame that arrived, in hardware (decode fps = network fps, 0 CAPTURE failures, 0 kernel avd messages). The client uses about 10% of one core. Software decode of 4K120 would need several cores.
- HEVC at 3456x2234 and 3840x2160 120 fps arrives from the host at 115 and 107 fps, and the host's own processing latency rises (12.8-13.6 ms average vs 3.5 ms at 1080p).
  The client decodes those frames in 4.3-4.8 ms, well under the 8.3 ms frame budget. So the shortfall is on the host (NVENC HEVC at that size and rate), not in this client.
- H.264 holds 118.5-118.75 fps at both 3456x2234 and 4K, at the same CPU.

**Recommendation:** H.264 for 120 fps at native (3456x2234) or 4K resolution. It's the only codec that held ~119 fps there with 0 failures, at the same ~10% CPU.
HEVC is fine (and uses less bandwidth) at 1080p120 and 4K60.

## Before the fixes (same host, 2026-11-01, package with patches 0001-0005)
HEVC: black screen. Every IDR failed: 81 IDR requests, 5 CAPTURE failures and 10 kernel avd lines in a 10 s 1080p120 run.
H.264: Moonlight refused it ("Unable to find working decoder for format: 1").
See bug-A-control-diff.md and bug-B-control-diff.md.

## Not supported
HDR (HEVC Main10): the decoder works, but Moonlight's renderer on this setup has no HDR path ("Unable to find working decoder for format: 200").
AV1: the AVD has no AV1 (format 0x2000 / 0x1000 → software dav1d).
