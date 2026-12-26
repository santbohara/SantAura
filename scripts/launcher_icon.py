#!/usr/bin/env python3
"""Copy the distribution's own logo with some space around it, so it fits a rounded bar."""
import sys
import xml.etree.ElementTree as ET

source, target, scale = sys.argv[1], sys.argv[2], 0.86
ET.register_namespace("", "http://www.w3.org/2000/svg")
root = ET.parse(source).getroot()
box = root.get("viewBox")
x, y, w, h = map(float, box.replace(",", " ").split()) if box else (0, 0, float(root.get("width").rstrip("px")), float(root.get("height").rstrip("px")))
group = ET.Element("{http://www.w3.org/2000/svg}g", {"transform": f"translate({(x + w / 2) * (1 - scale):g} {(y + h / 2) * (1 - scale):g}) scale({scale:g})"})
for child in list(root):
    if child.tag.rsplit("}", 1)[-1] in ("g", "path", "rect", "circle", "ellipse", "polygon", "use"):
        root.remove(child); group.append(child)
root.append(group)
ET.ElementTree(root).write(target, encoding="utf-8", xml_declaration=True)
