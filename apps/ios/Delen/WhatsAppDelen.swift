// Een geëxporteerd WhatsApp-gesprek in het deelvenster (13 nov 2026, WhatsApp de eerlijke route; lezen: Gedeeld/WhatsAppExport.swift).
// WhatsApp › gesprek › Exporteer chat › Melo: een zip met _chat.txt (iOS) of een .txt (Android). Een los gedeeld bericht is
// gewone tekst en gaat zoals altijd. Het deelvenster opent geen andere app (App Review 4.4): het antwoord kopieer je hier.
import UIKit
import UniformTypeIdentifiers

enum WhatsAppDelen {
  /// In het deelvenster hooguit 15 MB (in de app 50 MB, WhatsAppExport.maxBestand).
  static let maxDeelvenster = 15_000_000

  /// Het gedeelde gesprek, of nil als het geen WhatsApp-export is.
  @MainActor static func gesprek(_ context: NSExtensionContext?) async -> WhatsAppExport.Gesprek? {
    for item in (context?.inputItems as? [NSExtensionItem]) ?? [] {
      for p in item.attachments ?? [] {
        for soort in [UTType.zip.identifier, UTType.fileURL.identifier, UTType.plainText.identifier, UTType.data.identifier] where p.hasItemConformingToTypeIdentifier(soort) {
          let gelezen: (Data, String?)? = await withCheckedContinuation { c in
            p.loadItem(forTypeIdentifier: soort, options: nil) { obj, _ in
              // Eerst de maat (review 13 nov: een export "met media" is honderden MB; het deelvenster stopt rond 120 MB), dan
              // gemapt lezen in plaats van alles in het geheugen.
              if let u = obj as? URL, u.isFileURL {
                let maat = (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                c.resume(returning: maat <= maxDeelvenster ? (try? Data(contentsOf: u, options: .alwaysMapped)).map { ($0, u.lastPathComponent) } : nil)
              }
              else if let d = obj as? Data { c.resume(returning: d.count <= maxDeelvenster ? (d, p.suggestedName) : nil) }
              else if let s = obj as? String { c.resume(returning: (Data(s.utf8), p.suggestedName)) }
              else { c.resume(returning: nil) }
            }
          }
          if let (d, naam) = gelezen, let g = WhatsAppExport.lees(bestand: d, naam: naam) { return g }
        }
      }
    }
    return nil
  }

  /// Wat het deelvenster toont: de kop en de nieuwste berichten.
  static func tekst(_ g: WhatsAppExport.Gesprek) -> String {
    let c = WhatsAppExport.compact(g)
    return WhatsAppExport.kop(g, aantal: c.aantal) + "\n\n" + c.tekst
  }
}
