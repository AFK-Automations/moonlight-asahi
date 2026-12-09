# Test clips

All clips here are synthetic: FFmpeg's `testsrc2` test pattern (colour bars, a moving gradient line, a checkerboard and a timecode), encoded with libx264 / libx265 (FFmpeg 8, Lavc62).
They contain no screen recordings, games, people or other third-party material.

- `test720.mp4` (H.264 1280x720 30 fps), `test720.h265` (HEVC 1280x720), `test1080hevc.mp4` (HEVC 1920x1080 60 fps): basic decode checks.
- `regress/`: one clip per bitstream feature that once broke the AVD path (HEVC AMP, CTU 32, no WPP, intra refresh, full range, 3456x2234 and 3456x2240 sizes, zero-padded slices like NVENC sends, 4-slice H.264, ...). Each file name says which feature it exercises.

Run them with `tests/decode-test.sh` (see the main README).
