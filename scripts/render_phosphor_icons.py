#!/usr/bin/env python3
"""Build the Phosphor Park Dock and menu-bar PNGs from the Icon Composer layers."""

import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path


RESOURCES = Path(__file__).resolve().parents[1] / "App" / "Resources"
LAYERS = RESOURCES / "PhosphorPark.icon" / "Assets"
CATALOG = RESOURCES / "Assets.xcassets"


def render():
    body = ET.parse(LAYERS / "mark.svg").getroot().find("{http://www.w3.org/2000/svg}path")
    if body is None:
        raise ValueError("Pip's wing outline is missing")
    with tempfile.TemporaryDirectory() as temporary:
        tray = Path(temporary) / "tray.svg"
        tray.write_text(
            '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="220 198 580 580">'
            f'<path fill="#000" d="{body.attrib["d"]}"/></svg>', encoding="utf-8"
        )
        subprocess.run([
            "magick", "-background", "none", str(LAYERS / "screen.svg"), str(LAYERS / "mark.svg"),
            "-compose", "over", "-composite", "-strip", str(CATALOG / "PipDock.imageset" / "pip.png"),
        ], check=True)
        for size, name in ((16, "pip.png"), (32, "pip@2x.png")):
            subprocess.run([
                "magick", "-background", "none", str(tray), "-resize", f"{size}x{size}",
                "-strip", str(CATALOG / "PipTray.imageset" / name),
            ], check=True)


if __name__ == "__main__":
    render()
