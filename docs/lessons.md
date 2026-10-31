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
