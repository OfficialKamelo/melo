// Toets voor af-mac (8 nov 2026): wat de Mac van de iPhone kreeg, zonder model en zonder netwerk.
// - Herstel bij heropenen (zoals ronde 1 B op de iPhone): bestand terug nadat de tijdelijke map leeg is, versleuteld bewaard,
//   klaar-kaart als momentopname, id's, oud bestand zonder de nieuwe velden, ontbrekend bestand, opruimen.
// - Treinvraag: naar NS, niet naar reizen of openingstijden (ronde 1 C op de iPhone).
// - NS via de relay: wat er weggaat (alleen het pad, geen sleutel) en welke zin een fout wordt.
// - Kapen: zinnen uit de bestaande toetsen gaan niet ineens naar reizen, openingstijden of een bestand (ZINNEN=<bestand>).
// sh toets-af.sh. Schrijft alleen in een tijdelijke map (Kluis.map), nooit in de map van Melo.
import Foundation
import CryptoKit

@main struct ToetsAf {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam) } }

  @MainActor static func main() {
    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("melo-toets-af-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    let k = SymmetricKey(size: .bits256)
    Kluis.map = tmp; Kluis.sleutel = { k }; Kluis.vergeetSleutel = {}
    defer { try? FileManager.default.removeItem(at: tmp) }

    herstel(k)
    trein()
    plaatje()
    ns()
    kapen()
    print("toets-af: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }

  // MARK: herstel

  @MainActor static func herstel(_ k: SymmetricKey) {
    let gesprek = UUID()
    // Een antwoord met een pdf en een klaar-kaart.
    let f = try! Bestanden.maak(.pdf, tekst: "**Boodschappen**\n\n• melk\n• brood\n• kaas", vraag: "maak er een pdf van")
    var antwoord = Msg(me: false, text: "Hier is je pdf.")
    antwoord.bestand = f
    var afspraak = Vorm(soort: .afspraak); afspraak.titel = "Tandarts"; afspraak.begin = Date(timeIntervalSince1970: 1_794_000_000)
    var klaar = Msg(me: false, text: "Staat in Agenda: Tandarts.")
    klaar.klaar = [afspraak]; klaar.klaarOp = Date(timeIntervalSince1970: 1_793_000_000)
    var reis = Msg(me: false, text: "Ik heb je reis naar Barcelona klaargezet.")
    reis.reizen = Reizen.herken("Plan een weekend Barcelona van 14 tot 16 november met z'n tweeën").map(Reizen.kaarten) ?? []
    let msgs = [Msg(me: true, text: "boodschappenlijst"), antwoord, Msg(me: true, text: "tandarts vrijdag 15:00"), klaar,
                Msg(me: true, text: "Plan een weekend Barcelona"), reis]
    let bewaard = BewaardGesprek(id: gesprek, zonderOverJou: false, berichten: msgs.map { Chat.bewaard($0, gesprek: gesprek) })
    check(bewaard.berichten.map(\.id) == msgs.map(\.id), "elk bericht bewaart zijn id")
    check(bewaard.berichten[1].bestand?.naam == f.url.lastPathComponent, "het bestand staat bij het bericht")
    let kopie = Bijlagen.plek(bewaard.berichten[1].bestand!, gesprek: gesprek, bericht: antwoord.id)
    let ruw = (try? Data(contentsOf: kopie)) ?? Data()
    check(!ruw.isEmpty && ruw.range(of: Data("%PDF".utf8)) == nil, "de kopie is versleuteld (geen %PDF erin)")
    let rechten = (try? FileManager.default.attributesOfItem(atPath: kopie.path)[.posixPermissions] as? Int) ?? 0
    check(rechten == 0o600, "de kopie is alleen voor jou (600)")
    check(!reis.reizen.isEmpty && bewaard.berichten[5].reizen == reis.reizen, "de reiskaarten gaan mee")

    // Door gesprekken.kamelo heen: coderen en weer lezen.
    let data = try! JSONEncoder().encode([bewaard])
    let terug = try! JSONDecoder().decode([BewaardGesprek].self, from: data)[0]
    // De tijdelijke map leeg, zoals na een herstart of na een dag.
    try? FileManager.default.removeItem(at: Bestanden.map)
    let open = terug.berichten.map { Chat.msg(uit: $0, gesprek: gesprek) }
    check(open.map(\.id) == msgs.map(\.id), "na heropenen dezelfde id's")
    if let g = open[1].bestand {
      let d = (try? Data(contentsOf: g.url)) ?? Data()
      check(d.starts(with: Data("%PDF".utf8)), "de pdf is terug en opent (tijdelijke map was leeg)")
      check(g.soort == .pdf && g.url.lastPathComponent == f.url.lastPathComponent, "zelfde naam en soort")
    } else { check(false, "de pdf is terug") }
    check(open[3].klaarUitBewaard && open[3].klaarOp == klaar.klaarOp && open[3].klaar?.first?.titel == "Tandarts",
          "klaar-kaart als momentopname, met het tijdstip van toen")
    check(open[5].reizen == reis.reizen, "reiskaarten terug")

    // Een oud bestand van vóór 8 nov (zonder id, bestand, klaar): leest gewoon.
    let oud = #"[{"id":"\#(UUID().uuidString)","zonderOverJou":false,"berichten":[{"me":true,"tekst":"hoi"},{"me":false,"tekst":"Hallo"}]}]"#
    let oudG = try? JSONDecoder().decode([BewaardGesprek].self, from: Data(oud.utf8))
    check(oudG?.first?.berichten.count == 2 && oudG?.first?.berichten[1].bestand == nil, "oud gesprek zonder de nieuwe velden leest")

    // Kopie weg: een zin in plaats van een kapotte kaart.
    try? FileManager.default.removeItem(at: Bestanden.map)
    try? FileManager.default.removeItem(at: kopie)
    let weg = Chat.msg(uit: terug.berichten[1], gesprek: gesprek)
    check(weg.bestand == nil && weg.bestandWeg?.contains(f.url.lastPathComponent) == true, "ontbrekend bestand: een zin, geen kaart")

    // Opruimen: een gesprek dat er niet meer is, gaat met zijn bestanden weg.
    _ = Chat.bewaard(antwoord, gesprek: gesprek)
    check(FileManager.default.fileExists(atPath: Bijlagen.map(gesprek: gesprek).path), "map van het gesprek bestaat")
    Bijlagen.ruimOp(gesprekken: [])
    check(!FileManager.default.fileExists(atPath: Bijlagen.map(gesprek: gesprek).path), "gesprek weg: zijn bestanden ook")
    // Met een andere sleutel opent de kopie niet (nieuwe Mac zonder sleutel).
    _ = Chat.bewaard(antwoord, gesprek: gesprek)
    try? FileManager.default.removeItem(at: Bestanden.map)
    let ander = Bijlagen.open(bewaard.berichten[1].bestand!, gesprek: gesprek, bericht: antwoord.id, sleutel: SymmetricKey(size: .bits256))
    check(ander == nil, "met een andere sleutel niet te openen")
    // Vergeet alles haalt de bijlagen mee weg.
    Kluis.wis()
    check(!FileManager.default.fileExists(atPath: Bijlagen.map.path), "Vergeet alles wist de bijlagen")
  }

  // MARK: trein

  static func trein() {
    for t in ["Hoe laat gaat de trein van Utrecht naar Amsterdam?", "Wanneer vertrekt de trein van Leiden naar Den Haag om 8 uur?",
              "Hoe laat gaat de trein naar Utrecht vanaf Amsterdam Centraal?", "Zijn er storingen bij de NS?"] {
      check(Reizen.herken(t) == nil && NS.herken(t) != nil, "treinvraag naar NS: \(t)")
      check(Chat.isTreinvraag(t) && Chat.openingstijdenTerm(t) == nil && Chat.reis(t) == nil, "treinvraag niet naar openingstijden of reizen: \(t)")
    }
    check(Reizen.herken("Plan een weekend Parijs met de trein van 5 tot 7 december") != nil, "een reis met de trein blijft bij Reizen")
    check(Chat.openingstijdenTerm("Tot hoe laat is de HEMA in Utrecht open?") != nil, "openingstijden blijven werken")
    check(Chat.openingstijdenTerm("Hoe laat gaat de bakker open?") != nil, "\"hoe laat gaat de bakker open\" is openingstijden")
    check(Chat.openingstijdenTerm("Wanneer is de HEMA in Utrecht open?") != nil, "\"wanneer is de HEMA open\" is openingstijden")
    for t in ["Wanneer is het Rijksmuseum geopend?", "When did the Rijksmuseum open?", "wanneer is Sanne jarig", "Hoe laat is het nu in Tokio?", "remind me in 2 hours to call mom", "wann hat Mutter Geburtstag"] {
      check(Chat.openingstijdenTerm(t) == nil, "geen openingstijden: \(t)")
    }
    check(Chat.reis("Hoe wordt het weer dit weekend in Den Haag?") == nil, "het weer is geen reis")
    check(Chat.reis("Reserveer een tafel bij De Kas vrijdag om half 8 voor 4") != nil, "een tafel reserveren blijft een reis")
  }

  // MARK: plaatjes (na de merge van plaatjes, 8 nov)

  static func plaatje() {
    for t in ["Hoe voeg ik dat laatste toe, de afbeeldingen?", "How do I add images?", "Kun je screenshots lezen?"] {
      check(PlaatjeWens.geenOpdracht(t), "geen plaatje maken bij een vraag óver afbeeldingen: \(t)")
    }
    for t in ["Maak een plaatje van een kat op een surfplank", "Teken een vuurtoren bij storm", "Hoe ziet een okapi eruit?"] {
      check(!PlaatjeWens.geenOpdracht(t), "een echte vraag om een plaatje blijft: \(t)")
    }
  }

  // MARK: NS

  static func ns() {
    let r = NS.verzoek("/v2/departures?station=UT&maxJourneys=8")
    let body = (try? JSONSerialization.jsonObject(with: r.httpBody ?? Data())) as? [String: String]
    check(r.url?.absoluteString == "https://zoek.kamelo.eu/ns-mac" && r.httpMethod == "POST", "NS gaat naar zoek.kamelo.eu/ns-mac")
    check(body == ["pad": "/v2/departures?station=UT&maxJourneys=8"], "alleen het pad gaat mee")
    check(r.value(forHTTPHeaderField: "Ocp-Apim-Subscription-Key") == nil && r.value(forHTTPHeaderField: "Cookie") == nil, "geen sleutel, geen cookie")
    check(Bundle.main.object(forInfoDictionaryKey: "NSSleutel") == nil, "geen NSSleutel in de bundel")
    check(NS.klaar, "NS is klaar zonder sleutel (via de relay)")
    func code(_ s: Int, _ j: String) -> String? { if case .dienst(let c)? = NS.fout(status: s, data: Data(j.utf8), viaRelay: true) { return c }; return nil }
    check(code(404, #"{"fout":"niet gevonden"}"#) == "ns-mac-nog-niet", "404: /ns-mac staat nog niet live")
    check(code(503, #"{"fout":"ns-sleutel"}"#) == "ns-mac-nog-niet", "503 zonder sleutel op de relay: ook nog niet")
    check(code(429, #"{"fout":"even wachten"}"#) == "429", "429: even wachten")
    check(code(504, #"{"fout":"ns-traag"}"#) == "ns-traag", "504: NS traag")
    check(code(502, #"{"fout":"ns","status":500}"#) == "ns-500", "502: fout van NS met status")
    check(NS.fout(status: 200, data: Data("{}".utf8), viaRelay: true) == nil, "200: geen fout")
    let zin = Connectors.foutZin(.ns, fout: ConnectorFout.dienst("ns-mac-nog-niet"))
    check(zin == NS.nogNiet && zin.contains("nog niet"), "eerlijke zin: treinen werken op de Mac nog niet")
    check(Connectors.foutZin(.ns, fout: ConnectorFout.dienst("ns-traag")).contains("NS-app"), "NS traag: een zin met een vervolgstap")
    check(!Connectors.foutZin(.ns, fout: ConnectorFout.dienst("429")).isEmpty, "429: een zin")
  }

  // MARK: kapen

  /// Zinnen uit de bestaande Mac-toetsen (toets-af.sh haalt ze eruit). Ze mochten vóór 8 nov niet naar reizen of
  /// openingstijden; de iPhone deed hetzelfde met 691 zinnen. Een bestand vragen mag alleen als de zin dat ook echt vraagt.
  static func kapen() {
    guard let pad = ProcessInfo.processInfo.environment["ZINNEN"], let tekst = try? String(contentsOfFile: pad, encoding: .utf8) else {
      print("(kapen overgeslagen: geen ZINNEN)"); return
    }
    let zinnen = Set(tekst.split(separator: "\n").map(String.init).filter { $0.count >= 8 && $0.contains(" ") })
    var reis: [String] = [], open: [String] = []
    // Echte vragen voor reizen of openingstijden die toevallig in een andere toets staan.
    let echt: Set<String> = ["Vlucht naar Londen", "Hoe laat gaat de bakker open?"]
    var typkaart = 0
    for z in zinnen.sorted() {
      // Een zekere typkaart pakt de zin al bij ↩ (App.swift, voegVormToe); die komt niet bij reizen of openingstijden.
      if Vormen.herken(z, nu: Date())?.zeker == true { typkaart += 1; continue }
      if echt.contains(z) { continue }
      if Chat.reis(z) != nil { reis.append(z) }
      if Chat.openingstijdenTerm(z) != nil { open.append(z) }
    }
    print("  (\(typkaart) zinnen worden al een typkaart)")
    for z in reis { print("  reis: \(z)") }
    for z in open { print("  open: \(z)") }
    check(reis.isEmpty, "geen van de \(zinnen.count) bestaande zinnen wordt een reis (\(reis.count))")
    check(open.isEmpty, "geen van de \(zinnen.count) bestaande zinnen wordt openingstijden (\(open.count))")
  }
}
