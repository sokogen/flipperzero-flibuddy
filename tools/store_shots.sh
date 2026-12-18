#!/bin/sh
# The App Store screenshots of FliBuddy (demo fixtures, see sim_shot.sh):
# iPhone 6.9" (1320x2868), iPad 13" (2064x2752, portrait) and Apple Watch
# (Series 12 46 mm, 416x496), after `make apple-project apple-build`.
#
#   tools/store_shots.sh [<output directory>]
#
# The default directory is host/Apple/.build/store-shots (git-ignored).
# Nothing in the fixtures shows an error, "by host", a raw tag header or an
# http address.
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
out=${1:-$root/host/Apple/.build/store-shots}
shot=$root/tools/sim_shot.sh
mkdir -p "$out"

phone="iPhone 18 Pro Max"
pad="iPad Pro 13-inch (M5)"
watch="Apple Watch Series 12 (46mm)"

# Fail before the first shot when a simulator is missing.
available=$(xcrun simctl list devices available)
for name in "$phone" "$pad" "$watch"; do
    printf '%s\n' "$available" | grep -qF "    $name (" || { echo "no available simulator named '$name'" >&2; exit 1; }
done

# The store feed (no blank NTAG row); "none" keeps the keyboard down.
store="-FliBuddyDemoSet store"
unfocused="$store -FliBuddyDemoFocus none"
# The same feed with the spool of flipper/screenshots saved on top.
flipper="-FliBuddyDemoSet flipper -FliBuddyDemoFocus none"
# A brand search fills the screen, so the list footer stays below it.
search=bambu

# iPhone: the Flipper's spool on top of the feed, the focused weight entry,
# the feed in light and dark, Spools with a search and the Link sheet.
# tools/store_art frames these (and the watch shots) into the App Store
# images.

{
"$shot" -a light "$phone" "$out/iphone-flipper-light.png" $flipper
"$shot" -a light "$phone" "$out/iphone-weight-light.png" $store
"$shot" -a light "$phone" "$out/iphone-feed-light.png" $unfocused
"$shot" -a dark "$phone" "$out/iphone-feed-dark.png" $unfocused
"$shot" -a light "$phone" "$out/iphone-spools-search-light.png" $store -FliBuddyDemoPane spools -FliBuddyDemoSearch "$search"
"$shot" -a light "$phone" "$out/iphone-link-light.png" $unfocused -FliBuddyDemoSheet link

# iPad (portrait: simctl cannot rotate)
"$shot" -a light "$pad" "$out/ipad-flipper-light.png" $flipper
"$shot" -a light "$pad" "$out/ipad-feed-light.png" $unfocused
"$shot" -a light "$pad" "$out/ipad-spools-light.png" $store -FliBuddyDemoPane spools
"$shot" -a light "$pad" "$out/ipad-link-light.png" $unfocused -FliBuddyDemoSheet link
"$shot" -a dark "$pad" "$out/ipad-feed-dark.png" $unfocused

# Apple Watch: the newest scan's weight entry, then the feed
"$shot" -w 6 "$watch" "$out/watch-weight.png" $store -FliBuddyDemoFocus newest
"$shot" "$watch" "$out/watch-feed.png" $unfocused
}
