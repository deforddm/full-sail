"""Draw the Full Sail ship icon (the same picture as main.gd's _make_icon) and save it as an .ico."""
import sys
from PIL import Image


def draw(size: int = 64) -> Image.Image:
    img = Image.new("RGBA", (64, 64), (64, 153, 242, 255))
    px = img.load()
    for y in range(64):
        for x in range(64):
            c = None
            if y >= 50:
                c = (26, 89, 191)
            if 40 <= y < 52 and 10 + (y - 40) <= x <= 54 - (y - 40):
                c = (128, 77, 38)
            if 30 <= x <= 32 and 8 <= y < 40:
                c = (77, 51, 26)
            if 10 <= y < 37 and 33 < x <= 33 + (y - 10) * 0.7:
                c = (255, 255, 242)
            if 16 <= y < 37 and 29 - (y - 16) * 0.6 <= x < 29:
                c = (242, 217, 77)
            if c is not None:
                px[x, y] = c + (255,)
    return img.resize((size, size), Image.NEAREST)


if __name__ == "__main__":
    draw(256).save(sys.argv[1], format="ICO", sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (256, 256)])
