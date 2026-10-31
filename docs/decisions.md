# Decisions

YYYY-MM-DD | decision | why

2026-10-30 | NOPASSWD sudoers entry for the build user on the dev machine (not part of this repo) | CEO: coder needs unattended root for builds/installs
2026-10-30 | GitHub home AFK-Automations/moonlight-asahi, public | CEO
2026-10-30 | v1 scope: Ubuntu Asahi only (.deb); Fedora Asahi Remix is v2 | CEO
2026-10-30 | Nothing secret in git (no passwords, tokens, sudoers content, ~/.config dumps); LAN IPs/hostnames in evidence are OK | CEO
2026-10-30 | Do not touch GNOME extensions, Blur My Shell, display config, /etc/modprobe.d/appledrm-notch.conf | CEO
2026-10-30 | Stock moonlight-qt 6.2.0 is left untouched; new build installs beside it | CEO
2026-10-30 | No kernel/module/firmware replacement in v1; such needs are recorded as PROPOSED | CEO
2026-10-30 | prefix /opt/moonlight-asahi, binary name moonlight-asahi | coexist with stock moonlight-qt and system FFmpeg
2026-10-30 | Candidate A base: Kwiboo/FFmpeg v4l2-request-n8.1 @ b57fbbe + patches/ffmpeg 0001-0005 | newest 8.x v4l2-request branch; aquarat's AVD patches target this exact commit
2026-10-30 | Candidate B: Connorbelez/libva-v4l2_request @ b775d9b | reference VA-API shim with AVD fixes
2026-10-30 | WINNER: candidate A (FFmpeg v4l2request). Both pass all clips with 0 kernel avd lines and bit-identical output; A HEVC 1080p60 = 740 fps (B 699), H.264 720p 657 (B 587), HEVC Annex-B 963 (B 755) | rule: prefer A when both pass (no libva indirection); A is also faster
2026-10-30 | Launcher installed as /usr/bin/moonlight-asahi (not /usr/local/bin) | the .deb owns it; Debian packages must not ship files in /usr/local
2026-10-30 | FFmpeg built with v4l2request + vaapi + vulkan hwcontexts, decoders h264/hevc/vp9/av1(+dav1d), swscale; no libshaderc | Moonlight needs avcodec/avutil/swscale and the Vulkan hwcontext for its libplacebo renderer
2026-10-30 | No Moonlight source patches in v0.1.0 | 6.2.0 already treats an unknown DRM_PRIME hwaccel (v4l2request) as zero-copy DRM/EGL
2026-10-30 | Phase 7 (live stream) skipped | no paired host on this machine; pairing needs a PIN on the host
2026-10-30 | moonlight-asahi shares Moonlight.conf with stock moonlight-qt (same Qt org/app name) | keeps pairing; coder backs the file up before every run and checks it is unchanged
