#!/usr/bin/env python3
"""Stands in for SDDM's login service, so the login screen can be tested without the real one.
usage: login_service.py <socket> <right password> <log file>"""
import os, socket, struct, sys, time

path, right, log = sys.argv[1:]
text = lambda s: struct.pack(">I", len(s) * 2) + s.encode("utf-16-be")
CONNECT, LOGIN, POWEROFF, REBOOT, SUSPEND = range(5)
HOSTNAME, CAPABILITIES, SUCCEEDED, FAILED, INFORMATION = range(5)


def note(*words):
    with open(log, "a") as f:
        print(*words, file=f)


def strings(data):
    size, = struct.unpack(">I", data[:4])
    return data[4:4 + size].decode("utf-16-be"), data[4 + size:]


server = socket.socket(socket.AF_UNIX); server.bind(path); server.listen()
while True:
    client, _ = server.accept()
    while data := client.recv(65536):
        kind, = struct.unpack(">I", data[:4])
        if kind == CONNECT:
            client.sendall(struct.pack(">II", CAPABILITIES, 1 | 2 | 4)); time.sleep(.05)
            client.sendall(struct.pack(">I", HOSTNAME) + text("test")); note("connected")
        elif kind == LOGIN:
            user, rest = strings(data[4:]); password, rest = strings(rest); session, _ = strings(rest[4:])
            note("login", user, "right" if password == right else "wrong", os.path.basename(session)); time.sleep(.4)
            client.sendall(struct.pack(">I", SUCCEEDED if password == right else FAILED))
        else:
            note({POWEROFF: "poweroff", REBOOT: "reboot", SUSPEND: "suspend"}.get(kind, f"message {kind}"))
