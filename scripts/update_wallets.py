#!/usr/bin/env python3
"""Updates coins, tokens, nodes and services from https://github.com/Adamant-im/adamant-wallets

Usage: scripts/update_wallets.py [master|dev|<path to a local copy>]

Releases use `master`, which is the default. The script rewrites:

- AdamantWalletsKit/Sources/AdamantWalletsKit/JsonStore
- AdamantWalletsKit/Sources/AdamantWalletsKit/Wallets.xcassets
- NotificationServiceExtension/WalletImages
"""

import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPOSITORY = "https://github.com/Adamant-im/adamant-wallets.git"
PACKAGE = ROOT / "AdamantWalletsKit/Sources/AdamantWalletsKit"
STORE = PACKAGE / "JsonStore"
CATALOG = PACKAGE / "Wallets.xcassets"
NOTIFICATION_IMAGES = ROOT / "NotificationServiceExtension/WalletImages"

IMAGE_TYPES = ("wallet", "wallet_row", "notification")
CATALOG_INFO = {"author": "xcode", "version": 1}
SCALES = {"1x": "", "2x": "@2x", "3x": "@3x"}


def write_contents(folder: Path, data: dict) -> None:
    """Uses the format of Xcode, so that opening the catalog doesn't change files"""
    (folder / "Contents.json").write_text(json.dumps(data, indent=2, separators=(",", " : "), sort_keys=True) + "\n")


def recreate(folder: Path) -> None:
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)


def copy_info(assets: Path) -> None:
    recreate(STORE)
    for section in ("general", "blockchains"):
        for info in sorted((assets / section).rglob("*.json")):
            json.loads(info.read_text(encoding="utf-8"))
            target = STORE / info.relative_to(assets)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(info, target)


def make_image_set(images: Path, coin: str, image_type: str) -> None:
    name = f"{coin}_{image_type}"
    folder = CATALOG / f"{name}.imageset"
    folder.mkdir()
    contents = []

    for appearance in ("", "_dark"):
        for scale, suffix in SCALES.items():
            # Coins without a special image use the main one
            candidates = (images / f"{coin}_{t}{appearance}{suffix}.png" for t in (image_type, "wallet"))
            source = next((c for c in candidates if c.exists()), None)
            if source is None:
                continue

            filename = f"{name}{appearance}{suffix}.png"
            shutil.copyfile(source, folder / filename)
            image = {"filename": filename, "idiom": "universal", "scale": scale}
            if appearance:
                image["appearances"] = [{"appearance": "luminosity", "value": "dark"}]
            contents.append(image)

    write_contents(folder, {"images": contents, "info": CATALOG_INFO})


def copy_images(assets: Path) -> None:
    recreate(CATALOG)
    recreate(NOTIFICATION_IMAGES)
    write_contents(CATALOG, {"info": CATALOG_INFO})

    for images in sorted((assets / "general").glob("*/images")):
        coin = images.parent.name
        for image_type in IMAGE_TYPES:
            make_image_set(images, coin, image_type)

        content_image = images / f"{coin}_wallet@3x.png"
        if content_image.exists():
            shutil.copyfile(content_image, NOTIFICATION_IMAGES / f"{coin}_notificationContent.png")


def update(source: Path) -> None:
    assets = source / "assets"
    if not (assets / "general/adamant/info.json").exists():
        sys.exit(f"{assets} doesn't contain wallets")

    copy_info(assets)
    copy_images(assets)
    print(f"Updated {len(list((STORE / 'general').iterdir()))} coins and tokens")


def main() -> None:
    source = sys.argv[1] if len(sys.argv) > 1 else "master"

    if source not in ("master", "dev"):
        update(Path(source))
        return

    with tempfile.TemporaryDirectory() as folder:
        subprocess.run(["git", "clone", "--quiet", "--depth", "1", "--branch", source, REPOSITORY, folder], check=True)
        update(Path(folder))


if __name__ == "__main__":
    main()
