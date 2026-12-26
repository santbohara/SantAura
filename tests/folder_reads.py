#!/usr/bin/env python3
"""Count how often a folder is opened while a command runs. usage: folder_reads.py <folder> <command...>"""
import ctypes, os, struct, subprocess, sys, time

libc = ctypes.CDLL(None, use_errno=True)
fd = libc.inotify_init1(os.O_NONBLOCK)
if fd < 0 or libc.inotify_add_watch(fd, sys.argv[1].encode(), 0x20) < 0:  # IN_OPEN
    sys.exit("cannot watch " + sys.argv[1])
subprocess.run(sys.argv[2:], check=True)
time.sleep(1)
reads = 0
try:
    data = os.read(fd, 65536)
    while data:
        _, mask, _, length = struct.unpack("iIII", data[:16])
        reads += bool(mask & 0x40000000) and length == 0  # the folder itself, not a file in it
        data = data[16 + length:]
except BlockingIOError:
    pass
print(reads)
