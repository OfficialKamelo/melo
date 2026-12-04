#!/bin/sh
# Beweging (23 nov 2026): de drie soorten kloppen, en nergens in de app staat nog een losse kromme.   sh toets-beweging.sh
# Bewust erbuiten: TimelineView (de orb, het gezicht, de ring). Gelijk aan melo-ios.
set -e
cd "$(dirname "$0")"
los=$(grep -rnE '\.(snappy|smooth|bouncy|spring|easeOut|easeIn|easeInOut|linear|interactiveSpring|timingCurve)\(|(withAnimation|\.animation)\(\.|withAnimation \{|repeatForever' --include="*.swift" --exclude-dir=build* --exclude="toets*" --exclude-dir=.toets . | grep -v 'Beweging.swift' | grep -vE '^\S+: *//|TimelineView\(' || true)
if [ -n "$los" ]; then echo "✗ losse krommes:"; echo "$los"; exit 1; fi
echo "✓ geen losse krommes "
schuift=$(grep -rnE '\.transition\(' --include="*.swift" --exclude-dir=build* --exclude="toets*" --exclude-dir=.toets . | grep -E 'transition\(.*\.(move\(|scale\b|offset|slide|push)' | grep -vE 'Beweging.swift|Beweging\.komt\(|minderBeweging \?' || true)
if [ -n "$schuift" ]; then echo "✗ overgang zonder Minder beweging:"; echo "$schuift"; exit 1; fi
echo "✓ elke schuivende overgang kent Minder beweging"
mkdir -p .toets
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-beweging.swift Beweging.swift -o .toets/toets-beweging
./.toets/toets-beweging
