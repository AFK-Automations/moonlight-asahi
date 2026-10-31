# Candidate A: FFmpeg 8.1 (Kwiboo v4l2-request) + AVD patches

- Source: https://github.com/Kwiboo/FFmpeg branch `v4l2-request-n8.1`, commit `b57fbbe50c9b2656fad86a1a7eeabfd2b2a50935`.
  (Branches seen with `git ls-remote`: v4l2-request-n6.0.1, n6.1, n6.1.1, n7.0, n7.1.3, n8.0.1, n8.1 and older hwaccel-* branches.)
- Patches (patches/ffmpeg/), all applied cleanly with `git am`:
  - 0001, 0002 (aquarat/apple-avd-driver `2d05f4f`, notes/patches/ffmpeg): cacheable CAPTURE buffers + skip cache clean at QBUF. Target is the same Kwiboo commit.
  - 0003, 0004 (aquarat): Vulkan import of multi-plane DRM frames + Honeykrisp plane-offset workaround (Moonlight's libplacebo/Vulkan renderer path).
  - **0005 (new, this repo): HEVC slice-relative offsets on avd.** This is the fix that makes HEVC work.
- Configure args: packaging/ffmpeg-configure.args. Installed to /opt/moonlight-asahi (RPATH /opt/moonlight-asahi/lib).
  `--enable-libshaderc` was dropped: with `--disable-everything` it links `vulkan_shaderc.o` into libavfilter without `vulkan.o` → undefined `ff_vk_shader_print`.

## Results

### Before 0005 (patches 0001-0004 only)

| Clip | Result | Frames | Kernel avd lines |
|---|---|---|---|
| test720.mp4 (H.264 720p30) | PASS | 90/90, 666 fps | 0 |
| test1080hevc.mp4 (HEVC 1080p60) | FAIL | 11/180, 15 decode errors | 32 (`H0 error`, `Frame processing timed out!`) |
| test720.h265 (HEVC Annex-B 720p, x265) | FAIL | 3/60 | 16 |

Variants to narrow it down (all x265 Annex-B 720p, 30 frames): intra-only (keyint=1), P-only ref=1, P-only without TMVP, P-only without SAO/TMVP, WPP on and WPP off. **All failed on the first picture.** So it was not reference handling, WPP or TMVP. It was the basic slice submission.

Root cause: the avd driver (`avd-hevc.c`, read from aquarat's copy of the driver source) walks the OUTPUT buffer slice by slice.
It adds `bit_size/8` to a running offset after each slice and reads slice data at `offset + data_byte_offset` with size `bit_size/8 - data_byte_offset`.
So it expects `bit_size` = the whole slice NAL and `data_byte_offset` relative to the slice (the same layout the VA-API shim sends).
Kwiboo sends `bit_size` = slice data only and `data_byte_offset` relative to the start of the OUTPUT buffer (bytesused + header).
The driver therefore sent the firmware a slice that was short by the header length. GStreamer v4l2codecs and the libva shim both use the slice-relative layout, which is why they worked.
Decode mode and start code were identical in all three (avd only offers HEVC Frame-Based / No Start Code).

### After 0005 (final)

Raw output: candidate-A-decode-test.txt.

| Clip | Result | Frames | fps (wall, incl. startup) | Kernel avd lines | Bit-identical to SW decode |
|---|---|---|---|---|---|
| test720.mp4 (H.264 720p30) | PASS | 90/90 | 657 | 0 | 90/90 |
| test1080hevc.mp4 (HEVC 1080p60) | PASS | 180/180 | 740 | 0 | 180/180 |
| test720.h265 (HEVC Annex-B 720p) | PASS | 60/60 | 963 | 0 | 60/60 |
| intra / P-ref1 / P-noTMVP / P-noSAO variants | — | 30/30 each | — | 0 | 30/30 each |

Bit-identical check: `ffmpeg -hwaccel v4l2request -hwaccel_output_format drm_prime -i clip -vf hwdownload,format=nv12 -f framemd5` vs system ffmpeg software decode `-pix_fmt nv12 -f framemd5`.
