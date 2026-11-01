# Bug B: H.264 multi-slice fails in v4l2request. Fixed by patch 0007

## Root cause (one sentence)
FFmpeg read the OUTPUT queue's buffer capabilities before setting the H264_SLICE format. Apple AVD only advertises `V4L2_BUF_CAP_SUPPORTS_M2M_HOLD_CAPTURE_BUF` once that format is set, so FFmpeg took its "no hold support" fallback and queued each slice of a 4-slice picture as a complete frame, which the firmware rejects.

## Evidence
- avd driver (avd-h264.c) expects one OUTPUT buffer per slice. Every slice but the last carries `V4L2_BUF_FLAG_M2M_HOLD_CAPTURE_BUF`, and only the last one ends the hardware run (`AVD_OP_EXEC_FLAG_END(!HOLD)`).
- Kwiboo `ff_v4l2_request_decode_slice()` falls back to `queue_decode(first_slice=true, last_slice=true)` for every slice when `output.capabilities` lacks HOLD_CAPTURE_BUF.
- OUTPUT capabilities on /dev/video0 (avd), via VIDIOC_REQBUFS count=0: **0x1d before S_FMT, 0x3d after S_FMT(H264_SLICE)**. Bit 0x20 is SUPPORTS_M2M_HOLD_CAPTURE_BUF.
  hwcontext_v4l2request.c queried them with VIDIOC_CREATE_BUFS before calling v4l2request_set_format().
- Kernel signature: "H4 error" + "Frame processing timed out!" on every multi-slice picture.
- The PM-planned GStreamer/FFmpeg control dump was not needed: the per-slice controls were not the problem, the buffer flags were.

## Fix
patches/ffmpeg/0007-avutil-hwcontext_v4l2request-re-query-OUTPUT-buffer-.patch: query the OUTPUT capabilities again after S_FMT.
This is driver-agnostic, not avd-guarded: re-reading the capabilities for the format actually in use is correct for every driver and changes nothing for drivers whose capabilities don't depend on format.

## Referee, fixed build
| clip | software | GStreamer | ffmpeg v4l2request |
|---|---|---|---|
| h264s4.mp4 (x264 720p slices=4) | 30 | PASS 30/30 avd=0 | **PASS 30/30 avd=0** (before: 30 frames, 60 kernel avd lines) |
| test720.mp4 (single slice) | 90 | PASS 90/90 | PASS 90/90 avd=0 |

## Moonlight accepts H.264
Before (PM log st-h264-full.log): "Unable to find working decoder for format: 1".
After: the H.264 stream run (Moonlight test-decodes its built-in 4-slice H.264 clip first) logs `Using V4L2 media driver avd (7.2.12) for S264` and "FFmpeg-based video decoder chosen", with 0 "Unable to find working decoder for format: 1" lines.

## Live proof (25 s, H.264 1920x1080 120 fps 40 Mbps, fixed libs from the build tree)
first video packet 1332 ms after launch; IDR requests 2; CAPTURE failures 0; send_packet failures 0; kernel avd lines 0;
CPU median 10.0% / max 34.0% of one core. Moonlight stats: 118.65 fps network/decode/render, average decoding time 2.40 ms, 0.00% network drops.
