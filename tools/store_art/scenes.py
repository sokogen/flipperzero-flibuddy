"""The App Store images: which raw screenshot, the caption, the look.

The raw screenshots come from `tools/store_shots.sh` (file names below).
The output file names sort in App Store order. Headlines are 2 to 5 words,
sentence case; a subhead is one line. Nothing here may claim what the app
does not do: the Flipper reads the tag, the app looks it up in the owner's
Bambuddy and saves what the owner types in from a scale.

Scanning needs a Flipper Zero; without one the app only browses the
Bambuddy inventory. So the first image of each set shows a Flipper screen
next to the device and says what the app needs (`REQUIRES`, small at the
bottom), and the Spools images say they work without a Flipper. A Flipper
screen shows the same spool, with the same numbers, as the device next to
it (the `flipper` demo set plays the spool of `flipper/screenshots`).
"""

from dataclasses import dataclass

# What the app needs, on the first image of each set.
REQUIRES = "Requires Flipper Zero with the free FliBuddy app and a Bambuddy server."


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
class Lcd:
    """A Flipper Zero screen over the canvas: a qFlipper export of the
    FliBuddy Flipper app (`flipper/screenshots`, 128x64 Flipper pixels saved
    at 4x) in a plain graphite bezel. `factor` is canvas pixels per Flipper
    pixel, nearest neighbour, never smoothed; `left` and `top` place the
    bezel in canvas CSS pixels. Only the screen: never the Flipper's body,
    buttons, dolphin, logo or any other Flipper Devices branding (App Review
    5.2.1); the name "Flipper Zero" in text is fine.
    """

    screen: str
    factor: int
    left: int
    top: int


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
    lcd: Lcd | None = None
    # A small line at the bottom of the canvas (what the app needs).
    note: str = ""
    # The device's width (default: the canvas's) and the centre of it, as a
    # fraction of the canvas width.
    device_width: int | None = None
    device_x: float = 0.5


SCENES = [
    # iPhone 6.9": the first one says the app needs a Flipper Zero, the next
    # two what it is for.
    Scene(
        "iphone-1-flipper",
        "iphone",
        "phone",
        "iphone-flipper-light.png",
        "Scan with Flipper Zero",
        "Hold a spool's tag to it, the app does the rest.",
        coil=(0.3, 0.62),
        # The spool of the newest row, as the Flipper shows it.
        lcd=Lcd("2_spool.png", 7, 20, 480),
        note=REQUIRES,
        device_width=290,
        device_x=0.58,
    ),
    Scene(
        "iphone-2-weigh",
        "iphone",
        "phone",
        "iphone-weight-light.png",
        "Weigh a spool in seconds",
        "Tag on your Flipper Zero, spool on the scale.",
        coil=(0.5, 0.42),
    ),
    Scene(
        "iphone-3-feed",
        "iphone",
        "phone",
        "iphone-feed-light.png",
        "Keeps Bambuddy up to date",
        "Weights, new spools and empties, as you scan.",
        coil=(0.12, 0.3),
    ),
    Scene(
        "iphone-4-spools",
        "iphone",
        "phone",
        "iphone-spools-search-light.png",
        "Your whole shelf, searchable",
        "No Flipper at hand? Find any spool anyway.",
        coil=(0.88, 0.36),
    ),
    Scene(
        "iphone-5-link",
        "iphone",
        "phone",
        "iphone-link-light.png",
        "Link a tag to any spool",
        "Already in Bambuddy? Pick it from the list.",
        coil=(0.15, 0.62),
    ),
    Scene(
        "iphone-6-watch",
        "iphone",
        "watch",
        "watch-weight.png",
        "Weigh from your wrist",
        "Save a spool's weight on Apple Watch, too.",
        coil=(0.5, 0.6),
    ),
    Scene(
        "iphone-7-private",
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
        "ipad-1-flipper",
        "ipad",
        "pad",
        "ipad-flipper-light.png",
        "Scan with Flipper Zero",
        "Hold a spool's tag to the Flipper, the app does the rest.",
        coil=(0.3, 0.72),
        # The newest card, Dark Brown saved by the Flipper, next to the
        # Flipper's screen of the same spool.
        callout=Callout((56, 404, 635, 225), width=470, top=1098, centre_x=0.69),
        lcd=Lcd("2_spool.png", 8, 44, 768),
        note=REQUIRES,
        device_x=0.54,
    ),
    Scene(
        "ipad-2-feed",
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
        "ipad-3-spools",
        "ipad",
        "pad",
        "ipad-spools-light.png",
        "Your inventory at a glance",
        "No Flipper at hand? Every spool and what's left on it.",
        coil=(0.82, 0.5),
        # Pumpkin Orange, running low.
        callout=Callout((56, 386, 635, 174), width=620, top=880),
    ),
    Scene(
        "ipad-4-link",
        "ipad",
        "pad",
        "ipad-link-light.png",
        "Link a tag to any spool",
        "Already in Bambuddy? Pick it from the list.",
        coil=(0.5, 0.62),
    ),
    Scene(
        "ipad-5-private",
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
