#!/bin/sh
# Toets AIExport (30 nov 2026, iPhone: App/AIExport.swift + App/Overnemen.swift): een export van ChatGPT of Claude (zip of .json) lezen voor Melo's geheugen.
# Aparte toetsschrijver (docs/testen/TOETS-EERST.md). Alleen Foundation + Compression, geen netwerk, zonder venster.
# Maakt eigen zips (in Swift, met python3 zipfile en met /usr/bin/zip) in een tijdelijke map onder $TMPDIR.
# Willekeurige invoer draait in aparte processen: een crash telt als fout (met zaad en bestand), de toets loopt door.
# Ander zaad: ZAAD=123 sh toets-aiexport.sh; BEWAAR=1 houdt de tijdelijke map (met de crash-bestanden) na afloop.
set -e
cd "$(dirname "$0")"
AI=App/AIExport.swift
OV=App/Overnemen.swift
mkdir -p .toets
WERK=$(mktemp -d "${TMPDIR:-/tmp}/toets-aiexport.XXXXXX")
[ -n "$BEWAAR" ] || trap 'rm -rf "$WERK"' EXIT
FIX="$WERK/fix"
mkdir -p "$FIX/payload" "$WERK/werk"
cat > "$WERK/L.swift" <<'EOF'
func L(_ nl: String, _ en: String) -> String { nl }
func L(_ nl: String, _ en: String, _ de: String) -> String { nl }
EOF
python3 -I - "$FIX" <<'PY'
import sys, json, zipfile
d = sys.argv[1]
conv = json.dumps([{"title": "Weer", "create_time": 1.0, "mapping": {
  "root": {"id": "root", "message": None, "parent": None, "children": ["a"]},
  "a": {"id": "a", "message": {"author": {"role": "user"}, "content": {"content_type": "text", "parts": ["Ik woon in Haarlem. Wat is het weer?"]}, "create_time": 1.0, "metadata": {}}, "parent": "root", "children": ["b"]},
  "b": {"id": "b", "message": {"author": {"role": "assistant"}, "content": {"content_type": "text", "parts": ["Ik ben ChatGPT en het regent."]}, "create_time": 2.0, "metadata": {}}, "parent": "a", "children": []}}}],
  ensure_ascii=False).encode()
open(d + "/payload/conversations.json", "wb").write(conv)
foto = bytes(range(256)) * 4
def schrijf(naam, methode, extra=None, comment=b""):
    with zipfile.ZipFile(d + "/" + naam, "w", methode) as z:
        z.writestr("fotos/a.jpg", foto)
        z.writestr("chat.html", "<html></html>")
        if extra: extra(z)
        else: z.writestr("conversations.json", conv)
        z.comment = comment
schrijf("py-stored.zip", zipfile.ZIP_STORED)
schrijf("py-deflate.zip", zipfile.ZIP_DEFLATED)
schrijf("py-opmerking.zip", zipfile.ZIP_DEFLATED, comment=b"x" * 4000)
def z64(z):
    with z.open("Export/conversations.json", "w", force_zip64=True) as f: f.write(conv)
schrijf("py-force-zip64.zip", zipfile.ZIP_DEFLATED, z64)
with zipfile.ZipFile(d + "/py-veel-zip64.zip", "w", zipfile.ZIP_STORED) as z:
    for i in range(65536): z.writestr("f/%d.jpg" % i, b"")
    z.writestr("conversations.json", conv)
PY
( cd "$FIX/payload" && /usr/bin/zip -q -X "$FIX/cli-deflate.zip" conversations.json && /usr/bin/zip -q -X -0 "$FIX/cli-stored.zip" conversations.json \
  && { /usr/bin/zip -q -X -fz "$FIX/cli-fz-zip64.zip" conversations.json 2>/dev/null || true; } )
swiftc -O -parse-as-library -target arm64-apple-macos26.0 toets-aiexport.swift "$AI" "$OV" "$WERK/L.swift" -o .toets/toets-aiexport
./.toets/toets-aiexport --werk "$WERK/werk" --fix "$FIX"
