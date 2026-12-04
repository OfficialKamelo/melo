// Toets punt 7 (2 dec 2026): Bronsteun knipt geen antwoorden uit de kluis (iPhone). Aparte toetsschrijver
// (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht. Bij een feitelijke vraag leest de app eerst een bron (g.bronnen) en
// kijkt daarna elke zin na (Bronsteun.nagekeken). Komt het antwoord uit de kluis (Gesprek.kluisAntwoord + kluisAan), dan niet
// nakijken: de kluis kreeg de passages al mee, en haar antwoord komt ongeknipt aan (geen eerlijke zin, geen bronregel, niets weg).
// Met het echte Gesprek (Gedeeld/MeloGesprek.swift, -D MELO_TOETS); kluis en bron zijn nep-haken die tellen. Geen model, geen
// netwerk, geen simulator, geen scherm. Willekeurige invoer: zaad in de uitslag; opnieuw met WILLEKEUR_ZAAD=<zaad>.
import Foundation

final class Teller: @unchecked Sendable {
  private let slot = NSLock()
  private var _vragen: [String] = []
  var vragen: [String] { slot.withLock { _vragen } }
  func noteer(_ v: String) { slot.withLock { _vragen.append(v) } }
}

@main @MainActor struct ToetsKluisbron {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ extra: String = "") {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
  }
  static func wacht(_ g: Gesprek, max: Double) async {
    let t0 = Date()
    try? await Task.sleep(for: .milliseconds(50))
    while g.bezig, Date().timeIntervalSince(t0) < max { try? await Task.sleep(for: .milliseconds(50)) }
  }

  // Verzonnen passages over de proeftijd (geen echte bron opgehaald).
  static let passagesNL = [
    "Bij een tijdelijk contract van 6 maanden of korter is een proeftijd niet toegestaan. Bij een tijdelijk contract van langer dan 6 maanden en korter dan 2 jaar mag de proeftijd maximaal 1 maand zijn.",
    "Bij een vast contract of een tijdelijk contract van 2 jaar of langer mag de proeftijd maximaal 2 maanden duren. De proeftijd moet schriftelijk zijn afgesproken en geldt voor werkgever en werknemer allebei.",
  ]
  static let passagesEN = [
    "For a temporary contract of 6 months or less a probation period is not allowed. For a temporary contract longer than 6 months and shorter than 2 years the probation period may be at most 1 month.",
    "For a permanent contract or a temporary contract of 2 years or longer the probation period may last at most 2 months. The probation period must be agreed in writing and applies to both employer and employee.",
  ]
  static func pakket(_ o: Feitvraag.Onderwerp, _ passages: [String]) -> Bronpakket {
    Bronpakket(soort: .gelezen, onderwerp: o, passages: passages, adres: "https://www.rijksoverheid.nl/voorbeeld-proeftijd", titel: "Proeftijd", via: "vaste pagina")
  }

  /// Eén vraag door het echte Gesprek: de bron-haak geeft `p`, de kluis-haak geeft `antwoord`.
  static func draai(vraag: String, antwoord: String, pakket p: @escaping (Feitvraag.Onderwerp) -> Bronpakket)
      async -> (laatste: String, kluis: [String], bron: Int, aantal: Int) {
    let kluis = Teller()
    var bron = 0
    Gesprek.kluisAan = { true }
    Gesprek.kluisAntwoord = { v, _, _ in kluis.noteer(v); return antwoord }
    let g = Gesprek(instructies: "toets")
    g.schrijfstijl = true
    g.bronnen = { _, o in bron += 1; return p(o) }
    g.stel(vraag)
    await wacht(g, max: 15)
    return (g.berichten.last?.tekst ?? "", kluis.vragen, bron, g.berichten.count)
  }

  static func main() async {
    defer { Gesprek.kluisAntwoord = nil }
    Gesprek.kluisWacht = 15

    let vraagNL = "Hoe lang mag de proeftijd zijn bij een tijdelijk contract van een jaar?"
    let vraagEN = "How long can the probation period be for a temporary one-year contract in the Netherlands?"

    print("0. De opzet klopt (anders bewijst de toets niets)")
    let oNL = Feitvraag.onderwerp(vraagNL), oEN = Feitvraag.onderwerp(vraagEN)
    check(oNL != nil, "de Nederlandse vraag heeft een onderwerp", "\(oNL?.id ?? "nil")")
    check(oEN != nil, "de Engelse vraag heeft een onderwerp", "\(oEN?.id ?? "nil")")
    check(Feitvraag.vraagTerug(vraagNL, onderwerp: oNL, taal: "nl") == nil, "geen vraag terug (nl)")
    check(Feitvraag.vraagTerug(vraagEN, onderwerp: oEN, taal: "en") == nil, "geen vraag terug (en)")
    guard let oNL, let oEN else { print("\n\(goed) goed, \(fout) fout"); exit(1) }

    let verzonnenNL = "De proeftijd mag bij elk contract 6 maanden duren. Je werkgever moet je in die tijd 300 euro extra betalen."
    let verzonnenEN = "The probation period may last 6 months for every contract. Your employer must pay you 300 euros extra during that time."
    let geknipt = Bronsteun.nagekeken(verzonnenNL, pakket: pakket(oNL, passagesNL), vraag: vraagNL, taal: "nl")
    check(geknipt.weg > 0 && geknipt.tekst != verzonnenNL, "zonder kluis zou Bronsteun.nagekeken dit antwoord knippen", geknipt.tekst.debugDescription)
    let gekniptEN = Bronsteun.nagekeken(verzonnenEN, pakket: pakket(oEN, passagesEN), vraag: vraagEN, taal: "en")
    check(gekniptEN.weg > 0 && gekniptEN.tekst != verzonnenEN, "ook in het Engels", gekniptEN.tekst.debugDescription)

    print("1. Antwoord uit de kluis met een feit dat niet in de passages staat: ongeknipt")
    do {
      let r = await draai(vraag: vraagNL, antwoord: verzonnenNL) { pakket($0, passagesNL) }
      check(r.bron == 1, "de bron is gelezen (g.bronnen één keer)", "\(r.bron)×")
      check(r.kluis.count == 1, "de kluis één keer gevraagd", "\(r.kluis.count)×")
      check(r.kluis.first.map { $0.contains(passagesNL[0].prefix(60)) } == true, "de kluis kreeg de passages mee")
      check(r.laatste == verzonnenNL, "het laatste bericht is precies het antwoord van de kluis", r.laatste.debugDescription)
      for z in ["niet duidelijk in de bron terugvinden", "niet in de bron terugvinden", "niet in een bron kunnen nakijken", "Bron: "] {
        check(!r.laatste.contains(z), "geen \"\(z)\"")
      }
      check(r.aantal == 2, "twee berichten (vraag en antwoord)", "\(r.aantal)")
    }

    print("2. Engels")
    do {
      let r = await draai(vraag: vraagEN, antwoord: verzonnenEN) { pakket($0, passagesEN) }
      check(r.kluis.count == 1 && r.bron == 1, "bron gelezen, kluis één keer", "bron \(r.bron)×, kluis \(r.kluis.count)×")
      check(r.laatste == verzonnenEN, "precies het antwoord van de kluis", r.laatste.debugDescription)
      check(!r.laatste.contains("couldn't find") && !r.laatste.contains("left out a part") && !r.laatste.contains("Source: "), "geen eerlijke zin of bronregel")
    }

    print("3. Randgevallen")
    do {
      // Een deel met steun, een deel zonder: zonder kluis "Een deel kon ik niet…"; met kluis alles.
      let gemengd = "Bij een tijdelijk contract van langer dan 6 maanden en korter dan 2 jaar mag de proeftijd maximaal 1 maand zijn. Daarnaast krijg je in je proeftijd altijd 50 euro reiskosten per week."
      let r = await draai(vraag: vraagNL, antwoord: gemengd) { pakket($0, passagesNL) }
      check(r.laatste == gemengd, "deels gesteund: niets weggelaten", r.laatste.debugDescription)
    }
    do {
      // Een bron die niet gelezen kon worden: zonder kluis "Dit heb ik niet in een bron kunnen nakijken…"; met kluis niets erbij.
      let r = await draai(vraag: vraagNL, antwoord: verzonnenNL) { Bronpakket(soort: .nietNagekeken(reden: "netwerk"), onderwerp: $0) }
      check(r.laatste == verzonnenNL, "bron niet gelezen: geen regel \"niet in een bron kunnen nakijken\" erbij", r.laatste.debugDescription)
    }
    do {
      // Een lang antwoord met lijstpunten en regels.
      let lang = (1...12).map { "- Punt \($0): je werkgever moet je na \($0 + 2) weken \($0 * 37) euro terugbetalen." }.joined(separator: "\n")
      let r = await draai(vraag: vraagNL, antwoord: lang) { pakket($0, passagesNL) }
      check(r.laatste == lang, "lang antwoord met 12 lijstpunten: ongeknipt", String(r.laatste.prefix(120)).debugDescription)
    }
    do {
      // Kort: een kaal "Nee." gevolgd door een feit zonder steun.
      let kort = "Nee. Een proeftijd is bij een jaarcontract nooit toegestaan."
      let r = await draai(vraag: vraagNL, antwoord: kort) { pakket($0, passagesNL) }
      check(r.laatste == kort, "kort \"Nee.\"-antwoord: ongeknipt", r.laatste.debugDescription)
    }

    print("4. Willekeurig: verzonnen bedragen en termijnen blijven ongeknipt")
    let zaad = ProcessInfo.processInfo.environment["WILLEKEUR_ZAAD"].flatMap(UInt64.init) ?? UInt64.random(in: 1...UInt64(Int32.max))
    var k = Kans(zaad)
    let aantal = ProcessInfo.processInfo.environment["WILLEKEUR_AANTAL"].flatMap(Int.init).map { min($0, 60) } ?? 15
    let onderwerpen = ["je werkgever", "de verhuurder", "de kantonrechter", "het UWV", "je werknemer"]
    let werkwoorden = ["moet je", "mag je", "hoeft je niet", "kan je"]
    let dingen = ["euro terugbetalen", "dagen vrij geven", "maanden doorbetalen", "procent loon geven"]
    var misNa: String?
    for i in 1...aantal {
      let n = k.geheel(1...4)
      var zinnen: [String] = []
      for _ in 0..<n {
        let o = k.kies(onderwerpen)
        zinnen.append("\(o.prefix(1).uppercased())\(o.dropFirst()) \(k.kies(werkwoorden)) \(k.geheel(7...999)) \(k.kies(dingen)).")
      }
      let scheiding = k.kies([" ", "\n", "\n\n"])
      let a = zinnen.joined(separator: scheiding)
      let r = await draai(vraag: vraagNL, antwoord: a) { pakket($0, passagesNL) }
      if r.laatste != a { misNa = "poging \(i): \(a.debugDescription) werd \(r.laatste.debugDescription)"; break }
    }
    check(misNa == nil, "\(aantal) willekeurige antwoorden komen precies zo aan (zaad \(zaad))", misNa ?? "")

    Gesprek.kluisAntwoord = nil
    print("\n\(goed) goed, \(fout) fout (zaad \(zaad); opnieuw: WILLEKEUR_ZAAD=\(zaad))")
    exit(fout == 0 ? 0 : 1)
  }
}
