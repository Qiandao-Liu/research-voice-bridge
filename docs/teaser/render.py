"""Render the four-second README loop with the original opening illustration."""

from math import pi, sin, exp
from pathlib import Path
from PIL import Image
import skia as sk

W, H = 960, 420
FRAMES = 50
ink, blue, paper, orange, peach, light = (
    "141932",
    "2448F6",
    "F8F6EE",
    "FF622F",
    "FFBE91",
    "DCE3FF",
)

surface = sk.Surface(W * 2, H * 2)
c = surface.getCanvas()


def color(h):
    return int("ff" + h, 16)


def paint(h, w=0):
    p = sk.Paint(Color=color(h), AntiAlias=True)
    if w:
        p.setStyle(sk.Paint.kStroke_Style)
        p.setStrokeWidth(w)
        p.setStrokeCap(sk.Paint.kRound_Cap)
        p.setStrokeJoin(sk.Paint.kRound_Join)
    return p


def oval(x, y, a, b, h, w=0):
    c.drawOval(sk.Rect.MakeLTRB(x - a, y - b, x + a, y + b), paint(h, w))


def dot(x, y, r, h, w=0):
    oval(x, y, r, r, h, w)


def line(x, y, u, v, h, w):
    c.drawLine(x, y, u, v, paint(h, w))


def rect(x, y, a, b, r, h, w=0):
    c.drawRoundRect(sk.Rect.MakeXYWH(x, y, a, b), r, r, paint(h, w))


def path(h, start, *seq, w=0):
    p = sk.Path().moveTo(*start)
    for s in seq:
        {2: p.lineTo, 4: p.quadTo, 6: p.cubicTo}[len(s)](*s)
    c.drawPath(p, paint(h, w))


def star(x, y, r, h, phase):
    c.save()
    c.translate(x, y)
    c.rotate(8 * sin(phase))
    path(h, (0, -r), (1, -3, r, 0), (2, 3, 0, r), (-2, 3, -r, 0), (-1, -3, 0, -r))
    c.restore()


def wave(phase):
    for i in range(15):
        x = 93 + i * 19
        pulse = (0.65 + 0.35 * sin(phase * 3)) * (
            0.55 + 0.45 * sin(phase * 5 - i * 1.1)
        )
        a = 6 + (14 + 48 * pulse) * exp(-(((i - 7) / 5) ** 2))
        line(x, 177 - a, x, 177 + a, blue, 10)


def logo(x, y, h):
    for i, a in enumerate([5, 14, 21, 14, 5]):
        line(x + i * 10, y - a, x + i * 10, y + a, h, 6)


def portrait(phase):
    # Coffee, headphones and a moving skyline
    c.save()
    c.translate(1200, 350)
    dot(0, 0, 312, light)
    c.save()
    c.clipPath(sk.Path().addCircle(0, 0, 312), doAntiAlias=True)
    dot(174, -132, 80, orange)
    for j in range(12):
        x = (j * 95 - 14 * sin(phase)) % 1140 - 480
        y = 26 + 45 * sin(j * 32)
        rect(x, y, 91, 400, 2, "B4C3FF")
        for u in range(3):
            for v in range(4):
                rect(x + 14 + u * 25, y + 19 + v * 32, 11, 17, 0, light)
    c.translate(-22, 7 * sin(phase * 2))
    # Hair and profile
    dot(-159, -132, 75, ink)
    dot(-200, -95, 62, ink)
    oval(-59, -90, 132, 141, ink)
    path(
        peach,
        (-88, -80),
        (-7, -204, 55, -169),
        (84, -143, 89, -77),
        (115, -37),
        (92, -32),
        (88, 41, 48, 41),
        (6, 40),
        (3, 95),
        (-120, 81),
        (-98, -53),
    )
    path(
        ink,
        (-164, -81),
        (-153, -230, -24, -224),
        (46, -224, 98, -168, 64, -144),
        (18, -147, -20, -120, -42, -62),
        (-85, 6),
    )
    line(44, -96, 65, -100, ink, 6)
    oval(62, -75, 5, 8 if abs(phase - pi) > 0.12 else 1, ink)
    path(ink, (61, -8), (73, 2, 88, -7), w=4)
    oval(34, -43, 19, 9, "F69171")
    path(
        blue,
        (-293, 356),
        (-287, 130, -181, 73),
        (-127, 31, 1, 61),
        (124, 93, 153, 296),
        (155, 371),
    )
    path(blue, (-149, 105), (-235, 33, -185, 7), (-97, -14, 11, 58), (40, 88, 29, 112))
    path(ink, (-185, 56), (-103, 67, -51, 131), w=5)
    line(25, 97, 42, 186, paper, 5)
    path(paper, (-130, -83), (-147, -251, -4, -243), (42, -238, 60, -201), w=15)
    oval(-112, -62, 47, 61, paper)
    oval(-115, -62, 34, 48, blue)
    logo(-134, -61, paper)
    # Bent arm, coffee and handle
    c.translate(0, 6 * sin(phase * 2))
    rect(206, 97, 64, 57, 25, ink, 12)
    path(
        paper,
        (127, 73),
        (228, 73),
        (220, 169),
        (208, 183, 152, 183),
        (137, 177, 127, 73),
    )
    oval(178, 74, 51, 10, ink)
    for j in range(2):
        x = 170 + j * 23
        path(
            paper,
            (x, 49),
            (x + 18, 26, x - 19, 19, x + 4, 3 + 9 * sin(phase * 2 + j)),
            w=5,
        )
    path(
        peach,
        (66, 238),
        (118, 136),
        (147, 106, 167, 118),
        (191, 122, 190, 145),
        (182, 180, 152, 193),
        (128, 246),
    )
    line(165, 134, 190, 140, ink, 3)
    path(
        blue,
        (-144, 206),
        (-64, 142, 37, 229),
        (102, 161),
        (178, 223),
        (110, 344),
        (-95, 360),
    )
    path(ink, (-151, 181), (-67, 150, 29, 215), (96, 159), (165, 213), w=5)
    c.restore()
    star(275, -210, 41, blue, phase)
    star(-252, 202, 32, orange, phase)
    c.restore()


font = sk.Font(sk.Typeface.MakeFromName("Helvetica Neue", sk.FontStyle.Bold()), 118)
font.setSubpixel(True)


def frame(i):
    # All movement is periodic. Omit the duplicate endpoint to avoid a pause.
    phase = 2 * pi * (i % FRAMES) / FRAMES
    c.clear(color(paper))
    c.save()
    c.scale(W * 2 / 1600, H * 2 / 700)
    wave(phase)
    c.drawString("Talk research", 80, 370, font, paint(blue))
    c.drawString("with Codex.", 80, 502, font, paint(ink))
    portrait(phase)
    c.restore()
    rgba = surface.makeImageSnapshot().toarray(
        colorType=sk.ColorType.kRGBA_8888_ColorType
    )
    return Image.fromarray(rgba).convert("RGB").resize((W, H), Image.Resampling.LANCZOS)


if __name__ == "__main__":
    # Use one palette to keep still areas stable across frames.
    palette = frame(0).quantize(colors=96)
    frames = [
        frame(i).quantize(palette=palette, dither=Image.Dither.NONE)
        for i in range(FRAMES)
    ]
    frames[0].save(
        Path(__file__).with_name("preview.gif"),
        save_all=True,
        append_images=frames[1:],
        duration=4000 // FRAMES,
        loop=0,
        disposal=1,
        optimize=True,
    )
