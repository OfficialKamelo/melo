// Het venster-nummer van een programma op het scherm, voor `screencapture -l` (proef-taken.sh). Zo komt alleen dat venster
// op de foto, niet de rest van het scherm.   venster Melo        → grootste venster van Melo
//                                             venster melding    → de meldingen van Melo (Berichtgevingscentrum)
import CoreGraphics
import Foundation

let wie = CommandLine.arguments.dropFirst().first ?? "Melo"
let lijst = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]) ?? []
func maat(_ w: [String: Any]) -> CGFloat {
  let b = w[kCGWindowBounds as String] as? [String: CGFloat] ?? [:]
  return (b["Width"] ?? 0) * (b["Height"] ?? 0)
}
if wie == "lijst" {
  for w in lijst where (w[kCGWindowLayer as String] as? Int ?? 0) != 0 || maat(w) < 300_000 {
    print(w[kCGWindowOwnerName as String] ?? "?", w[kCGWindowLayer as String] ?? "?", Int(maat(w)), w[kCGWindowNumber as String] ?? "?")
  }
  exit(0)
}
let eigenaar = wie == "melding" ? ["NotificationCenter", "Notification Center", "Meldingencentrum", "Berichtencentrale"] : [wie]
let gevonden = lijst.filter { eigenaar.contains($0[kCGWindowOwnerName as String] as? String ?? "") && maat($0) > 2000 }
  .filter { wie == "melding" || ($0[kCGWindowLayer as String] as? Int) == 0 }
  .sorted { maat($0) > maat($1) }
if let w = gevonden.first, let n = w[kCGWindowNumber as String] as? Int { print(n) } else { exit(1) }
