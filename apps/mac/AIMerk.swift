// Plaatjes die Melo maakt, gemerkt als door AI gemaakt (15 nov 2026, EU AI Act artikel 50 lid 2: wat een AI maakt moet
// machineleesbaar als kunstmatig herkenbaar zijn). In het PNG-bestand zelf, dus ook na Deel of bewaren in Foto's:
// - XMP Iptc4xmpExt:DigitalSourceType = trainedAlgorithmicMedia (de IPTC-term die Google, Meta en Adobe lezen),
// - XMP dc:description en de PNG-tekst Description/Software: "Made with AI (Melo)".
// Alles op het toestel, niets gaat weg. Lukt het merken niet, dan geeft png nil en bewaart de aanroeper het gewone PNG.
// Gelijk aan melo-ios App/AIMerk.swift.
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum AIMerk {
  static let bronSoort = "http://cv.iptc.org/newscodes/digitalsourcetype/trainedAlgorithmicMedia"
  static let tekst = "Made with AI (Melo)"

  /// Het plaatje als PNG met de AI-merken erin.
  static func png(_ beeld: CGImage) -> Data? {
    let uit = NSMutableData()
    guard let doel = CGImageDestinationCreateWithData(uit, UTType.png.identifier as CFString, 1, nil) else { return nil }
    let meta = CGImageMetadataCreateMutable()
    let iptcExt = "http://iptc.org/std/Iptc4xmpExt/2008-02-29/" as CFString
    guard CGImageMetadataRegisterNamespaceForPrefix(meta, iptcExt, "Iptc4xmpExt" as CFString, nil),
          CGImageMetadataSetValueWithPath(meta, nil, "Iptc4xmpExt:DigitalSourceType" as CFString, bronSoort as CFString),
          CGImageMetadataSetValueWithPath(meta, nil, "dc:description" as CFString, tekst as CFString),
          CGImageMetadataSetValueWithPath(meta, nil, "xmp:CreatorTool" as CFString, "Melo" as CFString)
    else { return nil }
    let png: [CFString: Any] = [kCGImagePropertyPNGDescription: tekst, kCGImagePropertyPNGSoftware: "Melo"]
    CGImageDestinationAddImageAndMetadata(doel, beeld, meta, [kCGImagePropertyPNGDictionary: png] as CFDictionary)
    return CGImageDestinationFinalize(doel) ? uit as Data : nil
  }

  /// Draagt dit bestand het merk? (voor de toets)
  static func gemerkt(_ data: Data) -> Bool {
    guard let bron = CGImageSourceCreateWithData(data as CFData, nil),
          let meta = CGImageSourceCopyMetadataAtIndex(bron, 0, nil),
          let waarde = CGImageMetadataCopyStringValueWithPath(meta, nil, "Iptc4xmpExt:DigitalSourceType" as CFString)
    else { return false }
    return (waarde as String) == bronSoort
  }
}
