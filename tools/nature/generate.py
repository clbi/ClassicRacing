"""Builds the foliage textures in assets/nature from photographed leaves.

Usage: python3 tools/nature/generate.py <folder with ambientCG materials> [output folder]

The folder needs the 1K JPG versions of LeafSet002, LeafSet005, Foliage001, Foliage002 and
Foliage006 from ambientCG (CC0). Needs numpy, scipy and pillow.

Every picture is a "card": a flat branch or plant growing from the middle of the bottom edge.
"""

import math
import multiprocessing
import pathlib
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance
from scipy import ndimage

SOURCE = pathlib.Path(sys.argv[1])
TARGET = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else "assets/nature")
SIZE = 1024


def cutouts(name, smallest=4000):
    """Every separate leaf in an ambientCG atlas, as RGBA pictures."""
    color = Image.open(next(SOURCE.rglob(f"*{name}*_Color.jpg"))).convert("RGB")
    opacity = Image.open(next(SOURCE.rglob(f"*{name}*_Opacity.jpg"))).convert("L")
    solid = ndimage.binary_opening(np.asarray(opacity) > 100, iterations=1)
    labels, _ = ndimage.label(ndimage.binary_dilation(solid, iterations=2))
    found = []
    for i, box in enumerate(ndimage.find_objects(labels), start=1):
        if (labels[box] == i).sum() < smallest:
            continue
        rows, columns = box
        area = (columns.start, rows.start, columns.stop, rows.stop)
        mask = np.where(labels[box] == i, np.asarray(opacity.crop(area)), 0).astype(np.uint8)
        leaf = color.crop(area)
        leaf.putalpha(Image.fromarray(mask))
        found.append(leaf)
    return found


def tint(image, brightness, saturation=1.0, shift=(1.0, 1.0, 1.0)):
    alpha = image.getchannel("A")
    rgb = ImageEnhance.Color(image.convert("RGB")).enhance(saturation)
    values = np.asarray(rgb, dtype=np.float32) * brightness * np.array(shift, dtype=np.float32)
    result = Image.fromarray(values.clip(0, 255).astype(np.uint8))
    result.putalpha(alpha)
    return result


def place(card, leaf, foot, angle, length):
    """Pastes a leaf that points straight up, turned clockwise, with its foot at a point."""
    scale = length / leaf.height
    width = max(2, round(leaf.width * scale))
    leaf = leaf.resize((width, max(2, round(length))), Image.LANCZOS)
    side = 2 * int(math.hypot(leaf.width, leaf.height)) + 2
    turned = Image.new("RGBA", (side, side))
    turned.paste(leaf, (side // 2 - leaf.width // 2, side // 2 - leaf.height))
    turned = turned.rotate(-angle, Image.BICUBIC)
    card.alpha_composite_safe(turned, round(foot[0] - side / 2), round(foot[1] - side / 2))


class Card:
    def __init__(self, width=SIZE, height=SIZE):
        self.image = Image.new("RGBA", (width, height))

    def alpha_composite_safe(self, picture, x, y):
        layer = Image.new("RGBA", self.image.size)
        layer.paste(picture, (x, y))
        self.image.alpha_composite(layer)

    def line(self, points, width, color):
        big = Image.new("RGBA", (self.image.width * 2, self.image.height * 2))
        pen = ImageDraw.Draw(big)
        pen.line([(x * 2, y * 2) for x, y in points], fill=color, width=round(width * 2), joint="curve")
        self.image.alpha_composite(big.resize(self.image.size, Image.LANCZOS))

    def save(self, name):
        """Spreads the colour under the transparent parts, so mipmaps get no dark edges."""
        pixels = np.array(self.image)
        empty = pixels[..., 3] < 128
        nearest = ndimage.distance_transform_edt(empty, return_distances=False, return_indices=True)
        pixels[..., :3] = pixels[..., :3][tuple(nearest)]
        TARGET.mkdir(parents=True, exist_ok=True)
        Image.fromarray(pixels).save(TARGET / f"{name}.png")


def spruce():
    """A flat bough: side twigs with short needles, slightly lighter at the young tips."""
    rng = random.Random(1)
    twigs = [((512, 1020), (512, 60))]
    for i in range(13):
        along = (i + rng.random() * 0.5) / 13
        for side in (-1, 1):
            foot = (512, 985 - 860 * along)
            reach = (430 * (1.0 - along) ** 0.8 * min(1.0, 0.4 + along * 4.0) + 60) * rng.uniform(0.75, 1.05)
            angle = side * math.radians(rng.uniform(44, 60))
            tip = (foot[0] + math.sin(angle) * reach, foot[1] - math.cos(angle) * reach)
            twigs.append((foot, tip))
            for part in (0.3, 0.52, 0.74):
                if reach < 130:
                    continue
                start = (foot[0] + (tip[0] - foot[0]) * part, foot[1] + (tip[1] - foot[1]) * part)
                for fork in (-1, 1):
                    turn = angle + fork * math.radians(rng.uniform(32, 48))
                    size = reach * 0.4 * (1.15 - part)
                    twigs.append((start, (start[0] + math.sin(turn) * size, start[1] - math.cos(turn) * size)))
    card = Card()
    for light in (0.45, 0.85, 1.25):
        big = Image.new("RGBA", (SIZE * 2, SIZE * 2))
        pen = ImageDraw.Draw(big)
        for foot, tip in twigs:
            direction = math.atan2(tip[0] - foot[0], foot[1] - tip[1])
            pen.line([(foot[0] * 2, foot[1] * 2), (tip[0] * 2, tip[1] * 2)], fill=(74, 54, 38, 255), width=6)
            length = math.dist(foot, tip)
            for _ in range(int(length * 0.7)):
                along = rng.uniform(0.04, 1.0)
                x = foot[0] + (tip[0] - foot[0]) * along
                y = foot[1] + (tip[1] - foot[1]) * along
                turn = direction + rng.choice((-1, 1)) * math.radians(rng.uniform(20, 65))
                needle = rng.uniform(17, 27)
                young = smooth(0.7, 1.0, along) * 0.35
                shade = light * rng.uniform(0.7, 1.15)
                color = (int((62 + 60 * young) * shade), int((80 + 66 * young) * shade), int(40 * shade), 255)
                end = (x + math.sin(turn) * needle, y - math.cos(turn) * needle)
                pen.line([(x * 2, y * 2), (end[0] * 2, end[1] * 2)], fill=color, width=4)
        card.image.alpha_composite(big.resize((SIZE, SIZE), Image.LANCZOS))
    card.save("spruce_branch")


def birch_bark():
    """White paper bark with dark dashes and a few rough scars. Repeats in both directions."""
    rng = random.Random(6)
    noise = np.random.default_rng(6).normal(size=(SIZE, SIZE))
    streaks = ndimage.gaussian_filter(noise, (2.5, 40), mode="wrap")
    fine = ndimage.gaussian_filter(noise, (1, 5), mode="wrap")
    light = 0.80 + 0.07 * streaks / streaks.std() * 0.6 + 0.02 * fine / fine.std()
    big = np.ones((SIZE, SIZE))
    for _ in range(150):
        x, y = rng.randrange(SIZE), rng.randrange(SIZE)
        across, tall = rng.uniform(12, 70), rng.uniform(1.5, 4.5)
        if rng.random() < 0.09:
            across, tall = rng.uniform(60, 130), rng.uniform(14, 34)
        dx = (np.arange(SIZE) - x + SIZE // 2) % SIZE - SIZE // 2
        dy = (np.arange(SIZE) - y + SIZE // 2) % SIZE - SIZE // 2
        shape = (dx[None, :] / across) ** 2 + (dy[:, None] / tall) ** 2
        big = np.minimum(big, 0.16 + 0.84 * np.clip((shape + 0.25 * fine / fine.std() - 0.6) * 1.6, 0, 1))
    color = np.clip((light * big)[..., None] * np.array([0.96, 0.93, 0.87]) * 255, 0, 255)
    TARGET.mkdir(parents=True, exist_ok=True)
    Image.fromarray(color.astype(np.uint8)).save(TARGET / "birch_bark.jpg", quality=90)


def smooth(low, high, value):
    t = min(1.0, max(0.0, (value - low) / (high - low)))
    return t * t * (3.0 - 2.0 * t)


def pine():
    rng = random.Random(2)
    card = Card()
    shoots = [((512, 1020), (512, 330))]
    for i in range(9):
        along = 0.15 + i / 11.0
        side = -1 if i % 2 else 1
        foot = (512, 1020 - 690 * along)
        reach = 330 * (1.0 - along * 0.45) * rng.uniform(0.8, 1.1)
        angle = math.radians(rng.uniform(35, 60))
        shoots.append((foot, (512 + side * reach * math.sin(angle), foot[1] - reach * math.cos(angle))))
    for layer, light in enumerate((0.45, 0.85, 1.3)):
        big = Image.new("RGBA", (SIZE * 2, SIZE * 2))
        pen = ImageDraw.Draw(big)
        for foot, tip in shoots:
            direction = math.atan2(tip[0] - foot[0], foot[1] - tip[1])
            if layer == 1:
                pen.line([(foot[0] * 2, foot[1] * 2), (tip[0] * 2, tip[1] * 2)], fill=(96, 66, 44, 255), width=13)
            length = math.dist(foot, tip)
            for _ in range(int(length * 0.62)):
                # Needles sit along the outer two thirds of each shoot.
                along = rng.uniform(0.32, 1.0)
                x = foot[0] + (tip[0] - foot[0]) * along
                y = foot[1] + (tip[1] - foot[1]) * along
                turn = direction + rng.choice((-1, 1)) * math.radians(rng.uniform(8, 75))
                needle = rng.uniform(70, 115)
                shade = light * rng.uniform(0.75, 1.15)
                color = (int(72 * shade), int(98 * shade), int(58 * shade), 255)
                bend = turn + rng.uniform(-0.15, 0.15)
                middle = (x + math.sin(turn) * needle * 0.5, y - math.cos(turn) * needle * 0.5)
                end = (middle[0] + math.sin(bend) * needle * 0.5, middle[1] - math.cos(bend) * needle * 0.5)
                pen.line([(p[0] * 2, p[1] * 2) for p in ((x, y), middle, end)], fill=color, width=5)
        card.image.alpha_composite(big.resize((SIZE, SIZE), Image.LANCZOS))
    card.save("pine_branch")


def birch():
    rng = random.Random(3)
    leaves = cutouts("LeafSet005")[1:]
    card = Card()
    twigs = []
    for i in range(11):
        foot = (512 + rng.uniform(-10, 10), 1000 - i * 62)
        angle = math.radians((-1 if i % 2 else 1) * rng.uniform(25, 60))
        reach = rng.uniform(330, 470) * (1.0 - i * 0.045)
        points = [foot]
        for step in range(1, 7):
            points.append((
                points[-1][0] + math.sin(angle) * reach / 6, points[-1][1] - math.cos(angle) * reach / 6
            ))
            angle *= 1.08
        twigs.append(points)
    twigs.append([(512, 1020 - i * 150) for i in range(7)])
    for light in (0.6, 0.85, 1.05):
        for points in twigs:
            card.line(points, 3.5, (74, 52, 42, 255))
            for point in points[1:]:
                for _ in range(1):
                    leaf = tint(rng.choice(leaves), light * rng.uniform(0.8, 1.15), 1.1, (1.12, 1.05, 0.6))
                    spot = (point[0] + rng.uniform(-28, 28), point[1] + rng.uniform(-28, 28))
                    place(card, leaf, spot, rng.uniform(-150, 150), rng.uniform(56, 84))
    card.save("birch_branch")


def blueberry():
    rng = random.Random(4)
    sprigs = cutouts("LeafSet002")
    card = Card()
    for light in (0.45, 0.7, 0.95):
        for i in range(13):
            lean = (i - 6) / 6.0 + rng.uniform(-0.12, 0.12)
            foot = (512 + lean * 260, 1015)
            height = rng.uniform(520, 900) * (1.0 - 0.35 * abs(lean))
            angle = lean * 34
            tip = (foot[0] + math.sin(math.radians(angle)) * height, foot[1] - math.cos(math.radians(angle)) * height)
            card.line([foot, tip], 5, (70, 62, 34, 255))
            for along in (0.4, 0.62, 0.8):
                x = foot[0] + (tip[0] - foot[0]) * along
                y = foot[1] + (tip[1] - foot[1]) * along
                leaf = tint(rng.choice(sprigs[:5]), light * rng.uniform(0.8, 1.1), 0.95, (0.85, 0.95, 0.7))
                place(card, leaf, (x, y), angle + rng.uniform(-45, 45), rng.uniform(210, 300))
    card.image = tint(card.image, 0.62, 0.85)
    card.save("blueberry")


def grass():
    rng = random.Random(5)
    blades = cutouts("Foliage001", 1500) + cutouts("Foliage006", 1500)
    # A few blades in the pictures lie curled up and would become far too wide.
    blades = [blade for blade in blades if blade.width < blade.height * 0.2]
    seeds = cutouts("Foliage002", 6000)
    for name, seed_heads in (("grass", 0), ("grass_tall", 7)):
        card = Card()
        for light in (0.5, 0.75, 1.0):
            for _ in range(34):
                lean = rng.uniform(-1, 1)
                dry = rng.random() < 0.22
                shift = (1.12, 0.98, 0.72) if dry else (1.0, 0.95, 0.8)
                blade = tint(rng.choice(blades), light * rng.uniform(0.8, 1.2), 0.75, shift)
                blade = blade.resize((max(10, int(blade.width * 0.45)), blade.height))
                place(card, blade, (512 + lean * 230, 1022), lean * 30 + rng.gauss(0, 7), rng.uniform(380, 800))
        for _ in range(seed_heads):
            lean = rng.uniform(-1, 1)
            head = tint(rng.choice(seeds), rng.uniform(0.85, 1.1), 0.9)
            place(card, head, (512 + lean * 200, 1022), lean * 20, rng.uniform(850, 990))
        card.save(name)


if __name__ == "__main__":
    with multiprocessing.Pool() as pool:
        for job in [pool.apply_async(make) for make in (spruce, pine, birch, birch_bark, blueberry, grass)]:
            job.get()
