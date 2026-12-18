"""Adds the memory motives listed in memory_gallery.json to the Godot app: downloads the
originals from the OST gallery (cached in tools/.cache/memory), optionally crops tiny
objects, scales them to card size and upserts their entries (by id) into
godot/assets/data/memory/motives.json. Hand-made entries in motives.json are kept.

Output: godot/assets/memory/images/<id>.jpg

    uv run memory/build_memory.py
"""

import json
import urllib.request
from pathlib import Path

from PIL import Image, ImageOps

TOOLS = Path(__file__).resolve().parents[1]
REPO = TOOLS.parent
GALLERY = Path(__file__).with_name("memory_gallery.json")
CACHE = TOOLS / ".cache/memory"
OUT_IMG = REPO / "godot/assets/memory/images"
MOTIVES = REPO / "godot/assets/data/memory/motives.json"
CARD_PX = 640   # longest side; cards are at most 560 px wide
CREDIT = "OST, Universität Potsdam"


def original(entry: dict) -> Image.Image:
    CACHE.mkdir(parents=True, exist_ok=True)
    path = CACHE / f"{entry['id']}{Path(entry['url']).suffix}"
    if not path.exists():
        req = urllib.request.Request(entry["url"], headers={"User-Agent": "ost-arcade-tools"})
        with urllib.request.urlopen(req, timeout=300) as r:
            if not r.headers.get("Content-Type", "").startswith("image/"):
                raise RuntimeError(f"not an image: {entry['url']}")
            path.write_bytes(r.read())
    return ImageOps.exif_transpose(Image.open(path)).convert("RGB")


def crop(im: Image.Image, spec: list) -> Image.Image:
    cx, cy, f = spec
    w, h = im.size
    cw, ch = w * f, h * f
    left = min(max(cx * w - cw / 2, 0), w - cw)
    top = min(max(cy * h - ch / 2, 0), h - ch)
    return im.crop((round(left), round(top), round(left + cw), round(top + ch)))


def dump(motives: list) -> str:
    """Same compact layout as the hand-written file: three lines per motive."""
    def j(v) -> str:
        return json.dumps(v, ensure_ascii=False)
    rows = []
    for m in motives:
        rows.append(f'  {{"id": {j(m["id"])}, "texture": {j(m["texture"])},\n'
                    f'   "name": {j(m["name"])}, "level": {m["level"]},\n'
                    f'   "credit": {j(m["credit"])}}}')
    return '{\n "motives": [\n' + ",\n".join(rows) + "\n ]\n}\n"


def main() -> None:
    Image.MAX_IMAGE_PIXELS = None  # the original astro images are huge
    OUT_IMG.mkdir(parents=True, exist_ok=True)
    data = json.loads(MOTIVES.read_text())
    by_id = {m["id"]: i for i, m in enumerate(data["motives"])}
    for entry in json.loads(GALLERY.read_text())["motives"]:
        im = original(entry)
        w, h = im.size
        if entry.get("crop"):
            im = crop(im, entry["crop"])
        im.thumbnail((CARD_PX, CARD_PX), Image.Resampling.LANCZOS)
        im.save(OUT_IMG / f"{entry['id']}.jpg", "JPEG", quality=88, optimize=True)
        motive = {
            "id": entry["id"],
            "texture": f"res://assets/memory/images/{entry['id']}.jpg",
            "name": entry["name"],
            "level": entry["level"],
            "credit": entry.get("credit", CREDIT),
        }
        if entry["id"] in by_id:
            data["motives"][by_id[entry["id"]]] = motive
        else:
            by_id[entry["id"]] = len(data["motives"])
            data["motives"].append(motive)
        print(f"{entry['id']}: {w}x{h} -> {im.size[0]}x{im.size[1]}")
    MOTIVES.write_text(dump(data["motives"]))
    print(len(data["motives"]), "motives")


if __name__ == "__main__":
    main()
