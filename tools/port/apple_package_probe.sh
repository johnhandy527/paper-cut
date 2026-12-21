#!/usr/bin/env bash
# Inspect the files a player will extract, including the iOS device platform
# and the signature of the macOS app after it has made a trip through the ZIP.
set -euo pipefail

target=${1:?target: ios or desktop}
version=${2:?release version}
dist=${3:?package directory}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

plist_value_is() {
    local actual
    actual=$(plutil -extract "$2" raw -o - "$1")
    if [[ "$actual" != "$3" ]]; then
        printf '%s: %s is %s, expected %s\n' "$1" "$2" "$actual" "$3" >&2
        return 1
    fi
}

ios_bundle() {
    local bundle=$1 executable=$2 id=$3 architectures
    plutil -lint "$bundle/Info.plist"
    plist_value_is "$bundle/Info.plist" CFBundleIdentifier "$id"
    plist_value_is "$bundle/Info.plist" CFBundleExecutable "$executable"
    plist_value_is "$bundle/Info.plist" CFBundleShortVersionString "$version"
    test -x "$bundle/$executable"
    architectures=$(lipo -archs "$bundle/$executable")
    test "$architectures" = arm64
    xcrun vtool -show-build "$bundle/$executable" | grep -E '^[[:space:]]*platform[[:space:]]+IOS$'
}

case "$target" in
    ios)
        unzip -q "$dist/papercut-$version-ios-unsigned.ipa" -d "$tmp/ios"
        app="$tmp/ios/Payload/PaperCut.app"
        ios_bundle "$app" PaperCut io.github.ttyd-port.us
        for region in us jp eu; do
            ios_bundle "$app/Frameworks/ttyd_$region.framework" "ttyd_$region" "io.github.ttyd-port.game.$region"
        done
        for region in jp eu; do
            unzip -q "$dist/papercut-$version-move-from-$region-ios-unsigned.ipa" -d "$tmp/$region"
            ios_bundle "$tmp/$region/Payload/PaperCutMove.app" PaperCutMove "io.github.ttyd-port.$region"
        done
        ;;
    desktop)
        archive="papercut-$version-macos-universal"
        ditto -x -k "$dist/$archive.zip" "$tmp"
        app="$tmp/$archive/Paper Cut.app"
        plutil -lint "$app/Contents/Info.plist"
        plist_value_is "$app/Contents/Info.plist" CFBundleExecutable ttyd-us
        plist_value_is "$app/Contents/Info.plist" CFBundleShortVersionString "$version"
        for region in us jp eu; do
            executable="$app/Contents/MacOS/ttyd-$region"
            test -x "$executable"
            lipo "$executable" -verify_arch arm64 x86_64
        done
        codesign --verify --deep --strict --verbose=2 "$app"
        ;;
    *)
        printf 'Unknown Apple package target: %s\n' "$target" >&2
        exit 2
        ;;
esac

(cd "$dist" && shasum -a 256 -c SHA256SUMS.txt)
