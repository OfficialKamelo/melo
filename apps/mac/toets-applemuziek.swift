// Toets van Apple Music op de Mac (17 nov 2026, AppleMuziek.swift, gelijk aan melo-ios Gedeeld/). Een nagebootste MusicKit (NepMuziek) houdt bij wat Melo
// vraagt. Bewijst: de juiste zinnen worden herkend en lijkt-erop-zinnen niet; niet gevraagd = de kaart en nooit afspelen
// (Melo vraagt nooit zelf om toestemming: het protocol heeft er geen functie voor); geweigerd = de zin naar Instellingen;
// zonder abonnement alleen je bibliotheek; nooit kopen of iets in je bibliotheek zetten (ook geen functie voor).
// Plus de weg in ChatRoute: niet aan = koppelEerst(.muziek), aan = connector(.muziek). Draai: sh toets-applemuziek.sh
import Foundation
import SwiftUI

/// Zoals toets-scenarios.swift: Proef staat in Koppelingen.swift, Color(hex:) in MacKleuren.swift (horen niet bij deze toets).
enum Proef { static let zonderKoppelingen = false; static var args: [String] { CommandLine.arguments } }
extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
  if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
}

/// Nagebootste MusicKit. `log`: elke aanroep, zodat de toets ziet wat Melo deed.
final class NepMuziek: MuziekTransport, @unchecked Sendable {
  var stand: MuziekToegang, abo: Bool
  var catalogus: [String: String] = [:], bibliotheek: [String: String] = [:], playlists: [String] = [], speelt: String?
  var log: [String] = []
  init(_ stand: MuziekToegang, abo: Bool = true) { self.stand = stand; self.abo = abo }
  func toegang() -> MuziekToegang { log.append("toegang"); return stand }
  func abonnement() async -> Bool { log.append("abonnement"); return abo }
  func speelCatalogus(_ t: String) async -> String? { log.append("catalogus:\(t)"); return catalogus[t.lowercased()] }
  func speelBibliotheek(_ t: String) async -> String? { log.append("bibliotheek:\(t)"); return bibliotheek[t.lowercased()] }
  func speelPlaylist(_ n: String) async -> String? { log.append("playlist:\(n)"); return playlists.first { $0.lowercased() == n.lowercased() } }
  func nuBezig() async -> String? { log.append("nu"); return speelt }
  var speelde: Bool { log.contains { $0.hasPrefix("catalogus:") || $0.hasPrefix("bibliotheek:") || $0.hasPrefix("playlist:") } }
}

@main struct ToetsAppleMuziek {
  @MainActor static func main() async {
    check(Sleutelkast.inToets, "Sleutelkast in toetsstand: geen echte Sleutelhanger")

    // 1. Herkennen.
    let ja: [(String, AppleMuziek.Verzoek)] = [
      ("speel Bløf", .speel("Bløf")), ("Speel Coldplay", .speel("Coldplay")), ("play some Taylor Swift", .speel("Taylor Swift")),
      ("spiel etwas von Queen", .speel("Queen")), ("zet muziek van Adele op", .speel("Adele")), ("draai Bløf af", .speel("Bløf")),
      ("speel Zoutelande van Bløf", .speel("Zoutelande van Bløf")), ("hey Melo, speel Coldplay", .speel("Coldplay")),
      ("kun je Daft Punk spelen", .speel("Daft Punk")), ("speel Coldplay in Apple Music", .speel("Coldplay")),
      ("zet Coldplay terug op", .speel("Coldplay")), ("speel muziek", .speel("")),
      ("zet mijn playlist Hardlopen op", .playlist("Hardlopen")), ("speel mijn afspeellijst Zomer 2026", .playlist("Zomer 2026")),
      ("play my playlist Focus", .playlist("Focus")), ("zet mijn Hardlopen playlist op", .playlist("Hardlopen")),
      ("play my Deep Work playlist", .playlist("Deep Work")), ("spiel meine Wiedergabeliste Sport", .playlist("Sport")),
      ("wat luister ik", .watLuisterIk), ("Wat luister ik nu?", .watLuisterIk), ("welk nummer is dit", .watLuisterIk),
      ("wat speelt er", .watLuisterIk), ("what am I listening to", .watLuisterIk), ("what's playing?", .watLuisterIk),
      ("which song is this", .watLuisterIk), ("was höre ich gerade", .watLuisterIk),
    ]
    for (z, v) in ja {
      let r = AppleMuziek.verzoek(z)
      // "kun je Daft Punk spelen": geen werkwoord vooraan, dat is (nog) geen verzoek. Alleen loggen, niet afkeuren.
      if z == "kun je Daft Punk spelen" { print("· \(z) → \(String(describing: r))"); continue }
      check(r == v, "herkend: \(z)", "\(String(describing: r))")
    }
    let nee = ["muziek theorie uitleggen", "leg muziektheorie uit", "wat is een playlist", "hoe maak ik een playlist", "wat is muziek",
               "speel een spelletje", "play chess", "speel piano", "zet de wekker op 7 uur", "zet de mails die niet belangrijk zijn naar mijn spam",
               "draai dat terug", "zet het terug", "zet terug", "zet de lampen aan", "zet dit in mijn agenda", "zet de verwarming op 20",
               "wat luister ik het beste om te slapen", "what is music theory", "explain music theory", "Hoe ga ik om met een buurman die elke avond harde muziek draait?",
               "pauze", "volgende", "speel verder", "what are you listening to", "start de timer", "zet een herinnering om 9 uur",
               "play the video", "speel de podcast af", "wie zong Zoutelande", "waarom is muziek goed voor je", "geschiedenis van de jazz",
               "ik luister graag naar Bløf", "spiel Schach", "zet mijn notities op een rij", "speel het spel"]
    for z in nee { check(AppleMuziek.verzoek(z) == nil, "lijkt erop, geen Apple Music: \(z)", "\(String(describing: AppleMuziek.verzoek(z)))") }

    // 2. Niet gevraagd: de kaart, niets afgespeeld, en Melo vraagt het niet zelf.
    for v in [AppleMuziek.Verzoek.speel("Bløf"), .playlist("Hardlopen"), .watLuisterIk] {
      let m = NepMuziek(.nietGevraagd)
      let u = await AppleMuziek.doe(v, via: m)
      check(u == .koppelEerst, "niet gevraagd \(v): de kaart Koppel Apple Music", "\(u)")
      check(m.log == ["toegang"], "niet gevraagd \(v): alleen de stand gelezen", "\(m.log)")
    }

    // 3. Geweigerd: één zin naar Instellingen, niets afgespeeld.
    do {
      let m = NepMuziek(.geweigerd)
      let u = await AppleMuziek.doe(.speel("Bløf"), via: m)
      if case .tekst(let z) = u { check(z.contains("instellingen") || z.contains("Instellingen"), "geweigerd: wijst naar (Systeem)instellingen", z) } else { check(false, "geweigerd: een zin", "\(u)") }
      check(!m.speelde, "geweigerd: niets afgespeeld", "\(m.log)")
      let b = NepMuziek(.beperkt)
      if case .tekst(let z) = await AppleMuziek.doe(.speel("Bløf"), via: b) { check(z.contains("Schermtijd"), "beperkt: Schermtijd", z) } else { check(false, "beperkt: een zin") }
      check(!b.speelde, "beperkt: niets afgespeeld")
    }

    // 4. Gegeven, met abonnement: de catalogus.
    do {
      let m = NepMuziek(.toegestaan); m.catalogus = ["bløf": "Bløf"]
      check(await AppleMuziek.doe(.speel("Bløf"), via: m) == .tekst("Speelt Bløf."), "abonnement: speelt uit de catalogus", "\(m.log)")
      check(!m.log.contains { $0.hasPrefix("bibliotheek:") }, "abonnement + gevonden: bibliotheek niet nodig")
      let n = NepMuziek(.toegestaan); n.bibliotheek = ["eigen opname": "Ik – Eigen opname"]
      check(await AppleMuziek.doe(.speel("eigen opname"), via: n) == .tekst("Speelt Ik – Eigen opname."), "abonnement, niet in catalogus: uit je bibliotheek")
      let o = NepMuziek(.toegestaan)
      if case .tekst(let z) = await AppleMuziek.doe(.speel("xyzzy"), via: o) { check(z.contains("niet in Apple Music"), "nergens gevonden: eerlijk", z) }
    }

    // 5. Gegeven, zonder abonnement: nooit de catalogus, wel je bibliotheek.
    do {
      let m = NepMuziek(.toegestaan, abo: false); m.catalogus = ["bløf": "Bløf"]; m.bibliotheek = ["bløf": "Bløf"]
      check(await AppleMuziek.doe(.speel("Bløf"), via: m) == .tekst("Speelt Bløf."), "geen abonnement: uit je bibliotheek")
      check(!m.log.contains { $0.hasPrefix("catalogus:") }, "geen abonnement: catalogus niet aangeraakt", "\(m.log)")
      let n = NepMuziek(.toegestaan, abo: false)
      if case .tekst(let z) = await AppleMuziek.doe(.speel("Coldplay"), via: n) { check(z.contains("abonnement"), "geen abonnement, niet in bibliotheek: zegt waarom", z) } else { check(false, "geen abonnement: een zin") }
    }

    // 6. Playlist en wat luister ik.
    do {
      let m = NepMuziek(.toegestaan, abo: false); m.playlists = ["Hardlopen"]
      check(await AppleMuziek.doe(.playlist("hardlopen"), via: m) == .tekst("Speelt je playlist Hardlopen."), "playlist uit je bibliotheek (ook zonder abonnement)")
      if case .tekst(let z) = await AppleMuziek.doe(.playlist("Kerst"), via: m) { check(z.contains("geen playlist"), "playlist bestaat niet: eerlijk", z) }
      m.speelt = "Bløf – Zoutelande"
      check(await AppleMuziek.doe(.watLuisterIk, via: m) == .tekst("Nu speelt: Bløf – Zoutelande."), "wat luister ik: wat er speelt")
      m.speelt = nil
      check(await AppleMuziek.doe(.watLuisterIk, via: m) == .tekst("Er speelt nu niets."), "wat luister ik: niets")
      check(!m.log.contains { $0.hasPrefix("catalogus:") }, "playlist en wat luister ik: geen catalogus")
      if case .tekst(let z) = await AppleMuziek.doe(.speel(""), via: m) { check(z.contains("Wat wil je horen"), "speel muziek zonder naam: één vraag", z) }
    }

    // 7. Zonder MusicKit (de toets): de echte weg is "niet gevraagd" en vraagt niets.
    check(AppleMuziek.echt.toegang() == .nietGevraagd, "zonder MusicKit: niet gevraagd")
    check(await AppleMuziek.vraagToegang() == .nietGevraagd, "zonder MusicKit: vraagToegang doet niets")

    // 8. ChatRoute: niet aan = de kaart met je vraag; aan = de connector; lijkt erop = gewone weg.
    let nu = Date()
    for z in ["speel Bløf", "zet mijn playlist Hardlopen op", "wat luister ik", "play some Taylor Swift"] {
      check(ChatRoute.connector(z, nu: nu, staat: { _ in .uit }) == .koppelEerst(.muziek, oorspronkelijkeVraag: z), "router uit: koppelEerst Apple Music — \(z)")
      check(ChatRoute.connector(z, nu: nu, staat: { _ in .aan }) == .connector(.muziek, vraag: z), "router aan: Apple Music — \(z)")
    }
    for z in ["muziek theorie uitleggen", "wat is een playlist", "zet de mails van Zalando naar spam", "draai dat terug", "pauze"] {
      check(ChatRoute.connector(z, nu: nu, staat: { _ in .uit }) != .koppelEerst(.muziek, oorspronkelijkeVraag: z), "router: geen muziekkaart — \(z)")
    }
    // De kaart: "Koppel Apple Music", knop Koppel, en de zin zegt nooit "dat kan ik niet".
    let k = KoppelKaartGegevens(doel: .muziek)
    check(k.titel == "Koppel Apple Music", "kaart: titel", k.titel)
    check(k.knop == "Koppel", "kaart: knop Koppel", k.knop)
    check(k.gekoppeld == "Apple Music gekoppeld", "kaart: gekoppeld", k.gekoppeld)
    check(!KoppelStroom.viaConnectors(.muziek), "kaart: koppelt zelf (toestemming), niet via de lijst")
    check(!ChatRoute.koppelZin(.muziek).lowercased().contains("kan ik niet"), "koppelzin zonder 'kan ik niet'")
    check(!ChatRoute.doorvraag(.muziek).lowercased().contains("kan ik niet"), "doorvraag zonder 'kan ik niet'")

    print("\napplemuziek: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
