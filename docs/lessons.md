# Lessons

Read this at the start of every session. Append every gotcha.

- Stock moonlight-qt 6.2.0 bundled FFmpeg v4l2request fails on Asahi avd 7.2.12 with CAPTURE-buffer timeout; GStreamer v4l2codecs decodes fine — hardware is not the problem.
- All Phase 0 apt package names from the PM prompt exist on Ubuntu 26.04.1 as written (checked 2026-10-30).
- Kwiboo FFmpeg v4l2-request HEVC sends bit_size = slice data only and data_byte_offset relative to the OUTPUT buffer. Apple avd wants bit_size = whole slice NAL and data_byte_offset relative to the slice. Mismatch → "H0 error"/"Frame processing timed out!" on every HEVC picture, including intra-only. Fixed by patches/ffmpeg/0005 (avd-only). H.264 was fine without it.
- To narrow a stateless-decoder failure, encode tiny x265 variants (keyint=1, bframes=0:ref=1, tmvp=0, sao=0, wpp=0/1). If even intra fails, look at slice submission (offsets/sizes/start codes), not references.
- FFmpeg configure with --disable-everything --enable-vulkan --enable-libshaderc fails to link (undefined ff_vk_shader_print in libavfilter). Drop libshaderc; decoding doesn't need it.
- libva-v4l2_request meson option for the driver directory is `driverdir`.
- After a failed avd decode the kernel log keeps the H0/timeout lines; check timestamps before blaming a later run.
- moonlight-asahi and stock moonlight-qt read and write the same ~/.config/Moonlight Game Streaming Project/Moonlight.conf. Back it up before test runs. On 2026-10-30 every run left its md5 unchanged.
- dpkg-shlibdeps matches bundled /opt FFmpeg libs to Ubuntu's libavcodec62 etc. (same SONAMEs). build.sh filters libav*/libsw* out of Depends.
- FFmpeg .pc files hard-code absolute libdir/includedir; rewrite prefix, libdir and includedir when pointing pkg-config at a staged install.
- Moonlight's qmake build dir keeps header dependency paths; wipe build/moonlight when the FFmpeg include path changes.
- /sys/class/video4linux/videoN/name is "avd" for the decoder (the ISP webcam is "apple-isp"); the numbering can swap between boots.
- HEVC Main10 test decode works in hardware, but Moonlight's DRM/EGL renderer here can't do HDR, so HDR formats report "Unable to find working decoder". That's expected for SDR use.
- (2026-11-01) Live NVENC streams pad every CBR picture with hundreds of trailing_zero_8bits after the slice NAL. AVD firmware fails slices that end in zeros (HEVC "H0 error", H.264 "H4 error", then "Frame processing timed out!"). Synthetic x265/x264 clips never have this padding, so clip tests pass while live streams show a black screen. Fixed by patches/ffmpeg/0006. Keep tests/clips/regress/*-zeropad.* in the referee.
- (2026-11-01) GStreamer v4l2sl*dec losing exactly the last frame of a capture is the same zero-padding bug: h265parse/h264parse strip trailing zeros only when they see the next start code, so the frame before EOS keeps them. It is not a truncated packet.
- (2026-11-01) FFmpeg read V4L2 OUTPUT buffer capabilities before setting the codec format. avd only advertises SUPPORTS_M2M_HOLD_CAPTURE_BUF (0x20) for H264_SLICE, so multi-slice H.264 was sent one slice per "frame" and failed. Moonlight's H.264 self-test clip is 4 slices/picture, so Moonlight refused H.264. Fixed by patches/ffmpeg/0007. Capabilities can depend on format: query them after S_FMT.
- (2026-11-01) Look at the bytes first: equal-sized packets (CBR) + trailing-zero counts per NAL found bug A faster than control-field dumps would have.
- (2026-11-01) Check that encoder-permutation clips actually differ (md5sum): 7 of the PM's x265 variants were byte-identical, so their x265 params never reached the encoder.
- (2026-11-01) LD_LIBRARY_PATH pointing at an FFmpeg build tree also hijacks /usr/bin/ffmpeg and gst (same SONAMEs). Scope it to the binary under test (FFMPEG_HW_LD in the referee).
- (2026-11-01) Never `pkill -f /opt/moonlight-asahi/...`: -f matches your own shell's command line and kills it. Use `pkill -x moonlight`.
- (2026-11-01) Only one Moonlight instance can run at a time (stock and moonlight-asahi included). Kill leftovers before a test or the new one exits immediately.
- (2026-11-01) Never pass `--quit-after` to `moonlight stream`: it quits the app on the host (the host runs a live bot). Pass `--no-quit-after` explicitly.
- (2026-11-01) Moonlight prints "Global video stats" (network/decode/render fps, average decoding time, drops) on a clean exit. Stop it with SIGINT to get them.
- (2026-11-01) HEVC 120 fps at 3456x2234/4K arrived from the 4070 SUPER at 107-115 fps (host-limited: decode fps = network fps, host latency up). H.264 held ~119 fps there.
