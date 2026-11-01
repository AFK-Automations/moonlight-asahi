# Bug A: live NVENC HEVC fails in v4l2request (black screen). Fixed by patch 0006

## Root cause (one sentence)
NVENC pads every CBR picture with trailing_zero_8bits after the slice NAL. FFmpeg's hwaccel copied those zeros into the OUTPUT buffer and the slice size, and the AVD firmware rejects slice data that ends in zero padding.

## How it was found
The PM-planned field-by-field control dump (GST_DEBUG vs av_log) was **not needed and not done**: the cause is in the slice bytes, not in a V4L2 control field.

1. The capture's packets are all exactly 31640 bytes (first one 30264). That means CBR, so padding was likely.
2. NAL scan of tests/private/live2-nvenc-1080.h265 (live capture 2026-11-01, stopped with SIGINT):

   | NAL | type | length | trailing 0x00 bytes |
   |---|---|---|---|
   | VPS / SPS / PPS | 32 / 33 / 34 | 24 / 48 / 8 | 1 (start-code zero of next NAL) |
   | IDR slice #1 | 19 (IDR_N_LP) | 30172 | **302** |
   | IDR slice #2 | 19 | 31548 | **1089** |

3. The GStreamer frame-9 behaviour turned out to be the same bug. In a doubled capture (10 frames) GStreamer decodes 9/10, and a single-frame file gives 0/1, so it always fails on the last picture before end-of-stream, whatever its position.
   h265parse strips trailing zeros when it finds the next start code, but at EOS it keeps them. So the PM assumption ("truncated last packet from killing the client") was **wrong**. The SIGINT capture's last packet is full size and still fails in GStreamer.
4. A synthetic public clip reproduces it: tests/clips/regress/hevc-zeropad.h265 (x265 720p with 500 zero bytes after every VCL NAL). Packaged 0.1.0: 3/60 frames, 16 kernel avd lines. Fixed: 60/60, 0.
   H.264 has the same failure: tests/clips/regress/h264-zeropad.h264, 12/32 with 40 lines before, 32/32 with 0 after.

Fields that differed between the GStreamer and FFmpeg submissions for the NVENC IDR:
- slice data length / `bit_size`: FFmpeg's included the 302-1089 trailing zero bytes; GStreamer's did not (except at EOS).
- Nothing else was identified as different. The controls were not dumped, so this is not a proof that every other field matches.
  The fix alone takes the NVENC capture from 0/10 to 10/10 bit-identical, so no other field is required for this stream.

## Fix
patches/ffmpeg/0006-avcodec-v4l2_request-drop-trailing_zero_8bits-from-s.patch: on the `avd` driver only (same guard style as 0005), trim trailing 0x00 bytes from each slice before submission, in both the HEVC and H.264 hwaccels.
This is safe because a slice NAL always ends with rbsp_stop_one_bit.

## Referee (tests/decode-test.sh --referee), fixed build

| clip | software | GStreamer v4l2sl | ffmpeg v4l2request |
|---|---|---|---|
| live-nvenc-1080.h265 (private) | 10 | FAIL 9/10 avd=2 | **PASS 10/10 avd=0** (bit-identical 10/10) |
| live2-nvenc-1080.h265 (private) | 5 | FAIL 4/5 avd=2 | **PASS 5/5 avd=0** (bit-identical 5/5) |
| hevc-zeropad.h265 | 60 | FAIL 57/60 avd=2 | PASS 60/60 avd=0 |
| h264-zeropad.h264 | 32 | FAIL 31/32 avd=2 | PASS 32/32 avd=0 |

All other clips in tests/clips and tests/clips/regress: PASS (raw output in referee-fixed.txt).

## Live proof (25 s, HEVC 1920x1080 120 fps 40 Mbps, Desktop, fixed libs from the build tree)
first video packet 1306 ms after launch; IDR requests 1; CAPTURE failures 0; send_packet failures 0; kernel avd lines 0;
CPU median 9.0% / max 36.5% of one core (13 samples, 2 s each). Moonlight stats: 119.00 fps network/decode/render, average decoding time 1.49 ms, 0.00% network drops.
Before the fix (10 s run, same settings): 81 IDR requests, 5 CAPTURE failures, 10 kernel avd lines, black screen.
