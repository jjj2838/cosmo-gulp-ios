#!/usr/bin/env python3
"""Resize approved Cosmo Gulp art into an Xcode asset catalog at sensible @3x sizes."""

from __future__ import annotations

import json
import shutil
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "Assets-src"
CATALOG = ROOT / "CosmoGulp" / "Assets.xcassets"


def ensure_dir(path: Path) -> None:
    path.mkdir(parents=True, exist_ok=True)


def write_json(path: Path, payload: dict) -> None:
    path.write_text(json.dumps(payload, indent=2) + "\n")


def catalog_root() -> None:
    ensure_dir(CATALOG)
    write_json(
        CATALOG / "Contents.json",
        {"info": {"author": "xcode", "version": 1}},
    )


def imageset(name: str, image: Image.Image, filename: str | None = None) -> None:
    folder = CATALOG / f"{name}.imageset"
    if folder.exists():
        shutil.rmtree(folder)
    ensure_dir(folder)
    file_name = filename or f"{name}.png"
    out = folder / file_name
    image.save(out, format="PNG", optimize=True, compress_level=9)
    write_json(
        folder / "Contents.json",
        {
            "images": [
                {"filename": file_name, "idiom": "universal", "scale": "3x"},
            ],
            "info": {"author": "xcode", "version": 1},
        },
    )


def fit(image: Image.Image, max_w: int, max_h: int) -> Image.Image:
    image = image.convert("RGBA") if image.mode != "RGB" else image.convert("RGB")
    w, h = image.size
    scale = min(max_w / w, max_h / h, 1.0)
    if scale < 0.999:
        image = image.resize((max(1, int(w * scale)), max(1, int(h * scale))), Image.Resampling.LANCZOS)
    return image


def resize_exact(image: Image.Image, size: tuple[int, int], keep_alpha: bool) -> Image.Image:
    mode = "RGBA" if keep_alpha or image.mode == "RGBA" else "RGB"
    return image.convert(mode).resize(size, Image.Resampling.LANCZOS)


def prepare_app_icon() -> None:
    folder = CATALOG / "AppIcon.appiconset"
    if folder.exists():
        shutil.rmtree(folder)
    ensure_dir(folder)
    icon = Image.open(SRC / "app_icon_1024.png").convert("RGB")
    icon.save(folder / "AppIcon.png", format="PNG", optimize=True, compress_level=9)
    write_json(
        folder / "Contents.json",
        {
            "images": [
                {
                    "filename": "AppIcon.png",
                    "idiom": "universal",
                    "platform": "ios",
                    "size": "1024x1024",
                }
            ],
            "info": {"author": "xcode", "version": 1},
        },
    )


def prepare_accent() -> None:
    folder = CATALOG / "AccentColor.colorset"
    ensure_dir(folder)
    write_json(
        folder / "Contents.json",
        {
            "colors": [
                {
                    "color": {
                        "color-space": "srgb",
                        "components": {
                            "alpha": "1.000",
                            "blue": "0.910",
                            "green": "0.275",
                            "red": "0.620",
                        },
                    },
                    "idiom": "universal",
                }
            ],
            "info": {"author": "xcode", "version": 1},
        },
    )


def prepare_launch_color() -> None:
    folder = CATALOG / "LaunchBackground.colorset"
    ensure_dir(folder)
    write_json(
        folder / "Contents.json",
        {
            "colors": [
                {
                    "color": {
                        "color-space": "srgb",
                        "components": {
                            "alpha": "1.000",
                            "blue": "0.420",
                            "green": "0.180",
                            "red": "0.280",
                        },
                    },
                    "idiom": "universal",
                }
            ],
            "info": {"author": "xcode", "version": 1},
        },
    )


def main() -> None:
    catalog_root()
    prepare_app_icon()
    prepare_accent()
    prepare_launch_color()

    # Tall scrolling maps and one-screen menu plates.
    for src in sorted((SRC / "backgrounds").glob("*.png")):
        im = Image.open(src)
        if src.stem.endswith("_screen"):
            out = resize_exact(im, (780, 1387), keep_alpha=False)
        else:
            w = 780
            h = max(1, int(im.height * (w / im.width)))
            out = resize_exact(im, (w, h), keep_alpha=False)
        imageset(src.stem, out)

    for src in sorted((SRC / "toys").glob("*.png")):
        imageset(src.stem, fit(Image.open(src), 288, 288))

    for src in sorted((SRC / "characters").glob("*.png")):
        if src.stem == "order_card_blank":
            imageset(src.stem, fit(Image.open(src), 520, 340))
        else:
            imageset(src.stem, fit(Image.open(src), 420, 640))

    for src in sorted((SRC / "hole").glob("*.png")):
        imageset(src.stem, fit(Image.open(src), 512, 512))

    for src in sorted((SRC / "icons").glob("*.png")):
        imageset(src.stem, fit(Image.open(src), 160, 160))

    imageset("logo_cosmo_gulp", fit(Image.open(SRC / "logo" / "logo_cosmo_gulp.png"), 980, 320))

    ui_limits = {
        "ui_button_magnet": (220, 220),
        "ui_button_magnet_blank": (220, 220),
        "ui_button_order_up": (420, 250),
        "ui_button_pause": (160, 168),
        "ui_button_primary_blank": (420, 250),
        "ui_coin_pill": (360, 132),
        "ui_coin_pill_sample": (360, 132),
        "ui_combo_popup": (520, 390),
        "ui_panel_level_complete": (520, 352),
        "ui_panel_level_complete_decorated": (560, 378),
        "ui_progress_bar": (420, 108),
        "ui_star_empty": (96, 96),
        "ui_star_filled": (96, 96),
        "ui_star_meter": (220, 128),
        "ui_timer_pill": (300, 128),
        "ui_timer_pill_sample": (300, 128),
    }
    for src in sorted((SRC / "ui").glob("*.png")):
        limit = ui_limits.get(src.stem, (400, 400))
        imageset(src.stem, fit(Image.open(src), *limit))

    total = sum(p.stat().st_size for p in CATALOG.rglob("*.png"))
    print(f"Wrote asset catalog to {CATALOG} ({total / 1024 / 1024:.1f} MB of PNGs)")


if __name__ == "__main__":
    main()
