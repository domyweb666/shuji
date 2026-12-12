#!/usr/bin/env python3
"""把成就貼紙（含白邊）縮成 App 用的大小，放進 Shuji/Assets.xcassets/Sticker-<成就 id>.imageset。

用法（在 repo 根目錄跑）：
    python -I docs/make_sticker_assets.py [邊長像素]

- 照豆鍵 docs/make_sticker_assets.py 改的。
- 來源：.uiux/成就貼紙-2026-12-13/正式/<id>-sticker.png（1024px、透明、含白邊），不改原檔。
- 預設縮成 480px。
- StickerArt.swift 用 UIImage(named: "Sticker-" + id) 找圖，沒有命名空間，
  所以 imageset 直接放在 Assets.xcassets 最上層，名字就是 Sticker-<id>。
- 每張一個 imageset，只放一份 universal，Contents.json 照 AppLogo.imageset 的寫法。
- id 清單要跟 Shuji/Core/ShujiAchievements.swift 的 all 一樣（腳本會讀那個檔對一次）。
"""
from __future__ import annotations

import json
import os
import re
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, ".uiux", "成就貼紙-2026-12-13", "正式")
DST = os.path.join(ROOT, "Shuji", "Assets.xcassets")
SWIFT = os.path.join(ROOT, "Shuji", "Core", "ShujiAchievements.swift")


def ids_from_swift() -> list[str]:
    with open(SWIFT, encoding="utf-8") as f:
        text = f.read()
    body = text.split("static let all", 1)[1].split("= [", 1)[1].split("\n    ]", 1)[0]
    return re.findall(r'\.init\(id: "([^"]+)"', body)


def write_json(path: str, data: dict) -> None:
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(data, ensure_ascii=False, indent=2) + "\n")


def main() -> None:
    size = int(sys.argv[1]) if len(sys.argv) > 1 else 480
    ids = ids_from_swift()
    if len(ids) != 16:
        sys.exit(f"[make_sticker_assets] ShujiAchievements.all 應該有 16 個，找到 {len(ids)} 個：{ids}")
    missing = [i for i in ids if not os.path.exists(os.path.join(SRC, f"{i}-sticker.png"))]
    if missing:
        sys.exit(f"[make_sticker_assets] 少了貼紙：{missing}")
    total = 0
    for i in ids:
        name = f"Sticker-{i}"
        folder = os.path.join(DST, f"{name}.imageset")
        os.makedirs(folder, exist_ok=True)
        image = Image.open(os.path.join(SRC, f"{i}-sticker.png")).convert("RGBA")
        image = image.resize((size, size), Image.LANCZOS)
        out = os.path.join(folder, f"{name}.png")
        image.save(out, format="PNG", optimize=True)
        write_json(
            os.path.join(folder, "Contents.json"),
            {"images": [{"filename": f"{name}.png", "idiom": "universal"}], "info": {"author": "xcode", "version": 1}},
        )
        total += os.path.getsize(out)
    print(f"[make_sticker_assets] {len(ids)} 張、{size}px、共 {total / 1048576:.2f} MB")


if __name__ == "__main__":
    main()
