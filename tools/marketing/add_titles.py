"""Add title text to the raw renders: assets/marketing/raw/*.png -> assets/marketing/*.png (Roblox-ready sizes)."""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
RAW = os.path.join(ROOT, "assets", "marketing", "raw")
OUT = os.path.join(ROOT, "assets", "marketing")

SERIF = ["/usr/share/fonts/truetype/crosextra/Caladea-Bold.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
         "C:/Windows/Fonts/georgiab.ttf", "/Library/Fonts/Georgia Bold.ttf"]
SANS = ["/usr/share/fonts/opentype/inter/Inter-Bold.otf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "C:/Windows/Fonts/arialbd.ttf", "/Library/Fonts/Arial Bold.ttf"]


def font(paths, size):
    for p in paths:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default(size)


def shadowed(img, xy, text, fnt, fill, anchor, spread=6, shadow=(0, 0, 0, 200)):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.text((xy[0] + 3, xy[1] + 4), text, font=fnt, fill=shadow, anchor=anchor)
    layer = layer.filter(ImageFilter.GaussianBlur(spread))
    img.alpha_composite(layer)
    ImageDraw.Draw(img).text(xy, text, font=fnt, fill=fill, anchor=anchor, stroke_width=2, stroke_fill=(40, 20, 10, 255))


def vignette(img, strength=0.45):
    w, h = img.size
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    d.ellipse((-w * 0.25, -h * 0.35, w * 1.25, h * 1.35), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(w // 10))
    dark = Image.new("RGBA", (w, h), (0, 0, 0, int(255 * strength)))
    dark.putalpha(Image.eval(mask, lambda v: int((255 - v) * strength)))
    img.alpha_composite(dark)


THUMBS = {
    "thumb_hollowmere": ("Tame a horse. Ride the open wilds.", "thumbnail_1_hollowmere.png"),
    "thumb_boss": ("Parry, dodge and topple giant bosses.", "thumbnail_2_boss.png"),
    "thumb_rift": ("Carry the light into the Rift.", "thumbnail_3_rift.png"),
}

if __name__ == "__main__":
    gold = (255, 206, 120, 255)
    for raw, (tagline, out) in THUMBS.items():
        img = Image.open(os.path.join(RAW, raw + ".png")).convert("RGBA").resize((1920, 1080), Image.LANCZOS)
        vignette(img)
        shadowed(img, (960, 70), "LANTERNFALL", font(SERIF, 150), gold, "mt", spread=10)
        shadowed(img, (960, 1010), tagline, font(SANS, 58), (255, 245, 230, 255), "mb")
        img.convert("RGB").save(os.path.join(OUT, out))
        print("wrote", out)
    icon = Image.open(os.path.join(RAW, "icon.png")).convert("RGBA").resize((512, 512), Image.LANCZOS)
    vignette(icon, 0.35)
    shadowed(icon, (256, 492), "LANTERNFALL", font(SERIF, 62), gold, "mb", spread=5)
    icon.convert("RGB").save(os.path.join(OUT, "icon_512.png"))
    print("wrote icon_512.png")
