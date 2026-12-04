// Maakt de 1024-png voor AppIcon.icns uit Melo's kop: melo-kop.svg = de felblauwe kameleonkop van 16 okt (zelfde vormen en kleuren
// als melo-face.js en brand/mascotte/melo-2026, vierkant uitgesneden). Gebruik: maak-icoon <uit.png> (sh maak-icoon.sh maakt er de icns van).
// macOS 26-raster: tegel van 824 op 1024 met 100 marge, de squircle van Apple, wit met een zweem blauw, kop groot in het midden.
import AppKit

let uit = CommandLine.arguments[1]
// 26 okt ("change the logo of the app to the blue thing from the app next to msgs"): de bol uit de invoerbalk in plaats
// van de kop. Later die avond: "maak het niet een rondje. maar het blauwe moet tot de zijkant komen": het verloop vult nu de hele
// tegel. melo-bol-vlak.png maak je met maak-bol.swift … vlak (maak-icoon.sh doet dat).
guard let kop = NSImage(contentsOfFile: "melo-bol-vlak.png") else { fatalError("melo-bol-vlak.png niet te lezen") }
let maat = 1024.0
// 27 okt ("vergeleken met elke app is het gwn niet een echt smooth en clean logo", koos variant B): de vorm van Apple
// (superellips, n = 5, in plaats van gewone ronde hoeken), een zachte schaduw, een lichte glans bovenin en een grotere kop.
func squircle(_ r: NSRect, n: Double = 5) -> NSBezierPath {
  let p = NSBezierPath(), a = r.width / 2, b = r.height / 2
  for i in 0...720 {
    let t = Double(i) / 720 * 2 * .pi, c = cos(t), s = sin(t)
    let pt = NSPoint(x: r.midX + a * (c < 0 ? -1 : 1) * pow(abs(c), 2 / n), y: r.midY + b * (s < 0 ? -1 : 1) * pow(abs(s), 2 / n))
    i == 0 ? p.move(to: pt) : p.line(to: pt)
  }
  p.close(); return p
}
let beeld = NSImage(size: NSSize(width: maat, height: maat), flipped: false) { _ in
  let tegel = NSRect(x: 100, y: 100, width: 824, height: 824), vorm = squircle(tegel)
  NSGraphicsContext.saveGraphicsState()
  let schaduw = NSShadow(); schaduw.shadowColor = NSColor.black.withAlphaComponent(0.16); schaduw.shadowBlurRadius = 18; schaduw.shadowOffset = NSSize(width: 0, height: -6)
  schaduw.set(); NSColor.white.setFill(); vorm.fill()
  NSGraphicsContext.restoreGraphicsState()
  NSGraphicsContext.saveGraphicsState(); vorm.addClip()
  kop.draw(in: tegel)
  NSGraphicsContext.restoreGraphicsState()
  NSColor.black.withAlphaComponent(0.05).setStroke(); vorm.lineWidth = 3; vorm.stroke()
  return true
}
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
beeld.draw(in: NSRect(x: 0, y: 0, width: maat, height: maat))
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: uit))
