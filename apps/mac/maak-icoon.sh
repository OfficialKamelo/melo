#!/bin/sh
# Maakt AppIcon.icns (alle maten, 16 t/m 1024, @1x en @2x) met de bol uit de invoerbalk (melo-bol-vlak.png, uit maak-bol.swift). bouw.sh zet het icoon in de app.
set -e
cd "$(dirname "$0")"
mkdir -p .toets && rm -rf .toets/AppIcon.iconset && mkdir .toets/AppIcon.iconset
swift maak-bol.swift melo-bol-vlak.png vlak >/dev/null
swiftc -O -target arm64-apple-macos26.0 maak-icoon.swift -o .toets/maak-icoon
./.toets/maak-icoon .toets/icoon-1024.png
for s in 16 32 128 256 512; do
  sips -z $s $s .toets/icoon-1024.png --out .toets/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
  d=$((s * 2)); sips -z $d $d .toets/icoon-1024.png --out .toets/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns .toets/AppIcon.iconset -o AppIcon.icns

# Ook het icoon voor Xcode / de App Store (Assets.xcassets/AppIcon.appiconset, zelfde plaatjes).
cp .toets/AppIcon.iconset/*.png Assets.xcassets/AppIcon.appiconset/
echo "Klaar: $(pwd)/AppIcon.icns en Assets.xcassets"
