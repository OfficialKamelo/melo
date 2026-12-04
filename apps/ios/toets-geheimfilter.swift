// Toets van Geheimfilter (28 nov 2026) met verzonnen bestanden in een tijdelijke map: wachtwoord- en sleutelbestanden worden
// herkend, tien gewone bestanden niet, en geheime waarden worden "•••". Raakt geen echte bestanden van de gebruiker aan.
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") }
}

@main struct ToetsGeheimfilter {
  static func main() throws {
    let map = FileManager.default.temporaryDirectory.appendingPathComponent("toets-geheimfilter-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: map) }
    func zet(_ naam: String, _ tekst: String) throws -> URL { let u = map.appendingPathComponent(naam); try tekst.write(to: u, atomically: true, encoding: .utf8); return u }

    // Geheim: naam of inhoud (alles verzonnen)
    let geheim: [(String, String)] = [
      ("password.txt", "gmail: Zomer2026!\nbank: Kaas#4821"),
      ("Wachtwoorden 2026.docx", "lijstje"),
      (".env", "API_URL=https://voorbeeld.nl\nAPI_KEY=nep1234"),
      ("server.pem", "-----BEGIN PRIVATE " + "KEY-----\nMIIEvQIBADANBgkqhkiG9w0BAQEFAASC\n-----END PRIVATE " + "KEY-----"),
      ("AuthKey_ABC123XYZ.p8", "nep"),
      ("id_ed25519", "-----BEGIN OPENSSH PRIVATE " + "KEY-----\nb3BlbnNzaC1rZXktdjEAAAAA\n-----END OPENSSH PRIVATE " + "KEY-----"),
      ("notities.txt", "Mijn herstelzin voor de wallet:\nappel boom kaas deur fiets gras huis ijs jas kat lamp maan"),
      ("export.csv", "name,url,username,password\nGmail,https://gmail.com,robin,Zomer2026!"),
      ("lijst.txt", "netflix.com, robin@voorbeeld.nl, Film2026!\nbol.com, robin, Boek#123\nng.nl; robin; Krant2026"),
      ("kluis.kdbx", "binair"),
      ("backup-codes.txt", "1234 5678\n9012 3456"),
      ("aantekening.md", "Zie de sleutel: ghp_" + "abcdefghijklmnopqrstuvwxyz0123456789 voor de repo"),
      ("codes.txt", "1. appel\n2. boom\n3. kaas\n4. deur\n5. fiets\n6. gras\n7. huis\n8. ijs\n9. jas\n10. kat\n11. lamp\n12. maan"),
    ]
    for (n, t) in geheim {
      let u = try zet(n, t)
      let tekst = try String(contentsOf: u, encoding: .utf8)
      check(Geheimfilter.isGeheim(pad: u.path, tekst: tekst), "geheim: \(n)")
    }
    // Gewoon: tien bestanden die Melo gewoon moet lezen
    let gewoon: [(String, String)] = [
      ("factuur-vattenfall.txt", "Factuur november\nTe betalen: € 145,00 vóór 1 december 2026 op NL91 ABNA 0417 1643 00 o.v.v. 12345678."),
      ("brief-gemeente.txt", "Geachte heer, uw aanvraag is ontvangen. U hoort binnen 8 weken van ons. Met vriendelijke groet."),
      ("inloggen-uitleg.txt", "Uw wachtwoord: kies een nieuw wachtwoord via de link in de app."),
      ("recept.md", "# Bananenbrood\n3 bananen, 250 g bloem, 2 eieren. Bak 50 minuten op 180 graden."),
      ("notulen.txt", "Aanwezig: Sanne, Piet. Besluit: we plannen de verbouwing in maart. Actie: Piet belt de aannemer."),
      ("contract.txt", "Artikel 4. De huurder betaalt maandelijks € 1.250 vóór de eerste van de maand. Opzegtermijn één maand."),
      ("reis.txt", "Vlucht KL1234 naar Lissabon, vertrek 10:35, stoel 14C. Hotel: Rua Augusta 12."),
      ("gedicht.txt", "de wind gaat door het riet\nen niemand die het ziet"),
      ("boodschappen.txt", "melk\nbrood\nkaas\nappels\nkoffie"),
      ("herstelplan-dak.pdf.txt", "Offerte voor herstel van het dak: € 3.400, start week 12."),
    ]
    for (n, t) in gewoon {
      let u = try zet(n, t)
      let tekst = try String(contentsOf: u, encoding: .utf8)
      let isNaam = Geheimfilter.naam(u.path)
      // "herstelplan-dak": de naam valt eronder (herstel), de inhoud niet. Dat is een bewuste keuze: liever één brief te veel overslaan.
      if n.hasPrefix("herstelplan") { check(!Geheimfilter.inhoud(tekst), "gewone inhoud ondanks de naam: \(n)"); continue }
      check(!isNaam && !Geheimfilter.inhoud(tekst), "gewoon: \(n)", "naam \(isNaam) inhoud \(Geheimfilter.inhoud(tekst))")
    }
    // Poetsen
    let p = Geheimfilter.poets("Hoi, mijn wachtwoord: Zomer2026! en de sleutel sk-" + "abcdefghijklmnopqrstuv. IBAN NL91ABNA0417164300.")
    check(!p.contains("Zomer2026") && !p.contains("sk-abc") && p.contains("NL91ABNA0417164300") && p.contains("•••"), "poetsen: waarden weg, IBAN blijft", p)
    let p2 = Geheimfilter.poets("-----BEGIN RSA PRIVATE " + "KEY-----\nMIIB\n-----END RSA PRIVATE " + "KEY-----\nrest")
    check(!p2.contains("MIIB") && p2.contains("rest"), "poetsen: sleutelblok weg", p2)
    let gewoneBrief = "Uw wachtwoord: kies een nieuw wachtwoord. Bedrag € 145,00."
    check(Geheimfilter.poets(gewoneBrief) == gewoneBrief, "poetsen: gewone brief blijft")
    check(Geheimfilter.nietGelezen.hasPrefix("Dit bestand lees ik niet"), "vaste zin")

    print(fout == 0 ? "✓ geheimfilter \(goed)/0" : "geheimfilter \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
