"""The App Store images: which raw screenshot, the caption, the look.

The raw screenshots come from `tools/store_shots.sh` (file names below).
The output file names sort in App Store order. Headlines are 2 to 5 words,
sentence case; a subhead is one line. Nothing here may claim what the app
does not do: the Flipper reads the tag, the app looks it up in the owner's
Bambuddy and saves what the owner types in from a scale.
"""

from dataclasses import dataclass


@dataclass(frozen=True)
class Callout:
    """A part of the screenshot, enlarged over the device.

    `crop` is (x, y, width, height) in screenshot pixels, a card of the
    screen with corners of `radius` screenshot pixels; `width` is the
    callout's width in canvas CSS pixels and `top` its top edge; it is
    centred on `centre_x` (a fraction of the canvas width). The crops
    follow the iPad layout at the default text size: check them when the
    feed or Spools layout changes.
    """

    crop: tuple[int, int, int, int]
    width: float
    top: float
    centre_x: float = 0.5
    radius: float = 46


@dataclass(frozen=True)
class Scene:
    name: str  # output file name without .png
    canvas: str  # "iphone" or "ipad"
    device: str  # "phone", "pad" or "watch"
    shot: str  # raw screenshot in the store-shots directory
    headline: str
    subhead: str
    dark: bool = False
    # Centre of the faint coil rings, as fractions of the canvas.
    coil: tuple[float, float] = (0.5, 0.6)
    callout: Callout | None = None


SCENES = [
    # iPhone 6.9": the first two say what the app is for.
    Scene(
        "iphone-1-weigh",
        "iphone",
        "phone",
        "iphone-weight-light.png",
        "Weigh a spool in seconds",
        "Tag on your Flipper Zero, spool on the scale.",
        coil=(0.5, 0.42),
    ),
    Scene(
        "iphone-2-feed",
        "iphone",
        "phone",
        "iphone-feed-light.png",
        "Keeps Bambuddy up to date",
        "Weights, new spools and empties, as you scan.",
        coil=(0.12, 0.3),
    ),
    Scene(
        "iphone-3-spools",
        "iphone",
        "phone",
        "iphone-spools-search-light.png",
        "Your whole shelf, searchable",
        "Find any spool by material, color or brand.",
        coil=(0.88, 0.36),
    ),
    Scene(
        "iphone-4-link",
        "iphone",
        "phone",
        "iphone-link-light.png",
        "Link a tag to any spool",
        "Already in Bambuddy? Pick it from the list.",
        coil=(0.15, 0.62),
    ),
    Scene(
        "iphone-5-watch",
        "iphone",
        "watch",
        "watch-weight.png",
        "Weigh from your wrist",
        "Save a spool's weight on Apple Watch, too.",
        coil=(0.5, 0.6),
    ),
    Scene(
        "iphone-6-private",
        "iphone",
        "phone",
        "iphone-feed-dark.png",
        "Your server, your data",
        "No account, no tracking, no ads.",
        dark=True,
        coil=(0.85, 0.5),
    ),
    # iPad 13".
    Scene(
        "ipad-1-feed",
        "ipad",
        "pad",
        "ipad-feed-light.png",
        "Every scan, side by side",
        "Weigh, add or link a spool right from the feed.",
        coil=(0.2, 0.45),
        # The Bambu Green card waiting for a weight.
        callout=Callout((56, 404, 635, 438), width=540, top=790),
    ),
    Scene(
        "ipad-2-spools",
        "ipad",
        "pad",
        "ipad-spools-light.png",
        "Your inventory at a glance",
        "Every active spool and what's left on it.",
        coil=(0.82, 0.5),
        # Pumpkin Orange, running low.
        callout=Callout((56, 386, 635, 174), width=620, top=880),
    ),
    Scene(
        "ipad-3-link",
        "ipad",
        "pad",
        "ipad-link-light.png",
        "Link a tag to any spool",
        "Already in Bambuddy? Pick it from the list.",
        coil=(0.5, 0.62),
    ),
    Scene(
        "ipad-4-private",
        "ipad",
        "pad",
        "ipad-feed-dark.png",
        "Your server, your data",
        "No account, no tracking, no ads.",
        dark=True,
        coil=(0.8, 0.4),
        # PLA Pure, not in Bambuddy: New or Link to existing.
        callout=Callout((715, 404, 634, 365), width=540, top=820),
    ),
]

# Apple Watch: plain screen captures, no captions.
WATCH = [
    ("watch-1-weigh", "watch-weight.png"),
    ("watch-2-feed", "watch-feed.png"),
]
