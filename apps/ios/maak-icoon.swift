// Het iPhone-icoon (26 okt 2026, variant B zoals op de Mac: "dit is top"): een volledig vierkant van 1024 zonder
// doorzichtigheid (iOS snijdt de vorm zelf), wit met een zweem blauw, een lichte glans bovenin, en Melo's kop in dezelfde
// verhouding als op de Mac (700 op een tegel van 824, hier 870 op 1024).
// 26 okt avond ("change the logo of the app to the blue thing from the app next to msgs"): de bol uit de invoerbalk in
// plaats van de kop. Later die avond: "maak het niet een rondje. maar het blauwe moet tot de zijkant komen": het verloop vult
// het hele vierkant (iOS snijdt de vorm zelf).
// Gebruik: swift maak-bol.swift melo-bol-vlak.png vlak && swift maak-icoon.swift melo-bol-vlak.png App/Assets.xcassets/AppIcon.appiconset/icoon.png
import AppKit
let a = CommandLine.arguments
guard let kop = NSImage(contentsOfFile: a[1]) else { fatalError("kop niet te lezen") }
let m = 1024.0
let beeld = NSImage(size: NSSize(width: m, height: m), flipped: false) { _ in
  kop.draw(in: NSRect(x: 0, y: 0, width: m, height: m))
  return true
}
// Eerst tekenen met alfa (AppKit tekent niet in een bitmap zonder alfa), dan zonder alfa wegschrijven (eis van de App Store).
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
beeld.draw(in: NSRect(x: 0, y: 0, width: m, height: m)); NSGraphicsContext.restoreGraphicsState()
let ctx = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.draw(rep.cgImage!, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
let doel = CGImageDestinationCreateWithURL(URL(fileURLWithPath: a[2]) as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(doel, ctx.makeImage()!, nil); CGImageDestinationFinalize(doel)
