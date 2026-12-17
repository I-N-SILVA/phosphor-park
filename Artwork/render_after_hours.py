#!/usr/bin/env python3
"""Render the original After Hours pixel-art wallpapers (Pillow and FFmpeg)."""

import argparse
import random
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw


FPS = 24
FRAME_COUNT = 192
SIZE = (320, 180)
ROOT = Path(__file__).resolve().parents[1] / "Resources" / "AfterHours"


def gradient(top, bottom):
    image = Image.new("RGB", SIZE)
    draw = ImageDraw.Draw(image)
    for y in range(SIZE[1]):
        amount = round(y / (SIZE[1] - 1) * 32) / 32
        color = tuple(round(a + (b - a) * amount) for a, b in zip(top, bottom))
        draw.line((0, y, SIZE[0], y), fill=color)
    return image


def rain_terminal():
    image = gradient((13, 22, 37), (34, 62, 63))
    d = ImageDraw.Draw(image)
    rng = random.Random(91)
    for x in range(-8, 320, 12):
        width, roof = rng.randint(10, 25), rng.randint(33, 91)
        d.rectangle((x, roof, x + width, 128), fill=rng.choice(("#141E30", "#19293A", "#263647")))
        for wx in range(x + 3, x + width - 2, 5):
            for wy in range(roof + 5, 118, 7):
                if rng.random() < 0.21:
                    d.rectangle((wx, wy, wx + 1, wy + 1), fill=rng.choice(("#44686B", "#71615A", "#9E775F")))
    d.polygon(((0, 120), (320, 127), (320, 180), (0, 180)), fill="#17282E")
    d.polygon(((0, 125), (320, 130), (320, 132), (0, 130)), fill="#526762")
    for y, color in ((148, "#2E4345"), (159, "#283A40"), (172, "#23343A")):
        d.line((0, y + 4, 320, y - 4), fill=color, width=2)
    d.polygon(((0, 18), (158, 30), (181, 45), (0, 40)), fill="#101A27")
    d.line((0, 40, 181, 45), fill="#456265")
    d.rectangle((67, 37, 71, 128), fill="#192B35")
    d.line((71, 43, 71, 125), fill="#476767")
    d.rectangle((216, 47, 222, 130), fill="#1A2D35")
    d.rectangle((218, 49, 219, 127), fill="#42665E")
    d.rectangle((197, 43, 256, 66), fill="#10252C", outline="#73927D", width=2)
    d.rectangle((200, 46, 253, 63), fill="#30584C")
    d.line((208, 55, 217, 55), fill="#AAF0C3", width=2)
    d.line((213, 51, 208, 55, 213, 59), fill="#AAF0C3", width=2)
    for index in range(4):
        x = 224 + index * 6
        d.rectangle((x, 53, x + 3, 57), fill="#86DBAC")
    for _ in range(180):
        x, y = rng.randrange(320), rng.randrange(132, 180)
        d.line((x, y, x + rng.randint(1, 9), y), fill=rng.choice(("#35504E", "#3E5558", "#22333B")))
    drops = [(rng.randrange(340), rng.randrange(192), rng.choice((1, 2, 3)), rng.randrange(2, 7)) for _ in range(124)]

    def draw_frame(frame):
        result = image.copy()
        pen = ImageDraw.Draw(result)
        for x, y, speed, length in drops:
            dy = (y + frame * speed) % 192 - 8
            dx = x - dy // 2
            pen.line((dx, dy, dx - length // 2, dy + length), fill="#517672" if speed == 3 else "#34505C")
        return result

    return image, draw_frame


def sleep_mode():
    image = gradient((19, 21, 42), (54, 32, 61))
    d = ImageDraw.Draw(image)
    rng = random.Random(98)
    d.polygon(((0, 144), (151, 105), (320, 142), (320, 180), (0, 180)), fill="#24223B")
    for x in range(-130, 480, 31):
        d.line((160, 105, x, 180), fill="#38314A")
    for y in (125, 134, 148, 170):
        d.line((0, y, 320, y), fill="#3C334D")
    lights = []
    for x, top, width, bottom in ((8, 29, 53, 147), (67, 48, 35, 131), (112, 60, 26, 119), (181, 57, 26, 119), (215, 43, 35, 132), (259, 24, 52, 149)):
        d.polygon(((x, top), (x + width - 7, top + 7), (x + width, top + 4), (x + width, bottom - 4), (x, bottom)), fill="#131A2C")
        d.line((x, top, x, bottom), fill="#615371", width=2)
        d.line((x, top, x + width - 2, top + 6), fill="#746280", width=2)
        for y in range(top + 14, bottom - 8, 9):
            d.rectangle((x + 5, y, x + width - 7, y + 5), fill="#292D42", outline="#393751")
            d.line((x + 9, y + 2, x + width - 18, y + 2), fill="#565068")
            lights.append((x + width - 10, y + 2, rng.randrange(8)))
    d.ellipse((130, 113, 190, 121), fill="#5D4260")
    d.rectangle((150, 82, 171, 102), fill="#1B2739", outline="#856282", width=2)
    d.rectangle((154, 86, 167, 97), fill="#476263")
    d.rectangle((158, 103, 163, 112), fill="#645168")
    d.line((151, 113, 170, 113), fill="#75617C", width=2)
    d.line((156, 93, 159, 93, 160, 90, 162, 95, 164, 93, 166, 93), fill="#A0D7AE")

    def draw_frame(frame):
        result = image.copy()
        pen = ImageDraw.Draw(result)
        for x, y, phase in lights:
            pulse = (frame // (FRAME_COUNT // 8) + phase) % 8
            pen.point((x, y), fill=("#8AC9AA" if pulse in (0, 1, 2) else "#66526D"))
            if pulse == 1:
                pen.point((x - 2, y), fill="#CA8C7D")
        return result

    return draw_frame(0), draw_frame


def last_train():
    image = gradient((23, 18, 39), (116, 65, 76))
    d = ImageDraw.Draw(image)
    rng = random.Random(97)
    d.ellipse((132, 23, 188, 79), fill="#C8948C")
    for y in range(37, 82, 5):
        d.line((123, y, 199, y), fill="#755068")
    for level, color in ((92, "#463750"), (111, "#302B43"), (128, "#262437")):
        x = 0
        while x < 320:
            width, height = rng.randint(5, 18), rng.randint(8, 30)
            d.rectangle((x, level - height, x + width, 132), fill=color)
            if rng.random() < 0.36:
                d.point((x + 2, level - height + 4), fill="#D39682")
            x += width + rng.randint(1, 5)
    d.rectangle((0, 131, 320, 180), fill="#221F34")
    for y in (133, 145, 154, 174):
        d.line((0, y + 4, 320, y), fill="#463647", width=2)
    for x in (21, 103, 240, 299):
        d.line((x, 90, x, 151), fill="#33283A", width=2)
        d.line((x - 6, 91, x + 6, 91), fill="#634657", width=2)
    d.line((0, 95, 320, 89), fill="#463849")

    def draw_frame(frame):
        result = image.copy()
        pen = ImageDraw.Draw(result)
        position = int(frame / FRAME_COUNT * 620) - 286
        for index in range(5):
            x = position + index * 55
            pen.rounded_rectangle((x, 104, x + 51, 129), radius=4, fill="#5C4354", outline="#967079", width=1)
            pen.line((x + 3, 123, x + 49, 123), fill="#BC837A")
            for window in range(5):
                wx = x + 4 + window * 9
                lit = (index * 5 + window) % 7 != 0
                pen.rectangle((wx, 110, wx + 6, 118), fill="#F1BC8B" if lit else "#463A50")
                if lit:
                    pen.line((wx + 1, 117, wx + 5, 117), fill="#BF8275")
        pen.line((0, 132, 320, 132), fill="#71606A")
        return result

    return draw_frame(FRAME_COUNT // 2), draw_frame


LOOKS = {
    "RainTerminal": rain_terminal,
    "SleepMode": sleep_mode,
    "LastTrain": last_train,
}


def render(look, output):
    folder = output / look
    folder.mkdir(parents=True, exist_ok=True)
    still, draw_frame = LOOKS[look]()
    still.resize((1280, 720), Image.Resampling.NEAREST).save(folder / "preview.jpg", quality=91)
    command = [
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "rawvideo",
        "-pixel_format", "rgb24", "-video_size", "320x180", "-framerate", str(FPS),
        "-i", "pipe:0", "-vf", "scale=1280:720:flags=neighbor", "-c:v", "libx264",
        "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
        str(folder / "loop.mp4"),
    ]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        for frame in range(FRAME_COUNT):
            encoder.stdin.write(draw_frame(frame).tobytes())
        encoder.stdin.close()
        if encoder.wait():
            raise subprocess.CalledProcessError(encoder.returncode, command)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--look", choices=LOOKS)
    parser.add_argument("--output", type=Path, default=ROOT)
    args = parser.parse_args()
    for look in (args.look,) if args.look else LOOKS:
        render(look, args.output)
