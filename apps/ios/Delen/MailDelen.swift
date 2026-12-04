// Een mail als .eml in het deelvenster (13 nov 2026, Mail de eerlijke route; lezen: Gedeeld/Eml.swift, brief: Gedeeld/MailBrief.swift).
// Melo leest geen mailbox: jij deelt één mail (Bestanden, Mail op de Mac via AirDrop, Outlook "Opslaan als .eml"). Het
// antwoord kopieer je hier (het deelvenster opent geen andere app, App Review 4.4).
import UIKit
import UniformTypeIdentifiers

enum MailDelen {
  /// In het deelvenster hooguit 8 MB: lezen kost een paar keer de maat aan geheugen, en het deelvenster stopt rond 120 MB
  /// (review 13 nov). In de app 25 MB (Eml.maxBestand).
  static let maxDeelvenster = 8_000_000

  @MainActor static func mail(_ context: NSExtensionContext?) async -> EmlMail? {
    let soorten = ["com.apple.mail.email", "public.email-message", UTType.fileURL.identifier, UTType.data.identifier]
    for item in (context?.inputItems as? [NSExtensionItem]) ?? [] {
      for p in item.attachments ?? [] {
        for soort in soorten where p.hasItemConformingToTypeIdentifier(soort) {
          let d: Data? = await withCheckedContinuation { c in
            p.loadItem(forTypeIdentifier: soort, options: nil) { obj, _ in
              if let u = obj as? URL, u.isFileURL {
                let maat = (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                c.resume(returning: maat <= maxDeelvenster ? try? Data(contentsOf: u, options: .alwaysMapped) : nil)
              } else if let d = obj as? Data { c.resume(returning: d.count <= maxDeelvenster ? d : nil) }
              else { c.resume(returning: nil) }
            }
          }
          if let d, let m = Eml.lees(d) { return m }
        }
      }
    }
    return nil
  }

  /// Wat het deelvenster toont: van, onderwerp en het begin van de mail, plus de bijlagen.
  static func tekst(_ m: EmlMail) -> String {
    var t = L("Mail van \(m.van)", "Email from \(m.van)", "Mail von \(m.van)")
    if !m.onderwerp.isEmpty { t += "\n" + m.onderwerp }
    if !m.bijlagen.isEmpty { t += "\n" + L("Bijlagen: ", "Attachments: ", "Anhänge: ") + m.bijlagen.joined(separator: ", ") }
    return t + "\n\n" + String(m.tekst.prefix(1500))
  }
}
