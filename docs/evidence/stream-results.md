# moonlight-asahi v0.1.0-ubuntu-asahi — evidence summary

Machine: MacBook Pro 16" M1 Pro (apple,j316s / T6000), Ubuntu Asahi 26.04.1 LTS, kernel 7.2.0-1001-asahi-arm, avd driver 7.2.12, avd-fw built from AsahiLinux/avd-fw c870554.

## Live stream test: NOT RUN

This machine isn't paired with any host (`moonlight-asahi list <redacted-ip>` → "Computer 4070Super has not been paired"; the 3080TI-WIN11 and Tablet hosts aren't paired either).
Pairing needs a PIN typed on the host, so the stream numbers (CPU, drops, 1080p120 / 2160p60) are still to come. No claim is made about live-stream performance yet.

## What is measured

Clip decode through the packaged FFmpeg (`tests/decode-test.sh /opt/moonlight-asahi/bin/ffmpeg v4l2request`, installed from the .deb):

| Clip | Frames | fps | Kernel avd errors | Bit-identical to software decode |
|---|---|---|---|---|
| H.264 1280x720 30 fps (mp4) | 90/90 | 677 | 0 | 90/90 |
| HEVC 1920x1080 60 fps (mp4) | 180/180 | 731 | 0 | 180/180 |
| HEVC 1280x720 Annex-B (x265, Moonlight-style elementary stream) | 60/60 | 954 | 0 | 60/60 |

Moonlight self-test (no stream, `docs/evidence/moonlight-asahi-deb-probe.log`): Moonlight's startup test decode selects `hevc_v4l2request` on `avd (7.2.12)` with NV12 output and logs "FFmpeg-based video decoder chosen". 0 kernel avd lines.
HEVC Main10/HDR (format 0x200) and AV1 Main10 (0x2000) report "Unable to find working decoder". The renderer on this machine has no HDR support, and AVD has no AV1. 8-bit AV1 falls back to dav1d (software).
