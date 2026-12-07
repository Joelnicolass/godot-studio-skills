# Cuts the five photo blades the grass's kinds wear (grass/textures/blade_*.webp) out of
# "Blades of Grass.png", the sheet that comes with "grass variations.fbx": each blade cropped,
# scaled to 32 x 512 and made opaque. The kit's blade has its own shape, so the texture only gives
# the colour along it; where the blade's alpha thins, its pixels blend into the mean of their row,
# so the edges of the cut leave no bright or dark rim.
#
#   python3 -I meadow_lab/tools/cut_blades.py "<folder>/Blades of Grass.png" meadow_lab
#
# Needs Pillow with WebP.
import os
import sys

from PIL import Image

# Where each blade is on the sheet (left, right, top, bottom, in pixels) and the file it becomes.
BLADES = {
	"blade_green_a": (1, 47, 6, 599),
	"blade_green_b": (295, 329, 15, 598),
	"blade_yellow": (74, 115, 7, 599),
	"blade_spotted": (142, 187, 13, 599),
	"blade_dry": (419, 463, 174, 599),
}
SIZE = (32, 512)


def cut(sheet: Image.Image, box: tuple) -> Image.Image:
	x0, x1, y0, y1 = box
	blade = sheet.crop((x0, y0, x1, y1)).resize(SIZE, Image.LANCZOS)
	src = blade.load()
	out = Image.new("RGB", SIZE)
	dst = out.load()
	last = (90, 110, 40)
	for y in range(SIZE[1]):
		solid = [src[x, y] for x in range(SIZE[0]) if src[x, y][3] > 160]
		if solid:
			last = tuple(sum(p[k] for p in solid) // len(solid) for k in range(3))
		for x in range(SIZE[0]):
			p = src[x, y]
			a = p[3] / 255.0
			dst[x, y] = tuple(int(p[k] * a + last[k] * (1.0 - a)) for k in range(3)) if a > 0.6 else last
	return out


def main() -> None:
	sheet = Image.open(sys.argv[1]).convert("RGBA")
	folder = os.path.join(sys.argv[2], "grass", "textures")
	os.makedirs(folder, exist_ok=True)
	for name, box in BLADES.items():
		path = os.path.join(folder, name + ".webp")
		cut(sheet, box).save(path, "WEBP", quality=90)
		print("TEX", path, os.path.getsize(path))


if __name__ == "__main__":
	main()
