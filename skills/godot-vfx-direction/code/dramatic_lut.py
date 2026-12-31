"""A LUT for the strong moments: a strip of 1024 x 32 (32 steps), the one FilterKit reads in `lut_picture`.

    python3 dramatic_lut.py out.png [--black 0.05] [--hard 0.9] [--full 1.5] [--shift 0,-0.17,-0.09]

black  what goes fully black (0 to 0.2)
hard   how much contrast, 0 (none) to 1
full   how much fuller the colours that were already strong get; what is nearly grey ends up grey
shift  where the warm tones go, in red,green,blue: less green and blue takes them from orange to crimson

It needs Python with numpy and Pillow. In Godot the strip is imported as it comes: no compression and no mipmaps.
"""
import argparse

import numpy as np
from PIL import Image

STEPS = 32


def neutral():
    r, g, b = np.meshgrid(np.arange(STEPS), np.arange(STEPS), np.arange(STEPS), indexing="ij")
    strip = np.zeros((STEPS, STEPS * STEPS, 3))
    strip[g, b * STEPS + r] = np.stack([r, g, b], -1) / (STEPS - 1)
    return strip


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def s_curve(c, toe=2.1, shoulder=2.2, pivot=0.2):
    """Sinks what is under the pivot and lifts what is over it. A dark game wants a low pivot."""
    low = pivot * (np.minimum(c, pivot) / pivot) ** toe
    high = 1 - (1 - pivot) * ((1 - np.maximum(c, pivot)) / (1 - pivot)) ** shoulder
    return np.where(c < pivot, low, high)


def dramatic(c, black, hard, full, shift):
    light = (c @ [0.299, 0.587, 0.114])[..., None]
    strong = c.max(-1, keepdims=True) - c.min(-1, keepdims=True)
    cut = np.clip((light - black) / (1 - black), 0, 1)
    cut = cut * (1 - hard) + s_curve(cut) * hard
    color = (c - light) * full * (1 - 0.15 * strong)
    warm = smoothstep(0.05, 0.3, c[..., :1] - np.maximum(c[..., 1:2], c[..., 2:3]))
    color = color + warm * strong * np.array(shift)
    return cut + color * smoothstep(0.04, 0.16, strong)


def three_numbers(text):
    numbers = [float(one) for one in text.split(",")]
    if len(numbers) != 3:
        raise argparse.ArgumentTypeError("three numbers: red,green,blue")
    return numbers


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("out")
    parser.add_argument("--black", type=float, default=0.05)
    parser.add_argument("--hard", type=float, default=0.9)
    parser.add_argument("--full", type=float, default=1.5)
    parser.add_argument("--shift", type=three_numbers, default=[0.0, -0.17, -0.09])
    args = parser.parse_args()
    done = dramatic(neutral(), args.black, args.hard, args.full, args.shift)
    Image.fromarray((np.clip(done, 0, 1) * 255 + 0.5).astype("uint8")).save(args.out)
