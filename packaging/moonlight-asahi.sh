#!/bin/sh
# Moonlight built against FFmpeg with the V4L2 request API, so it can use the
# Apple AVD hardware decoder on Asahi Linux. Libraries come from
# /opt/moonlight-asahi/lib via the binary's RUNPATH.
exec /opt/moonlight-asahi/bin/moonlight "$@"
