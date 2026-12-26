#!/usr/bin/env python3
"""Move and click the pointer, or type, inside the hidden test session.
usage: pointer.py x y [click|double|right|glide]   |   pointer.py x y drag <x> <y> <seconds>   |   pointer.py type <text>   |   pointer.py key <name>"""
import math, os, socket, struct, sys, time
s = socket.socket(socket.AF_UNIX); s.connect(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"])); s.settimeout(2)
send = lambda obj, op, body=b"": s.sendall(struct.pack("<IHH", obj, op, 8 + len(body)) + body)
text = lambda t: struct.pack("<I", len(t) + 1) + (t.encode() + b"\0").ljust((len(t) + 4) // 4 * 4, b"\0")
fixed = lambda v: struct.pack("<i", int(float(v) * 256))
send(1, 1, struct.pack("<I", 2)); send(1, 0, struct.pack("<I", 3))
buf, name = b"", None
while True:
    buf += s.recv(65536); done = False
    while len(buf) >= 8:
        obj, op, size = struct.unpack("<IHH", buf[:8])
        if len(buf) < size: break
        body, buf = buf[8:size], buf[size:]
        if obj == 2 and op == 0:
            n, l = struct.unpack("<II", body[:8]); iface = body[8:7 + l].decode()
            if iface == "org_kde_kwin_fake_input": name, version = n, min(struct.unpack("<I", body[-4:])[0], 4)
        done |= obj == 3
    if done: break
if name is None: sys.exit("fake input is not offered")
send(2, 0, struct.pack("<I", name) + text("org_kde_kwin_fake_input") + struct.pack("<II", version, 4))
send(4, 0, text("test") + text("test"))
KEYS = {**{c: 2 + i for i, c in enumerate("1234567890")}, **{c: 16 + i for i, c in enumerate("qwertyuiop")}, **{c: 30 + i for i, c in enumerate("asdfghjkl")},
        **{c: 44 + i for i, c in enumerate("zxcvbnm")}, "-": 12, " ": 57, "escape": 1, "backspace": 14, "tab": 15, "backtab": 15, "enter": 28, "capslock": 58, "up": 103, "down": 108}
if sys.argv[1] in ("type", "key"):
    for k in sys.argv[2] if sys.argv[1] == "type" else [sys.argv[2]]:
        codes = ([42] if k.isupper() or k == "backtab" else []) + [KEYS[k.lower()]]
        for code, state in [(c, 1) for c in codes] + [(c, 0) for c in reversed(codes)]:
            send(4, 10, struct.pack("<II", code, state)); time.sleep(.015)
    time.sleep(.2); sys.exit()
send(4, 9, fixed(sys.argv[1]) + fixed(sys.argv[2])); time.sleep(.2)
action = (sys.argv + [""])[3]
if action == "glide":  # menus only follow a pointer that keeps moving
    for i in range(12):
        send(4, 9, fixed(float(sys.argv[1]) - 44 + 4 * i) + fixed(float(sys.argv[2]) - 5.5 + i / 2)); time.sleep(.03)
if action == "drag":  # to the second place, and to and fro around it until the time is up
    to, end = [float(v) for v in sys.argv[4:6]], time.time() + float(sys.argv[6]); at = [float(v) for v in sys.argv[1:3]]; i = 0
    send(4, 2, struct.pack("<II", 272, 1)); time.sleep(.05)
    while time.time() < end or i % 40:
        i += 1; f = min(i / 25, 1); sway = 30 * math.sin(i * math.pi / 20)
        send(4, 9, fixed(at[0] + (to[0] - at[0]) * f + sway) + fixed(at[1] + (to[1] - at[1]) * f + sway / 3)); time.sleep(.016)
    send(4, 2, struct.pack("<II", 272, 0))
button = 273 if action == "right" else 272
for _ in range({"click": 1, "double": 2, "right": 1}.get(action, 0)):
    send(4, 2, struct.pack("<II", button, 1)); time.sleep(.05); send(4, 2, struct.pack("<II", button, 0)); time.sleep(.08)
time.sleep(.3)
