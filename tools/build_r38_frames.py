"""Produce the shared 128 px nine-slice frame set. Run from the project root."""
from pathlib import Path
from PIL import Image, ImageDraw

FRAMES = {
    # top, bottom, rim, bright inlay, inset edge
    "panel": ("#172943", "#0d1729", "#715a38", "#d5af67", "#30495c"),
    "button": ("#243952", "#162439", "#78745f", "#c7bc91", "#466175"),
    "hover": ("#2e5265", "#1a3448", "#b9aa75", "#fff0be", "#669195"),
    "selected": ("#334553", "#232d41", "#bc975b", "#ffe0a1", "#847451"),
    "disabled": ("#222d3e", "#17202e", "#464d54", "#667180", "#36414e"),
    "mythic": ("#432f52", "#241e3a", "#9d7767", "#f1c886", "#69506e"),
    "danger": ("#573842", "#352433", "#af786c", "#f4b3a0", "#764b55"),
    "primary": ("#e6c98a", "#bb9557", "#806037", "#fff1be", "#947548"),
    "summon": ("#34385b", "#242441", "#958068", "#edd6a3", "#62557b"),
}


def render(name, colors):
    top, bottom, rim, glint, inset = colors
    image = Image.new("RGBA", (128, 128))
    draw = ImageDraw.Draw(image)
    rgb = lambda value: bytes.fromhex(value[1:])
    for y in range(128):
        amount = min(1, max(0, (y - 5) / 117))
        color = tuple(round(a + (b - a) * amount) for a, b in zip(rgb(top), rgb(bottom)))
        draw.line((0, y, 127, y), fill=color)
    for offset, color in [(0, "#111422"), (1, rim), (2, rim), (4, inset)]:
        draw.rectangle((offset, offset, 127-offset, 127-offset), outline=color)
    corner = Image.new("RGBA", (24, 24))
    pen = ImageDraw.Draw(corner)
    pen.line([(3, 20), (3, 10), (10, 3), (20, 3)], fill=glint, width=2)
    pen.line([(6, 16), (6, 11), (11, 6), (16, 6)], fill=rim)
    pen.polygon([(6, 3), (9, 6), (6, 9), (3, 6)], fill=glint)
    for rot in range(4):
        image.alpha_composite(corner.rotate(rot*90), [(0, 0), (0, 104), (104, 104), (104, 0)][rot])
    image.save(Path("assets/r38") / ("r18_ui_" + name + ".png"))


if __name__ == "__main__":
    for kind, palette in FRAMES.items():
        render(kind, palette)
