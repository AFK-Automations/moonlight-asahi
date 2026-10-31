# Candidate B: libva-v4l2_request (Connorbelez fork) + system FFmpeg

- Source: https://github.com/Connorbelez/libva-v4l2_request commit `b775d9b2d657f04daba3e3bd19dd570130dc7e7d` (reports itself as `omarchy-m1-video 1.3.r11`).
- Kernel patches required? README: tested "with the kernel patches from omarchy-m1-video"; it does not say they are required for H.264/HEVC 8-bit. On the stock Ubuntu Asahi 7.2.0-1001 kernel (avd 7.2.12) no kernel patch was needed for these clips. Kernel patches: **not applied** (would be PROPOSED only).
- Build: `meson setup build --prefix=/opt/moonlight-asahi -Ddriverdir=/opt/moonlight-asahi/lib/dri` (the option is `driverdir`, not `with_drivers_path`); `ninja`; `meson install`.
- System FFmpeg: 8.0.1-3ubuntu2.

## vainfo

`LIBVA_DRIVERS_PATH=/opt/moonlight-asahi/lib/dri LIBVA_DRIVER_NAME=v4l2_request vainfo --display drm --device /dev/dri/renderD128` → candidate-B-vainfo.txt:
H264 ConstrainedBaseline/Main/High, HEVC Main/Main10, VP9 Profile0/Profile2, all VLD.

## Results

Raw output: candidate-B-decode-test.txt.

| Clip | Result | Frames | fps (wall, incl. startup) | Kernel avd lines | Bit-identical to SW decode |
|---|---|---|---|---|---|
| test720.mp4 (H.264 720p30) | PASS | 90/90 | 587 | 0 | 90/90 |
| test1080hevc.mp4 (HEVC 1080p60) | PASS | 180/180 | 699 | 0 | 180/180 |
| test720.h265 (HEVC Annex-B 720p) | PASS | 60/60 | 755 | 0 | 60/60 |
