"""Render the App Store images of FliBuddy from the raw simulator screenshots.

Each image in `scenes.py` becomes an HTML page (`style.css`, the raw
screenshot in a device frame drawn in CSS, the caption), which headless
Google Chrome screenshots at the canvas size in CSS pixels times the device
scale factor, so the PNG has the exact App Store size: iPhone 6.9"
1320x2868, iPad 13" 2064x2752. The Apple Watch images are the raw
captures. Every output is flattened to RGB (no alpha) with an sRGB profile
and checked for its size. `preview.html` shows the set at thumbnail and
full size with the captions.

Run from tools/: `uv run python -m store_art` (`--capture` takes the raw
screenshots first with `store_shots.sh`).
"""

import argparse
import html
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageCms

from store_art.scenes import SCENES, WATCH, Callout, Scene

REPO = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
SHOTS = REPO / "host" / "Apple" / ".build" / "store-shots"
OUT = REPO / "host" / "Apple" / ".build" / "store-art"
CHROME = Path("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")

# Canvas size in CSS pixels, device scale factor and layout, per canvas.
CANVASES = {
    "iphone": {
        "w": 440, "h": 956, "scale": 3, "margin": 26, "top": 54, "h1": 40, "h1-width": 350, "sub": 16, "gap": 12,
        "phone": 312, "watch": 250, "bottom": 40,
    },
    "ipad": {
        "w": 1032, "h": 1376, "scale": 2, "margin": 64, "top": 74, "h1": 60, "h1-width": 904, "sub": 25, "gap": 14,
        "pad": 744, "bottom": 50,
    },
}
WATCH_SIZE = (416, 496)

# iPhone side buttons: side, top and height as fractions of the device.
PHONE_BUTTONS = [
    ("left", 0.175, 0.04),  # Action button
    ("left", 0.25, 0.07),  # volume up
    ("left", 0.335, 0.07),  # volume down
    ("right", 0.27, 0.105),  # side button
    ("right", 0.575, 0.055),  # Camera Control
]


def canvas_size(canvas: str) -> tuple[int, int]:
    c = CANVASES[canvas]
    return c["w"] * c["scale"], c["h"] * c["scale"]


def coil_svg(width: int, height: int, centre: tuple[float, float]) -> str:
    """The icon's coil: evenly spaced rings around `centre`."""
    cx, cy = centre[0] * width, centre[1] * height
    step = width * 0.085
    stroke = width * 0.003
    rings = "".join(
        f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{width * 0.12 + i * step:.1f}" stroke-width="{stroke:.2f}"/>'
        for i in range(22)
    )
    glow = width * 1.25
    return (
        f'<svg class="coil" viewBox="0 0 {width} {height}" aria-hidden="true">{rings}</svg>'
        f'<div class="glow" style="width:{glow:.0f}px;height:{glow:.0f}px;'
        f'left:{cx - glow / 2:.0f}px;top:{cy - glow / 2:.0f}px"></div>'
    )


def phone_html(src: str, c: dict) -> str:
    buttons = "".join(
        f'<span class="button {side}" style="top:{top * 100:.1f}%;height:{height * 100:.1f}%"></span>'
        for side, top, height in PHONE_BUTTONS
    )
    return (
        f'<div class="device phone" style="--s:{c["phone"]}px;bottom:{c["bottom"]}px">{buttons}'
        f'<div class="bezel"><div class="screen"><img src="{src}" alt="">'
        '<div class="island"></div></div></div></div>'
    )


def pad_html(src: str, c: dict, grabber: str) -> str:
    return (
        f'<div class="device pad" style="--s:{c["pad"]}px;bottom:{c["bottom"]}px">'
        f'<div class="bezel"><div class="screen"><img src="{src}" alt="">'
        f'<span class="grabber" style="background:{grabber}"></span></div>'
        '<span class="camera"></span></div></div>'
    )


def watch_html(src: str, c: dict) -> str:
    s = c["watch"]
    case_height = s * 496 / 416 + 2 * s * (0.075 + 0.05)
    top = c["h"] * 0.6 - case_height / 2
    return (
        f'<div class="device watch" style="--s:{s}px;top:{top:.0f}px">'
        '<div class="band top"></div><div class="band bottom"></div>'
        '<span class="crown"></span><span class="side"></span>'
        f'<div class="case"><div class="bezel"><div class="screen"><img src="{src}" alt="">'
        "</div></div></div></div>"
    )


def callout_html(callout: Callout, src: str, shot_size: tuple[int, int], c: dict) -> str:
    x, y, w, h = callout.crop
    k = callout.width / w
    left = callout.centre_x * c["w"] - callout.width / 2
    return (
        f'<div class="callout" style="left:{left:.1f}px;top:{callout.top:.1f}px;'
        f'width:{callout.width:.1f}px;height:{h * k:.1f}px;--callout-radius:{callout.radius * k:.1f}px">'
        f'<img src="{src}" alt="" style="width:{shot_size[0] * k:.1f}px;height:{shot_size[1] * k:.1f}px;'
        f'left:{-x * k:.1f}px;top:{-y * k:.1f}px"></div>'
    )


def page(scene: Scene, shot: Path) -> str:
    c = CANVASES[scene.canvas]
    src = shot.as_uri()
    with Image.open(shot) as im:
        size = im.size
        # The screen's own background, sampled clear of the corner grabber.
        grabber = "rgb({},{},{})".format(*im.convert("RGB").getpixel((size[0] - 150, size[1] - 150)))
    if scene.device == "pad":
        device = pad_html(src, c, grabber)
    else:
        device = {"phone": phone_html, "watch": watch_html}[scene.device](src, c)
    if scene.callout:
        device += callout_html(scene.callout, src, size, c)
    style = (
        f"--canvas-w:{c['w']}px;--canvas-h:{c['h']}px;--margin:{c['margin']}px;--top:{c['top']}px;"
        f"--h1:{c['h1']}px;--h1-width:{c['h1-width']}px;--sub:{c['sub']}px;--gap:{c['gap']}px;"
        f"--coil-x:{scene.coil[0] * 100:.0f}%;--coil-y:{scene.coil[1] * 100:.0f}%"
    )
    theme = "dark" if scene.dark else "light"
    return (
        '<!doctype html><html lang="en"><head><meta charset="utf-8">'
        f'<link rel="stylesheet" href="{(HERE / "style.css").as_uri()}"></head>'
        f'<body class="{theme}" style="{style}">{coil_svg(c["w"], c["h"], scene.coil)}'
        f"<header><h1>{html.escape(scene.headline)}</h1><p>{html.escape(scene.subhead)}</p></header>"
        f"{device}</body></html>"
    )


def screenshot(page_path: Path, png: Path, canvas: str, profile: Path) -> None:
    c = CANVASES[canvas]
    subprocess.run(
        [
            str(CHROME), "--headless", "--disable-gpu", "--hide-scrollbars", "--force-color-profile=srgb",
            f"--force-device-scale-factor={c['scale']}", f"--window-size={c['w']},{c['h']}",
            f"--user-data-dir={profile}", "--no-first-run", "--no-default-browser-check", "--disable-extensions",
            "--allow-file-access-from-files", f"--screenshot={png}", page_path.as_uri(),
        ],
        check=True,
        capture_output=True,
        timeout=120,
    )


def flatten(src: Path, dst: Path, size: tuple[int, int]) -> None:
    """Save `src` as an RGB PNG with an sRGB profile; fail unless it is `size`."""
    with Image.open(src) as im:
        if im.size != size:
            raise SystemExit(f"{src}: {im.size[0]}x{im.size[1]}, expected {size[0]}x{size[1]}")
        rgb = im.convert("RGB")
    srgb = ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes()
    rgb.save(dst, icc_profile=srgb)
    with Image.open(dst) as check:
        if check.mode != "RGB" or check.size != size:
            raise SystemExit(f"{dst}: {check.mode} {check.size}, expected RGB {size}")


def preview(out: Path, scenes: list[Scene], watch: list[tuple[str, str]]) -> Path:
    def figure(name: str, caption: str) -> str:
        return (
            f'<figure><img src="{name}.png" alt="{html.escape(caption or name)}">'
            f"<figcaption><b>{html.escape(name)}</b>{caption}</figcaption></figure>"
        )

    def section(title: str, names: list[tuple[str, str]], kind: str) -> str:
        cells = "".join(figure(n, cap) for n, cap in names)
        return (
            f"<section><h2>{title}</h2>"
            f'<h3>App Store thumbnail size</h3><div class="row thumb {kind}">{cells}</div>'
            f'<h3>Full size (1 image pixel = 1 screen pixel)</h3><div class="row full {kind}">{cells}</div>'
            "</section>"
        )

    def captioned(scene: Scene) -> tuple[str, str]:
        return scene.name, f"<br>{html.escape(scene.headline)}<br><i>{html.escape(scene.subhead)}</i>"

    iphone = [captioned(s) for s in scenes if s.canvas == "iphone"]
    ipad = [captioned(s) for s in scenes if s.canvas == "ipad"]
    body = (
        section('iPhone 6.9" (1320x2868)', iphone, "iphone")
        + section('iPad 13" (2064x2752)', ipad, "ipad")
        + section("Apple Watch (416x496, no captions)", [(n, "") for n, _ in watch], "watch")
    )
    path = out / "preview.html"
    path.write_text(PREVIEW.replace("$body", body), encoding="utf-8")
    return path


PREVIEW = """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>FliBuddy store art</title>
<style>
:root { color-scheme: light dark; --bg: #f5f6f8; --fg: #15171a; --muted: #5b6672; }
@media (prefers-color-scheme: dark) { :root { --bg: #151618; --fg: #f2f3f5; --muted: #a3adb8; } }
body { margin: 0; padding: 24px 32px 64px; background: var(--bg); color: var(--fg);
  font: 14px/1.4 -apple-system, system-ui, sans-serif; }
h1 { font-size: 22px; margin: 0 0 8px; }
h2 { font-size: 18px; margin: 40px 0 4px; }
h3 { font-size: 13px; font-weight: 600; color: var(--muted); margin: 18px 0 8px; }
.row { display: flex; gap: 16px; overflow-x: auto; padding-bottom: 12px; align-items: flex-start; }
figure { margin: 0; flex: none; }
figure img { display: block; border-radius: 10px; box-shadow: 0 1px 3px rgba(0,0,0,.18); }
figcaption { font-size: 12px; color: var(--muted); margin-top: 6px; max-width: 260px; }
figcaption b { color: var(--fg); font-weight: 600; }
.thumb.iphone img { width: 118px; }
.thumb.ipad img { width: 150px; }
.thumb.watch img { width: 90px; border-radius: 22px; }
.full img { width: auto; }
.full.watch img { border-radius: 60px; }
.full figcaption { max-width: none; }
</style></head>
<body><h1>FliBuddy App Store images</h1>
<p>Generated by <code>tools/store_art</code>. Thumbnail widths follow the App Store search results
(about 118 pt for iPhone).</p>
$body
<script>
for (const img of document.querySelectorAll('.full img')) {
  const fit = () => { img.style.width = img.naturalWidth / devicePixelRatio + 'px'; };
  img.complete ? fit() : img.addEventListener('load', fit);
}
</script>
</body></html>
"""


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="store_art", description=__doc__.split("\n\n")[0])
    parser.add_argument("--capture", action="store_true", help="take the raw screenshots first (store_shots.sh)")
    parser.add_argument("--shots", type=Path, default=SHOTS, help=f"raw screenshots (default {SHOTS})")
    parser.add_argument("--out", type=Path, default=OUT, help=f"output directory (default {OUT})")
    parser.add_argument("--only", nargs="*", default=None, help="render only these image names")
    args = parser.parse_args(argv)

    if args.capture:
        subprocess.run([str(REPO / "tools" / "store_shots.sh"), str(args.shots)], check=True)
    if not CHROME.exists():
        raise SystemExit(f"{CHROME} not found")
    scenes = [s for s in SCENES if args.only is None or s.name in args.only]
    watch = [w for w in WATCH if args.only is None or w[0] in args.only]
    needed = {s.shot for s in scenes} | {shot for _, shot in watch}
    missing = sorted(name for name in needed if not (args.shots / name).exists())
    if missing:
        raise SystemExit(f"missing in {args.shots}: {', '.join(missing)}; run tools/store_shots.sh or --capture")

    args.out.mkdir(parents=True, exist_ok=True)
    pages = args.out / "pages"
    pages.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="store-art-") as tmp:
        profile = Path(tmp) / "chrome"
        for scene in scenes:
            page_path = pages / f"{scene.name}.html"
            page_path.write_text(page(scene, (args.shots / scene.shot).resolve()), encoding="utf-8")
            raw = Path(tmp) / f"{scene.name}.png"
            screenshot(page_path, raw, scene.canvas, profile)
            flatten(raw, args.out / f"{scene.name}.png", canvas_size(scene.canvas))
            print(args.out / f"{scene.name}.png")
        for name, shot in watch:
            flatten(args.shots / shot, args.out / f"{name}.png", WATCH_SIZE)
            print(args.out / f"{name}.png")
    if args.only is None:
        print(preview(args.out, SCENES, WATCH))
    return 0


if __name__ == "__main__":
    sys.exit(main())
