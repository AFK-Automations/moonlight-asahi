# GStreamer v4l2codecs baseline (Apple AVD)

Machine: MacBook Pro 16" M1 Pro (apple,j316s / t6000), Ubuntu 26.04.1, kernel 7.2.0-1001-asahi-arm, avd-fw c870554.

Command: `gst-launch-1.0 -v filesrc location=<clip> ! qtdemux ! h264parse ! v4l2slh264dec ! fpsdisplaysink fps-update-interval=100 video-sink=fakesink text-overlay=false sync=false` (h265parse ! v4l2slh265dec for HEVC).

| Clip | PM run (2026-10-30) | Coder re-run (2026-10-30) | Kernel avd lines (re-run) |
|---|---|---|---|
| test720.mp4 (H.264 720p30, 90 frames) | 816 fps | 807 fps avg, 81 rendered at last update, 0 dropped | 0 |
| test1080hevc.mp4 (HEVC 1080p60, 180 frames) | 57 fps avg, 0 dropped | 60.06 fps avg, 177 rendered at last update, 0 dropped | 0 |

Note: fpsdisplaysink reports its last 100 ms update, so "rendered" is slightly below the clip frame count.
HEVC 1080p runs with sync=false, so ~60 fps is GStreamer's sequential (one frame in flight) decode rate, not clock pacing.
