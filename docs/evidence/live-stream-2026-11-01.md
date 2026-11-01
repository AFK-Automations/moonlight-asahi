# Live streaming to 4070SUPER (Apollo 0.4.6, NVENC): 2026-11-01 PM findings

Host 4070SUPER at <redacted-ip>, paired 2026-11-01. Client: moonlight-asahi 0.1.0 (Moonlight 6.2.0 + Kwiboo FFmpeg v4l2-request-n8.1 + patches 0001-0005).
Raw logs and captures are in tests/private/ (git-ignored: they contain pictures of the host desktop).

## 1. Live HEVC stream: black screen

Any resolution: every IDR fails. Client log: "Failed waiting on CAPTURE buffer 8", "avcodec_send_packet() failed: Invalid argument", then an "IDR frame request sent" loop (113-154 requests per 25 s).
Kernel: "avd 287080000.avd: H0 error" + "Frame processing timed out!" once per IDR. Zero frames rendered → black screen.
Logs: stream-journal.log (GUI session 3456x2234x120), st-hevc-1080.log, st-hevc-full.log.

## 2. Captured NVENC bitstream

live-nvenc-1080.h265 (315023 bytes, 10 NVENC IDR pictures, 1920x1080, Main, yuvj420p full range, VPS/SPS/PPS before every IDR, single slice per picture). Results on it:

| Decoder | Frames | Kernel avd errors |
|---|---|---|
| system ffmpeg software decode | 10/10 | — |
| GStreamer v4l2slh265dec on AVD | 9 rendered, then "Decoding frame 9 took too long" | 1 |
| packaged /opt/moonlight-asahi/bin/ffmpeg -hwaccel v4l2request | 0 | 10 |

Captured with tools/pktdump (LD_PRELOAD shim on avcodec_send_packet). The first 3 CRA groups in live-hevc-1080.bin are Moonlight's built-in 720p test clip; live-nvenc-1080.h265 is the live part only.

## 3. x265 permutations (tests/clips/regress/hevc-*.mp4)

At 1080p and 3456x2234, ALL decode clean through the packaged ffmpeg (0 avd errors): slices=1/4, height 2234 vs 2240, ctu=32, bframes=0:ref=1:rc-lookahead=0, sao=1, sao=0, amp=0/1, tmvp=0, intra-refresh, aud+repeat-headers, wpp=0, strong-intra-smoothing=0, tskip=1, tu depths 3, deblock=1,1, range=full, high-tier=1, keyint=1, and the full NVENC-like combo.

**Coder note (2026-11-01):** several of these files are byte-identical, so those x265 options never reached the encoder: full1 = noamp = nosao = notmvp = tu, and amp1 = hightier = tskip1. ctu16.mp4 was empty. Only the distinct files were copied into tests/clips/regress/. The sao=0, amp=0, tmvp=0, tskip=1, high-tier and tu-depth cases were therefore NOT actually tested by these clips.

SPS/PPS diff NVENC vs x265: NVENC has num_short_term_ref_pic_sets=1 (RPS in SPS, num_negative_pics=1), cabac_init_present_flag=1, deblocking_filter_control_present_flag=1 (override disabled), entropy_coding_sync=0, max_transform_hierarchy_depth 3/3, sao=1, tskip=1, amp=1, tmvp=0, strong_intra=0, general_tier_flag=1, VUI full range. x265 ultrafast: the opposite of most of those. Slice header NVENC IDR: slice_type 2, slice_sao_luma/chroma 1, slice_qp_delta 19, no entry points.

## 4. H.264 multi-slice

tests/clips/regress/h264s4.mp4 (x264, 1280x720, slices=4) → packaged ffmpeg v4l2request: 30/30 frames with kernel avd errors (30 errors); GStreamer v4l2slh264dec: 0 errors. Single-slice H.264 passes.
Moonlight's built-in H.264 startup test clip has 4 IDR slices per picture, so with this bug Moonlight reports "Unable to find working decoder for format: 1" and refuses H.264 entirely (st-h264-full.log ~lines 93-98).

## 5. Conclusion so far

Both bugs are in the FFmpeg v4l2request layer: GStreamer drives the same driver successfully.
