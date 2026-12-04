// Toets voor App/AIMerk.swift (15 nov): een gemaakt plaatje draagt het AI-merk, ook na opnieuw inlezen. Zonder model.
//   sh toets-aimerk.sh
import Foundation
import CoreGraphics
import ImageIO

@main struct ToetsAIMerk {
  static func main() {
    let ctx = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
    let beeld = ctx.makeImage()!
    var fout = 0
    func check(_ ok: Bool, _ naam: String) { print(ok ? "goed  \(naam)" : "FOUT  \(naam)"); if !ok { fout += 1 } }
    guard let png = AIMerk.png(beeld) else { print("FOUT  geen png"); exit(1) }
    check(png.starts(with: [0x89, 0x50, 0x4E, 0x47]), "is een PNG")
    check(AIMerk.gemerkt(png), "DigitalSourceType = trainedAlgorithmicMedia")
    let bron = CGImageSourceCreateWithData(png as CFData, nil)!
    let eig = CGImageSourceCopyPropertiesAtIndex(bron, 0, nil) as? [CFString: Any]
    let pngEig = eig?[kCGImagePropertyPNGDictionary] as? [CFString: Any]
    check((pngEig?[kCGImagePropertyPNGDescription] as? String) == AIMerk.tekst, "PNG Description")
    check(CGImageSourceCreateImageAtIndex(bron, 0, nil)?.width == 64, "plaatje heel")
    let gewoon = NSMutableData(); let d = CGImageDestinationCreateWithData(gewoon, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(d, beeld, nil); CGImageDestinationFinalize(d)
    check(!AIMerk.gemerkt(gewoon as Data), "gewoon PNG zonder merk")
    print(fout == 0 ? "AIMerk: alles goed" : "AIMerk: \(fout) fout"); exit(fout == 0 ? 0 : 1)
  }
}
