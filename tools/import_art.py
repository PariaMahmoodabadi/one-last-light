"""Builds the runtime art in assets/art/ from the designer's archives.

Usage: python -I tools/import_art.py <extracted main archive> <extracted additional archive>

The main archive's root is the folder holding Game-Page.png; the additional one holds
HUrricane01.png and Oxygen-Tank.png. Every designer PNG is a 1920 x 1080 canvas (the game runs at
1152 x 648, the same 16:9 at 0.6). This script crops each element to its visible pixels (plus a
2 px margin for the anti-aliased edge), keeps the source resolution so the art stays sharp in a
maximised window, and records where each element sat on the 1920 canvas and,
for rocks, where the solid stone is and how big it is, so the game can match art to collision
(art_source/metrics.json; GameArt in scripts/game_art.gd holds the numbers the game uses).
The originals are copied to art_source/ (ignored by Godot, never exported).
The Aribau Rounded trial font is deliberately not copied: its licence does not allow shipping it.
"""
import json
import os
import shutil
import sys
from collections import deque

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "art")
PAD = 2
metrics = {}


def load(path):
    return Image.open(path).convert("RGBA")


def visible_box(image, threshold=8):
    alpha = image.getchannel("A").point(lambda v: 255 if v > threshold else 0)
    return alpha.getbbox()


def save_crop(image, box, rel, key, extra=None):
    left, top, right, bottom = box
    left, top = max(left - PAD, 0), max(top - PAD, 0)
    right, bottom = min(right + PAD, image.width), min(bottom + PAD, image.height)
    crop = image.crop((left, top, right, bottom))
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    crop.save(path, optimize=True)
    entry = {"path": "res://assets/art/" + rel.replace("\\", "/"), "canvas_pos": [left, top], "size": [crop.width, crop.height]}
    if extra:
        entry.update(extra)
    metrics[key] = entry
    return crop, (left, top)


def crop_visible(src, rel, key, extra=None):
    image = load(src)
    return save_crop(image, visible_box(image), rel, key, extra)


def largest_component(mask):
    """The biggest 4-connected blob of True pixels (the solid rock, without its ripple lines)."""
    h, w = mask.shape
    seen = np.zeros_like(mask, dtype=bool)
    best = []
    for y in range(h):
        for x in range(w):
            if mask[y, x] and not seen[y, x]:
                blob, queue = [], deque([(y, x)])
                seen[y, x] = True
                while queue:
                    cy, cx = queue.popleft()
                    blob.append((cy, cx))
                    for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                        if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True
                            queue.append((ny, nx))
                if len(blob) > len(best):
                    best = blob
    return best


def unblend_icon(header, box, fill):
    """Lifts an icon off the header's flat translucent fill: icon over fill -> icon alone."""
    region = np.array(header.crop(box)).astype(float) / 255.0
    fc, fa = np.array(fill[:3]) / 255.0, fill[3] / 255.0
    a = region[:, :, 3]
    ai = np.clip((a - fa) / (1.0 - fa), 0.0, 1.0)
    out = np.zeros_like(region)
    safe = ai > 0.004
    premult = region[:, :, :3] * a[:, :, None] - (fa * (1.0 - ai))[:, :, None] * fc
    out[:, :, :3][safe] = np.clip(premult[safe] / ai[safe][:, None], 0.0, 1.0)
    out[:, :, 3] = ai
    icon = Image.fromarray((out * 255.0 + 0.5).astype(np.uint8), "RGBA")
    return icon


def main():
    src, extra_src = sys.argv[1], sys.argv[2]
    assets = os.path.join(src, "Assets")
    game = os.path.join(assets, "Game-Page")
    if os.path.isdir(OUT):
        for dirpath, _dirs, files in os.walk(OUT):
            for name in files:
                if name.endswith(".png"):
                    os.remove(os.path.join(dirpath, name))

    # World: the dark frame colour, the ocean, the harbor pier.
    bg = np.array(load(os.path.join(game, "Core Shell", "Background.png")))
    metrics["background_color"] = [int(v) for v in bg[540, 960][:3]]
    crop_visible(os.path.join(game, "Core Shell", "Workspace.png"), "world/workspace.png", "workspace")
    pier = load(os.path.join(game, "Core Shell", "Pier.png"))
    pier_box = visible_box(pier)
    arr = np.array(pier)
    # The pier image holds two things: the dashed delivery ring and the wooden dock right of it.
    # The dock's first column is the leftmost one with an opaque, brown, wide run of pixels.
    dock_left = None
    for x in range(pier_box[0], pier_box[2]):
        column = arr[pier_box[1]:pier_box[3], x]
        solid = (column[:, 3] > 200) & (column[:, 0] > column[:, 2] + 20)
        if solid.sum() > 6:
            dock_left = x
            break
    ring = pier.copy()
    ring_arr = np.array(ring)
    ring_arr[:, dock_left - 1:, 3] = 0
    ring = Image.fromarray(ring_arr, "RGBA")
    ring_box = visible_box(ring)
    save_crop(ring, ring_box, "world/harbor_ring.png", "harbor_ring",
              # The dock hides the ring's right edge, so the centre comes from the top, bottom and left.
              {"center": [ring_box[0] + (ring_box[3] - ring_box[1]) / 2.0, (ring_box[1] + ring_box[3]) / 2.0],
               "radius": (ring_box[3] - ring_box[1]) / 2.0})
    dock_arr = np.array(pier)
    dock_arr[:, :dock_left - 1, 3] = 0
    dock = Image.fromarray(dock_arr, "RGBA")
    save_crop(dock, visible_box(dock), "world/pier_dock.png", "pier_dock")
    status = load(os.path.join(game, "Level-Status.png"))
    status_arr = np.array(status)
    text = status_arr[status_arr[:, :, 3] > 200]
    metrics["level_status_color"] = [int(v) for v in np.median(text[:, :3], axis=0)]
    # The "LEVEL 01" plate is baked text: the pier draws the live level number in its colour instead.
    metrics["level_status"] = {"canvas_rect": list(visible_box(status))}

    # Lighthouse island, tower and the three beams.
    island_crop, island_pos = crop_visible(os.path.join(game, "Lighthouse island", "island.png"), "world/island.png", "island")
    crop_visible(os.path.join(game, "Lighthouse island", "lighthouse.png"), "world/lighthouse_tower.png", "lighthouse_tower")
    for index, name in enumerate(["Light--01.png", "Light-02.png", "Light-03.png"]):
        image = load(os.path.join(game, "LIghts", name))
        box = visible_box(image, 0)
        apex = [box[0], (box[1] + box[3]) / 2.0]
        half_angle = float(np.arctan2((box[3] - box[1]) / 2.0, box[2] - box[0]))
        save_crop(image, box, "world/beam_%d.png" % (index + 1), "beam_%d" % (index + 1),
                  {"apex": apex, "length": box[2] - box[0], "half_angle": half_angle})

    # Boats: one illustration per seat count, and the Rescue Dinghy.
    for seats in (1, 2, 3):
        crop_visible(os.path.join(game, "Boats", "%d-Seat-Boat.png" % seats), "boats/boat_%d_seats.png" % seats, "boat_%d" % seats)
    crop_visible(os.path.join(game, "Boats", "Little-Boat.png"), "boats/dinghy.png", "dinghy")

    # Rocks: the solid stone's centre and equivalent radius (the faint ripples are left out).
    rock_names = ["Rock-01.png", "Rock-02.png", "Rpck-03.png", "Rock-04.png", "Rock-05.png", "Rock-06.png", "Rock-07.png", "Rock-08.png"]
    for index, name in enumerate(rock_names):
        image = load(os.path.join(game, "Rocks", name))
        crop, origin = save_crop(image, visible_box(image), "rocks/rock_%02d.png" % (index + 1), "rock_%d" % (index + 1))
        pixels = np.array(crop).astype(int)
        grey = (pixels[:, :, 3] > 200) & (np.abs(pixels[:, :, 0] - pixels[:, :, 2]) < 40)
        blob = largest_component(grey)
        ys = np.array([p[0] for p in blob]); xs = np.array([p[1] for p in blob])
        metrics["rock_%d" % (index + 1)].update({
            "body_center": [float(xs.mean()) + 0.5, float(ys.mean()) + 0.5],
            "body_radius": float(np.sqrt(len(blob) / np.pi)),
            "body_extent": [int(xs.max() - xs.min() + 1), int(ys.max() - ys.min() + 1)],
            "source": name})

    # Survivors.
    crop_visible(os.path.join(game, "Drowning Person", "Drowning-Person.png"), "survivors/drowning_person.png", "drowning_person")
    crop_visible(os.path.join(game, "Drowning Person", "Air-bar.png"), "survivors/air_bar.png", "air_bar")

    # HUD: hearts, seat people, the progress bar, and the three icons painted into the header.
    header_dir = os.path.join(game, "Header")
    for name, rel, key in [("Heart.png", "hud/heart.png", "heart"), ("Empty-Heart.png", "hud/heart_empty.png", "heart_empty"),
                           ("Picked-up-Person.png", "hud/person_picked_up.png", "person_picked_up"),
                           ("Availeble-Person.png", "hud/person_available.png", "person_available"),
                           ("Picked-up-Bar.png", "hud/progress_bar.png", "progress_bar")]:
        crop_visible(os.path.join(header_dir, name), rel, key)
    header = load(os.path.join(header_dir, "Header.png"))
    hbox = visible_box(header)
    harr = np.array(header).astype(int)
    fill = [int(v) for v in harr[(hbox[1] + hbox[3]) // 2, 600]]
    border = [int(v) for v in harr[hbox[1], 600]]
    metrics["header"] = {"canvas_rect": list(hbox), "fill": fill, "border": border}
    differs = (np.abs(harr - np.array(fill)).sum(axis=2) > 24)
    differs[:hbox[1] + 18, :] = False
    differs[hbox[3] - 18:, :] = False
    differs[:, :hbox[0] + 18] = False
    differs[:, hbox[2] - 18:] = False
    columns = np.where(differs.any(axis=0))[0]
    groups, start = [], columns[0]
    for a, b in zip(columns, columns[1:]):
        if b - a > 20:
            groups.append((start, a)); start = b
    groups.append((start, columns[-1]))
    for (x0, x1), key in zip(groups, ["header_boat", "header_person", "header_lighthouse"]):
        rows = np.where(differs[:, x0:x1 + 1].any(axis=1))[0]
        box = (int(x0) - PAD, int(rows[0]) - PAD, int(x1) + 1 + PAD, int(rows[-1]) + 1 + PAD)
        icon = unblend_icon(header, box, fill)
        rel = "hud/%s.png" % key.replace("header_", "icon_")
        icon.save(os.path.join(OUT, rel), optimize=True)
        metrics[key] = {"path": "res://assets/art/" + rel, "canvas_pos": [box[0], box[1]], "size": [icon.width, icon.height]}

    # Menus: stars and the button template.
    for name, rel, key in [("Level-page/Star.png", "ui/star.png", "star"), ("Level-page/Empty-Star.png", "ui/star_empty.png", "star_empty"),
                           ("Level-Complete-Page/Big-Star.png", "ui/star_big.png", "star_big"),
                           ("Level-Complete-Page/Big-Empty-Star.png", "ui/star_big_empty.png", "star_big_empty")]:
        crop_visible(os.path.join(assets, name), rel, key)
    crop_visible(os.path.join(assets, "Botton-Template.png"), "ui/button.png", "button")

    # Additional archive: the Oxygen Boost tank, and the whirlpool art kept for Phase 2.
    crop_visible(os.path.join(extra_src, "Oxygen-Tank.png"), "ui/oxygen_tank.png", "oxygen_tank")
    crop_visible(os.path.join(extra_src, "HUrricane01.png"), "hazards/whirlpool_01.png", "whirlpool_1")
    crop_visible(os.path.join(extra_src, "HUrricane02.png"), "hazards/whirlpool_02.png", "whirlpool_2")

    # Originals, for reference and visual comparisons. Godot ignores the folder (.gdignore).
    keep = os.path.join(ROOT, "art_source")
    for base, target in ((src, "main"), (extra_src, "additional")):
        for dirpath, _dirs, files in os.walk(base):
            for name in files:
                if name.lower().endswith(".png"):
                    rel = os.path.relpath(os.path.join(dirpath, name), base)
                    dest = os.path.join(keep, target, rel)
                    os.makedirs(os.path.dirname(dest), exist_ok=True)
                    shutil.copy2(os.path.join(dirpath, name), dest)
    open(os.path.join(keep, ".gdignore"), "w").close()

    with open(os.path.join(keep, "metrics.json"), "w") as handle:
        json.dump(metrics, handle, indent=1)
    print(json.dumps(metrics, indent=1))


if __name__ == "__main__":
    main()
