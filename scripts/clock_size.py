#!/usr/bin/env python3
"""Print the point size that makes the clock text about N pixels high on the main screen.

Plasma turns points into pixels with the screen's real density, so one point size looks different on every laptop.
"""
import json, subprocess, sys


def points(pixels, dpi):
    return max(1, round(pixels * 72 / dpi))


def main_screen_dpi():
    try:
        out = subprocess.run(["kscreen-doctor", "-j"], capture_output=True, text=True, timeout=10).stdout
        screens = [o for o in json.loads(out)["outputs"] if o.get("enabled") and (o.get("sizeMM") or {}).get("width")]
        screen = min(screens, key=lambda o: o.get("priority") or 99)
        dpi = screen["size"]["width"] / (screen.get("scale") or 1) / screen["sizeMM"]["width"] * 25.4
        return dpi if 50 < dpi < 500 else 96
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError):
        return 96


if __name__ == "__main__":
    print(points(float(sys.argv[1]), main_screen_dpi()))
