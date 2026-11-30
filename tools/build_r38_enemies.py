"""Build the R38 enemy poses from twenty masters. Run from the project root."""
import json
import math
from pathlib import Path

from PIL import Image, ImageOps, ImageDraw

MASTER = Path("art_source/r38")
OUT = Path("assets/r38/enemies")
# Tier tints preserve the material highlights of the original sprite.
TINTS = [(None, 0), ("#41bdcf", .23), ("#c05b9b", .30), ("#7651cb", .48), ("#fa843e", .45)]
BOSS_TINTS = [(None, 0), ("#8d54df", .51), ("#ec814f", .52)]
FALLBACKS = {"normal": "m00_1", "fast": "m01_1", "armor": "m02_1", "boss": "b01"}


def graded_master(original, tint, strength, side):
    image = original.copy()
    alpha = image.getchannel("A")
    rgb = image.convert("RGB")
    if tint:
        gradient = ImageOps.colorize(ImageOps.grayscale(rgb), "#110e27", "#ffeac4", mid=tint)
        rgb = Image.blend(rgb, gradient, strength)
    # The final on-board scale is 38–96 px. Quantize here for readable value clusters.
    rgb.putalpha(alpha)
    rgb.thumbnail((side - 12, side - 13), Image.Resampling.LANCZOS)
    alpha = rgb.getchannel("A").point(lambda a: 255 if a >= 124 else 0)
    quant = rgb.convert("RGB").quantize(colors=74, dither=Image.Dither.NONE).convert("RGBA")
    quant.putalpha(alpha)
    return quant


def pose(body, side, step, rank, flying):
    out = Image.new("RGBA", (side, side))
    width, height = body.size
    stride = [0, 1, 0, -1][step]
    # Feet and shoulders counter-swing. Spirits bend in a wave instead of walking.
    lift = [0, -1, -2, -1][step] if flying else [0, -1, 1, -1][step]
    for y in range(height):
        level = y / max(1, height-1)
        dx = round(stride * (2.4 * math.sin(level*math.pi*1.7) if flying else 3.8*(level-.35)))
        out.paste(body.crop((0, y, width, y+1)), ((side-width)//2 + dx, side-height-3+y+lift))
    if rank:
        # Floating tier sigils make silhouettes legible even under a freeze tint.
        draw = ImageDraw.Draw(out)
        colors = ["#8ee9eb", "#de9bdc", "#bb9cff", "#ffbe6e"]
        center = side//2
        for i in range(rank):
            x=center + (i*4-(rank-1)*2)
            y=max(3,side-height-9)+abs(i-(rank-1)/2)//1
            draw.polygon([(x,y-2),(x+2,y),(x,y+2),(x-2,y)], fill=colors[rank-1],outline="#312841")
    return out


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    catalog=json.loads(Path("assets/enemy_catalog.json").read_text())
    manifest_path=Path("assets/texture_manifest.json")
    manifest=json.loads(manifest_path.read_text())
    for group, enemies in catalog.items():
        for data in enemies:
            key = data["id"]
            if group == "monsters":
                family = int(key[1:3])
                rank = data["tier"]-1
                tint, strength = TINTS[rank]
                source, side = "troops", 74
                flying = family in [0,4,5,6]
            else:
                family = (int(key[1:])-1)%10
                rank = 0 if group=="bosses" else (1 if int(key[1:])<=10 else 2)
                tint, strength = BOSS_TINTS[rank]
                source, side = "bosses", 108
                flying = family in [1,3,9]
            original = Image.open(MASTER / ("%s_%02d.png" % (source,family))).convert("RGBA")
            body = graded_master(original, tint, strength, side)
            for step in range(4):
                name = "enemy_%s_walk%d" % (key, step)
                path = OUT / (name + ".png")
                pose(body, side, step, rank, flying).save(path, optimize=True)
                manifest[name] = "res://" + path.as_posix()
                if step==0: manifest["enemy_"+key] = manifest[name]
    for alias, key in FALLBACKS.items():
        for suffix in ["", "_walk0", "_walk1", "_walk2", "_walk3"]:
            manifest["enemy_"+alias+suffix] = manifest["enemy_"+key+suffix]
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+"\n")


if __name__ == "__main__":
    main()
