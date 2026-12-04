// Toets van "vraag → ontbrekende koppeling" op de Mac (2 dec 2026: "hij moet dan gwn om permissie vragen. dat moet zo bij
// elke koppeling"). Aanleiding: "kijk is in mijn apple agenda" gaf alleen de Outlook-agenda en "stuur het mee". Bewijst met een
// nagebootste stand (zonder echte toestemming, netwerk of venster):
// - Apple Agenda bij naam: niet toegestaan = de kaart "Geef toegang tot Apple Agenda", ook als Outlook aanstaat; toegestaan = de
//   app leest Apple Agenda zelf en de Outlook-agenda niet (WerkAgenda.noemtApple).
// - Een agendavraag zonder naam, Herinneringen, Contacten, Foto's: de kaart als het niet mag; anders de gewone weg.
// - Online diensten (Outlook, Gmail, Dropbox …) blijven de kaart "Koppel <naam>".
// - Eerder geweigerd: de knop "Open Instellingen". Nooit "dat kan ik niet". Draai: sh toets-toegang.sh
import Foundation
import SwiftUI
import AppKit

enum Proef { static let zonderKoppelingen = false; static var args: [String] { CommandLine.arguments } }
extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
  if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
}

@main struct ToetsToegang {
  @MainActor static func main() async {
    let nu = Date()
    let allesUit: (ConnectorDoel) -> ConnectorStaat = { _ in .uit }
    let allesAan: (ConnectorDoel) -> ConnectorStaat = { _ in .aan }
    func alleen(_ aan: ConnectorDoel...) -> (ConnectorDoel) -> ConnectorStaat { { aan.contains($0) ? .aan : .uit } }
    func r(_ z: String, _ s: @escaping (ConnectorDoel) -> ConnectorStaat) -> ConnectorRoute? { ChatRoute.connector(z, nu: nu, staat: s) }
    let agenda = ConnectorDoel.systeem(.agenda), herinneringen = ConnectorDoel.systeem(.herinneringen)
    let contacten = ConnectorDoel.systeem(.contacten), fotos = ConnectorDoel.systeem(.fotos)

    // 1. De zin van Robin.
    let robin = "kijk is in mijn apple agenda"
    check(r(robin, allesUit) == .koppelEerst(agenda, oorspronkelijkeVraag: robin), "Apple Agenda niet toegestaan: kaart", "\(String(describing: r(robin, allesUit)))")
    check(r(robin, alleen(.dienst(.agenda))) == .koppelEerst(agenda, oorspronkelijkeVraag: robin), "Outlook aan, Apple niet: toch de kaart voor Apple Agenda")
    check(r(robin, allesAan) == .connector(agenda, vraag: robin), "Apple Agenda toegestaan: de app leest Apple Agenda")
    check(WerkAgenda.noemtApple(robin), "Outlook-agenda leest niet mee bij een vraag naar Apple Agenda")
    check(WerkAgenda.herken(robin, nu: nu) != nil, "(WerkAgenda zou hem anders wel pakken: daar zat de fout)")
    for z in ["Wat staat er morgen in mijn iCloud-agenda?", "What's in my Apple Calendar this week?", "Was steht in meinem Apple Kalender?", "check de agenda op mijn iPhone"] {
      check(r(z, allesUit) == .koppelEerst(agenda, oorspronkelijkeVraag: z), "Apple Agenda bij naam: \(z)", "\(String(describing: r(z, allesUit)))")
    }
    check(r("zet tandarts morgen om 10:00 in mijn apple agenda", allesUit) == nil, "iets in Apple Agenda zetten: geen kaart (Plannen doet het)")

    // 2. Agenda zonder naam.
    let week = "wat staat er deze week in mijn agenda?"
    check(r(week, allesUit) == .koppelEerst(agenda, oorspronkelijkeVraag: week), "agenda zonder naam, niets aan: kaart Apple Agenda")
    check(r(week, alleen(.dienst(.agenda))) == nil, "agenda zonder naam, Outlook aan: de gewone weg (Outlook)")
    check(r(week, alleen(agenda)) == .connector(agenda, vraag: week), "agenda zonder naam, Apple toegestaan: Apple Agenda (Outlook leest mee)")
    check(r("kijk even in mijn agenda", allesUit) == .koppelEerst(agenda, oorspronkelijkeVraag: "kijk even in mijn agenda"), "kijk even in mijn agenda")
    check(r("Wat staat er in mijn Outlook-agenda?", allesUit) == .koppelEerst(.dienst(.agenda), oorspronkelijkeVraag: "Wat staat er in mijn Outlook-agenda?"), "Outlook-agenda bij naam: Koppel Outlook-agenda")
    check(r("Wat staat er in mijn Google Agenda?", allesUit) == .koppelEerst(.dienst(.googleAgenda), oorspronkelijkeVraag: "Wat staat er in mijn Google Agenda?"), "Google Agenda bij naam: Koppel Google Agenda")

    // 3. Herinneringen.
    let h = "welke herinneringen heb ik nog open?"
    check(r(h, allesUit) == .koppelEerst(herinneringen, oorspronkelijkeVraag: h), "herinneringen: kaart")
    check(r(h, allesAan) == .connector(herinneringen, vraag: h), "herinneringen toegestaan: de app leest")
    check(r("herinner me morgen aan de vuilnis", allesUit) == nil, "een herinnering zetten: geen kaart")
    check(r("zet een herinnering om 8 uur", allesUit) == nil, "een herinnering zetten (2): geen kaart")

    // 4. Contacten.
    for z in ["wat is het nummer van Sanne?", "wanneer is mama jarig", "wie is er deze week jarig?", "What's the address of Tom?"] {
      check(r(z, allesUit) == .koppelEerst(contacten, oorspronkelijkeVraag: z), "Contacten: \(z)", "\(String(describing: r(z, allesUit)))")
      check(r(z, allesAan) == nil, "Contacten toegestaan: de gewone weg leest al: \(z)")
    }
    for z in ["wat is het nummer van de huisarts", "Wat is het telefoonnummer van Kapsalon Knipwerk in Ommen?", "wat is het adres van het Rijksmuseum"] {
      check(r(z, allesUit) == nil, "geen contactvraag: \(z)", "\(String(describing: r(z, allesUit)))")
    }

    // 5. Foto's.
    let f = "zoek de foto van mijn paspoort"
    check(r(f, allesUit) == .koppelEerst(fotos, oorspronkelijkeVraag: f), "Foto's: kaart")
    check(r(f, allesAan) == nil, "Foto's toegestaan: de gewone weg (FotoZoek)")
    check(r("zoek foto's van katten op internet", allesUit) == nil, "foto's op internet: geen kaart")
    check(r("maak een foto van een kat", allesUit) == nil, "een plaatje maken: geen kaart")

    // 6. Online diensten blijven de kaart Koppel <naam>.
    for (z, d) in [("Wat staat er nieuw in mijn Gmail?", ConnectorDoel.eenMailbox), ("Zoek mijn cv in Dropbox", .dienst(.dropbox)),
                   ("Welke pull requests wachten op mij?", .dienst(.github)), ("Wat staat er in mijn outlook?", .dienst(.outlook))] {
      check(r(z, allesUit) == .koppelEerst(d, oorspronkelijkeVraag: z), "online: \(z)", "\(String(describing: r(z, allesUit)))")
    }

    // 7. De kaart en de zin.
    let weigering = try! NSRegularExpression(pattern: #"\b(dat kan ik niet|kan ik niet|niet uitlezen|stuur .{0,20}mee|i can'?t|i cannot|kann ich nicht)\b"#, options: [.caseInsensitive])
    for s in Systeemtoegang.allCases {
      let k = KoppelKaartGegevens(doel: .systeem(s))
      check(k.titel == "Geef toegang tot \(s.naam)", "titel \(s.rawValue)", k.titel)
      check(k.knop == "Geef toegang", "knop \(s.rawValue)", k.knop)
      check(k.regel == KoppelKaartGegevens.ondertitel, "regel \(s.rawValue)")
      let i = KoppelKaartGegevens(doel: .systeem(s), naarInstellingen: true)
      check(i.knop == "Open Instellingen", "geweigerd: knop naar Instellingen \(s.rawValue)", i.knop)
      check(i.regel.contains("Instellingen"), "geweigerd: regel noemt Instellingen \(s.rawValue)")
      check(s.instellingen?.absoluteString.hasPrefix("x-apple.systempreferences:") == true, "paneel in Systeeminstellingen \(s.rawValue)")
      for z in [k.titel, k.regel, i.regel, k.gekoppeld, ChatRoute.koppelZin(.systeem(s)), ChatRoute.doorvraag(.systeem(s))] {
        check(weigering.firstMatch(in: z, range: NSRange(z.startIndex..., in: z)) == nil, "geen weigering: \(z)")
      }
    }
    check(!ChatRoute.geweigerd(.dienst(.dropbox)), "een online dienst wijst nooit naar Instellingen")

    // 8. Na toestemming gaat de vraag één keer opnieuw.
    KoppelWacht.zet(agenda, robin, nu: nu)
    check(KoppelWacht.neem(na: .dienst(.agenda), nu: nu) == nil, "KoppelWacht: Outlook neemt de vraag voor Apple Agenda niet")
    check(KoppelWacht.neem(na: agenda, nu: nu) == robin, "KoppelWacht: na toegang tot Apple Agenda de vraag")
    check(KoppelWacht.neem(na: agenda, nu: nu) == nil, "KoppelWacht: één keer")
    var gesteld = 0
    KoppelWacht.zet(agenda, robin, nu: nu)
    let u = await KoppelStroom.koppel(agenda, verbind: { gesteld += 1 }, isAan: { true })
    check(u == .gekoppeld(vraag: robin) && gesteld == 1, "toestemming gegeven: gekoppeld met de vraag", "\(u)")
    KoppelWacht.zet(agenda, robin, nu: nu)
    let nee = await KoppelStroom.koppel(agenda, verbind: { throw ConnectorFout.afgebroken }, isAan: { false })
    check(nee == .afgebroken && KoppelWacht.wachtOp(agenda), "nee tegen macOS: kaart blijft, vraag wacht")

    print("\ntoets-toegang (Mac): \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
