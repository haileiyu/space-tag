#!/bin/bash
# Build SpaceTag.app.   ./build.sh           -> build/SpaceTag.app
#                           ./build.sh install   -> also remove old copies, copy to /Applications, launch
#                           ./build.sh dmg       -> also make build/SpaceTag-<version>.dmg
set -euo pipefail
cd "$(dirname "$0")"

NAME=SpaceTag
BUNDLE_ID=local.spacetag
APP="build/$NAME.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"

swiftc -O -swift-version 5 \
    -framework Cocoa -framework ApplicationServices -framework ServiceManagement \
    Sources/*.swift -o "$APP/Contents/MacOS/$NAME"

# macOS ties the Accessibility grant to the app's signature.
# With the self-signed "SpaceTag Dev" certificate (see README), every build has the
# same signature, so the grant stays. Without it, sign ad hoc: each build is new to macOS.
# No -v: a self-signed certificate that is not marked trusted is not "valid", but it signs fine.
CERT="SpaceTag Dev"
if security find-identity -p codesigning | grep -q "\"$CERT\""; then
    codesign --force --sign "$CERT" "$APP"
    echo "Built $APP (signed with $CERT)"
else
    codesign --force --sign - "$APP"
    echo "Built $APP (ad hoc: Accessibility must be allowed again after install)"
fi

if [[ "${1:-}" == "install" ]]; then
    # Install to /Applications (same place as the .dmg). Remove every old copy first,
    # so only one SpaceTag exists and Accessibility points at the right one.
    DEST="/Applications/$NAME.app"
    OLD_COPIES=("/Applications/$NAME.app" "$HOME/Applications/$NAME.app")
    # Reset the grant only if the signature identity changed (always true for ad hoc).
    # A grant for an old signature looks on in System Settings but does not work.
    OLD_REQ=""
    for old in "${OLD_COPIES[@]}"; do
        [[ -d "$old" ]] && OLD_REQ=$(codesign -dr - "$old" 2>/dev/null | grep designated || true) && break
    done
    NEW_REQ=$(codesign -dr - "$APP" 2>/dev/null | grep designated || true)
    pkill -x "$NAME" 2>/dev/null || true
    for old in "${OLD_COPIES[@]}"; do
        if [[ -d "$old" ]]; then rm -rf "$old"; echo "Removed $old"; fi
    done
    cp -R "$APP" "$DEST"
    if [[ "$OLD_REQ" != "$NEW_REQ" || "$NEW_REQ" == *cdhash* ]]; then
        tccutil reset Accessibility "$BUNDLE_ID" >/dev/null 2>&1 || true
        echo "Signature changed: allow SpaceTag in Accessibility again"
    fi
    open "$DEST"
    echo "Installed and launched $DEST"
fi

# Installer disk image: the app plus a link to /Applications to drag it onto.
if [[ "${1:-}" == "dmg" ]]; then
    VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)
    DMG="build/$NAME-$VERSION.dmg"
    STAGE="build/dmg"
    rm -rf "$STAGE" "$DMG"
    mkdir -p "$STAGE"
    cp -R "$APP" "$STAGE/"
    ln -s /Applications "$STAGE/Applications"
    hdiutil create -quiet -volname "$NAME" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG"
    rm -rf "$STAGE"
    echo "Built $DMG"
fi
