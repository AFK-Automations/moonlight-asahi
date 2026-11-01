# pktdump: capture the exact packets Moonlight hands to FFmpeg

LD_PRELOAD shim that wraps `avcodec_send_packet()` and appends every packet's raw bytes to a file.
Build: `gcc -shared -fPIC -O2 -I<ffmpeg include dir, e.g. build/ffmpeg-stage/opt/moonlight-asahi/include> -o dump.so dump.c -ldl`
Use: `PKTDUMP_FILE=/path/out.bin LD_PRELOAD=$PWD/dump.so moonlight-asahi stream <host> Desktop ...`
The output is an Annex-B elementary stream (H.264 or HEVC). The first groups are Moonlight's built-in startup test clip, not the live stream.
Live captures show the user's desktop: keep them in tests/private/ (git-ignored), never commit them.
