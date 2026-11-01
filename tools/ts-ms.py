#!/usr/bin/env python3
"""Prefix each stdin line with milliseconds since the epoch-ms given as argv[1]."""
import sys, time
t0 = int(sys.argv[1])
for line in sys.stdin:
    sys.stdout.write(f"[{int(time.time()*1000) - t0:6d} ms] {line}")
    sys.stdout.flush()
