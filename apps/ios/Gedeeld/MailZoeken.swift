// Zoeken in je eigen mail (18 nov 2026: "dit moet allemaal werken... zonder fouten").
// De mailbox zoekt zelf (Graph $search, Gmail q, IMAP UID SEARCH): afzender én elk woord van het onderwerp. Vindt die niets,
// dan zoekt Melo breder en zet de mails op volgorde van betekenis: eerst woorden en verwante woorden (altijd), daarna
// EmbeddingGemma als die geladen is (MailZoeken.inbedder, gezet door de app via de modelbeheerder). Zonder EmbeddingGemma
// alleen woorden; nooit een verzonnen treffer: wat niet past, laat Melo weg en dat zegt hij eerlijk.
// Alles op het toestel. De mailbox krijgt alleen de zoekwoorden die jij typte, geen verwante woorden en geen vectoren.
import Foundation

enum MailZoeken {
  /// Vectoren voor teksten, of nil als EmbeddingGemma er nu niet is (laadt nog, geheugendruk, App Store-versie).
  /// `vraag`: true voor de zoekvraag, false voor de mails (EmbeddingGemma gebruikt voor beide een eigen voorzetsel).
  nonisolated(unsafe) static var inbedder: (@Sendable ([String], _ vraag: Bool) async -> [[Float]]?)?

  /// Vanaf deze cosinus telt een mail als "gaat hierover" als er geen enkel zoekwoord in staat. Gemeten 18 nov op de Mac met
  /// EmbeddingGemma 300M 4bit (5d9ef07, 768 dims), 50 mails, 40 vragen op betekenis en 15 zonder passende mail
  /// (mailzoek-werk/meting/UITSLAG-MEETING.txt): de goede mail staat 40/40 in de top 3; bij 0,46 houdt Melo 20/40 goede,
  /// 2 verkeerde en 0/15 bij vragen zonder passende mail (hoogste daar 0,427). 0,60 hield maar 1/40. 4,2 ms per vraag,
  /// 50 mails ~60 ms (warm). Liever een mail missen dan een verkeerde tonen; de verwante woorden vangen de rest.
  nonisolated(unsafe) static var drempel: Float = 0.46
  /// Een mail op betekenis telt alleen als hij ook dicht bij de beste ligt (geen lange staart van halve treffers).
  static let marge: Float = 0.06

  static let stopwoorden: Set<String> = ["de", "het", "een", "the", "a", "an", "die", "der", "das", "den", "dem", "ein", "eine", "mijn", "m'n", "mn", "my",
    "mein", "meine", "van", "from", "von", "over", "about", "über", "en", "and", "und", "of", "or", "in", "op", "on", "voor", "for", "met", "with", "mit",
    "naar", "to", "nach", "aan", "at", "bij", "uit", "is", "was", "dat", "this", "that", "deze", "dit", "je", "jouw", "your"]

  /// De zoekwoorden uit een onderwerp: los, zonder lidwoorden, aanhalingstekens of leestekens; hooguit vier.
  static func termen(_ over: String?) -> [String] {
    guard let over else { return [] }
    let woorden = over.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" }).map {
      String($0).trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?\"“”'()[]{}"))
    }.filter { !$0.isEmpty && !stopwoorden.contains($0.lowercased()) }
    return Array(woorden.prefix(4))
  }
  static func zonderAanhaling(_ s: String) -> String { s.replacingOccurrences(of: "\"", with: "") }

  /// Woorden die vaak hetzelfde bedoelen. Alleen voor de volgorde op het toestel; de mailbox krijgt ze ook als losse
  /// extra zoekvraag (hooguit drie) als jouw eigen woord niets vond.
  static let verwant: [String: [String]] = {
    let vlucht = ["vlucht", "vluchten", "boeking", "booking", "e-ticket", "ticket", "instapkaart", "boarding", "pnr", "vertrek", "flight", "inchecken", "check-in", "reservering"]
    let factuur = ["factuur", "rekening", "nota", "invoice", "betaling", "factuurnummer", "receipt", "bon", "rechnung"]
    let contract = ["contract", "overeenkomst", "abonnement", "voorwaarden", "verlenging", "agreement", "vertrag"]
    let tickets = ["tickets", "ticket", "kaartjes", "kaartje", "e-ticket", "toegangsbewijs", "entree", "bestelling"]
    let hotel = ["hotel", "booking", "reservering", "boeking", "verblijf", "check-in", "accommodatie", "kamer"]
    let huur = ["huur", "verhuurder", "huurprijs", "huurverhoging", "woning", "borg", "huurovereenkomst"]
    let bestelling = ["bestelling", "order", "besteld", "verzonden", "levering", "bezorging", "pakket", "orderbevestiging"]
    let retour = ["retour", "retourneren", "terugsturen", "retourlabel", "terugbetaling", "refund"]
    let offerte = ["offerte", "prijsopgave", "quote", "aanbod", "kostenraming", "begroting"]
    let belasting = ["aanslag", "belasting", "aangifte", "belastingdienst", "beschikking", "toeslag"]
    let storing = ["storing", "onderhoud", "uitval", "outage"]
    let loon = ["loonstrook", "salarisstrook", "salaris", "loon", "payslip", "jaaropgave", "jaaropgaaf"]
    // Volgorde telt: de mailbox krijgt de eerste drie verwante woorden als extra zoekvraag (jaarafrekening vóór stroom).
    let energie = ["stroomrekening", "energierekening", "jaarafrekening", "termijnbedrag", "stroom", "energie", "gas", "vattenfall", "eneco", "essent"]
    let apk = ["keuring", "apk", "apk-herinnering", "autokeuring", "rdw"]
    let polis = ["polis", "verzekering", "polisblad", "dekking", "premie"]
    let code = ["boekingsnummer", "boekingscode", "reserveringsnummer", "pnr", "bevestiging", "boeking", "booking"]
    let bevestiging = ["bevestiging", "bevestigd", "confirmation", "confirmed", "orderbevestiging", "boekingsbevestiging"]
    var uit: [String: [String]] = [:]
    for groep in [vlucht, factuur, contract, tickets, hotel, huur, bestelling, retour, offerte, belasting, storing, loon, energie, apk, polis, code, bevestiging] {
      for w in groep { uit[w, default: []] += groep.filter { $0 != w && !(uit[w] ?? []).contains($0) } }
    }
    return uit
  }()

  /// Klein, zonder accenten: "Privé" en "prive" zijn hetzelfde woord.
  static func plat(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil) }

  /// Komt het woord voor (ook als begin van een langer woord: "huur" in "huurverhoging", "factuur" in "factuurnummer")?
  static func bevat(_ tekst: String, _ woord: String) -> Bool {
    let w = plat(woord)
    guard w.count >= 2 else { return false }
    let woorden = tekst.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" && $0 != "@" && $0 != "." })
    return woorden.contains { let x = plat(String($0)).trimmingCharacters(in: CharacterSet(charactersIn: ".")); return x == w || (w.count >= 4 && x.hasPrefix(w)) }
  }

  /// Hoe goed een mail bij de woorden past: 1 per eigen zoekwoord, 0,6 als alleen een verwant woord erin staat.
  static func woordScore(_ m: Outlook.Mail, termen: [String]) -> Double {
    guard !termen.isEmpty else { return 0 }
    let tekst = m.van + " " + m.adres + " " + m.onderwerp + " " + m.stukje
    var som = 0.0
    for t in termen {
      if bevat(tekst, t) { som += 1 } else if (verwant[plat(t)] ?? []).contains(where: { bevat(tekst, $0) }) { som += 0.6 }
    }
    return som / Double(termen.count)
  }

  /// Staat de afzender in de mail (naam of adres)? "KPN" in "KPN <noreply@kpn.com>", "bol.com" in "bol.com <x@bol.com>".
  static func vanAfzender(_ m: Outlook.Mail, _ wie: String) -> Bool {
    let doel = plat(wie).replacingOccurrences(of: " ", with: "")
    let hier = plat(m.van + " " + m.adres).replacingOccurrences(of: " ", with: "")
    return !doel.isEmpty && hier.contains(doel)
  }

  static func cosinus(_ a: [Float], _ b: [Float]) -> Float {
    guard a.count == b.count, !a.isEmpty else { return 0 }
    var d: Float = 0, na: Float = 0, nb: Float = 0
    for i in 0..<a.count { d += a[i] * b[i]; na += a[i] * a[i]; nb += b[i] * b[i] }
    return na > 0 && nb > 0 ? d / (na.squareRoot() * nb.squareRoot()) : 0
  }

  /// De tekst van een mail voor EmbeddingGemma: onderwerp, afzender en het begin.
  static func tekst(_ m: Outlook.Mail) -> String { "\(m.onderwerp). Van \(m.van). \(Tekst.kort(m.stukje, 300))" }

  /// Mails op volgorde: woorden eerst, dan betekenis. `streng`: alleen wat echt past (woord erin, of cosinus boven de drempel
  /// en dicht bij de beste); anders blijft alles staan, alleen in een betere volgorde.
  static func rangschik(_ mails: [Outlook.Mail], vraag: String, termen: [String], vectoren: (vraag: [Float], mails: [[Float]])?, streng: Bool) -> [Outlook.Mail] {
    guard !mails.isEmpty else { return [] }
    let cos: [Float] = vectoren.map { v in v.mails.count == mails.count ? v.mails.map { cosinus(v.vraag, $0) } : [] } ?? []
    let beste = cos.max() ?? 0
    var rij: [(m: Outlook.Mail, s: Double, i: Int)] = []
    for (i, m) in mails.enumerated() {
      let w = woordScore(m, termen: termen)
      let c = cos.isEmpty ? 0 : cos[i]
      if streng {
        let opBetekenis = !cos.isEmpty && c >= drempel && c >= beste - marge
        guard w > 0 || opBetekenis else { continue }
      }
      rij.append((m, w * 2 + Double(c), i))
    }
    // Gelijke score: de nieuwste eerst.
    return rij.sorted { ($0.s, $0.m.datum) > ($1.s, $1.m.datum) }.map(\.m)
  }

  static func vectoren(vraag: String, mails: [Outlook.Mail]) async -> (vraag: [Float], mails: [[Float]])? {
    guard let inbed = inbedder, !mails.isEmpty else { return nil }
    guard let q = await inbed([vraag], true)?.first, let d = await inbed(mails.map(tekst), false), d.count == mails.count else { return nil }
    return (q, d)
  }

  struct Uitslag: Equatable {
    var mails: [Outlook.Mail]
    /// false: niets paste bij het onderwerp; dit zijn de nieuwste mails van die afzender (Melo zegt dat er eerlijk bij).
    var precies = true
    /// true: gevonden via verwante woorden of betekenis, niet met jouw eigen woord.
    var opBetekenis = false
  }

  /// Zoek in één mailbox. Alleen voor een vraag met afzender of onderwerp; anders gewoon `bron.mails`.
  /// `haal`: hoe de mailbox gevraagd wordt (in toetsen een nagebootste mailbox).
  static func zoek(_ v: Outlook.MailVraag, nu: Date, haal: (Outlook.MailVraag) async throws -> [Outlook.Mail]) async throws -> Uitslag {
    guard v.van != nil || v.over != nil else { return Uitslag(mails: try await haal(v)) }
    let eigen = termen(v.over)
    let vraagTekst = [v.over, v.van.map { "van \($0)" }].compactMap { $0 }.joined(separator: " ")
    // 1. Precies: afzender én alle woorden (de mailbox zoekt).
    let precies = try await haal(v)
    if !precies.isEmpty || eigen.isEmpty {
      let vec = await vectoren(vraag: vraagTekst, mails: precies)
      return Uitslag(mails: Array(rangschik(precies, vraag: vraagTekst, termen: eigen, vectoren: vec, streng: false).prefix(v.aantal)))
    }
    var ruim = v; ruim.aantal = max(v.aantal, 25)
    var kandidaten: [Outlook.Mail] = []
    func voegToe(_ ms: [Outlook.Mail]) { for m in ms where !kandidaten.contains(where: { $0.id == m.id && $0.onderwerp == m.onderwerp }) { kandidaten.append(m) } }
    var vanIemand: [Outlook.Mail] = []
    if let wie = v.van {
      // 2a. Alles van die afzender; het onderwerp beslist op het toestel.
      ruim.over = nil
      vanIemand = try await haal(ruim)
      voegToe(vanIemand)
      // 2b. Het onderwerp zonder afzender ("van de schilder": de afzender heet misschien Schildersbedrijf Jansen).
      ruim.van = nil; ruim.over = v.over
      voegToe(try await haal(ruim).filter { vanAfzender($0, wie) || woordScore($0, termen: termen(wie)) > 0 })
    } else {
      // 2c. Verwante woorden als losse zoekvraag (hooguit drie), daarna de nieuwste 50 voor betekenis.
      for w in eigen.flatMap({ verwant[plat($0)] ?? [] }).prefix(3) {
        ruim.over = w
        voegToe(try await haal(ruim))
      }
      if inbedder != nil {
        var breed = Outlook.MailVraag(aantal: 50, soort: v.soort, oud: true, periode: v.periode, alleenInbox: v.alleenInbox)
        breed.ongelezen = v.ongelezen
        voegToe(try await haal(breed))
      }
    }
    let vec = await vectoren(vraag: vraagTekst, mails: kandidaten)
    let goed = rangschik(kandidaten, vraag: vraagTekst, termen: eigen, vectoren: vec, streng: true)
    if !goed.isEmpty { return Uitslag(mails: Array(goed.prefix(v.aantal)), precies: true, opBetekenis: true) }
    // Niets over dat onderwerp: wel de nieuwste mails van die afzender, met de eerlijke zin erbij.
    if !vanIemand.isEmpty { return Uitslag(mails: Array(vanIemand.prefix(v.aantal)), precies: false) }
    return Uitslag(mails: [])
  }

  /// De zin boven de lijst als het onderwerp niet gevonden werd, of als Melo op betekenis vond.
  static func kopZin(_ u: Uitslag, _ v: Outlook.MailVraag, waar: String) -> String? {
    guard let over = v.over else { return nil }
    if !u.precies, let wie = v.van {
      return L("Ik vond geen mail van \(wie) over \(over) in \(waar). Dit zijn de nieuwste mails van \(wie):",
               "I didn't find an email from \(wie) about \(over) in \(waar). These are the latest emails from \(wie):",
               "Ich habe keine E-Mail von \(wie) über \(over) in \(waar) gefunden. Das sind die neuesten E-Mails von \(wie):")
    }
    if u.opBetekenis, !u.mails.isEmpty {
      return L("Geen mail met het woord \"\(over)\" in \(waar), wel deze die erover lijken te gaan:",
               "No email with the word \"\(over)\" in \(waar), but these seem to be about it:",
               "Keine E-Mail mit dem Wort \"\(over)\" in \(waar), aber diese scheinen davon zu handeln:")
    }
    return nil
  }

  /// Niets gevonden: zeg wat er gezocht is.
  static func nietsZin(_ v: Outlook.MailVraag, waar: String) -> String? {
    guard let over = v.over else { return nil }
    if let wie = v.van {
      return L("Ik vond geen mail van \(wie) over \(over) in \(waar).", "I didn't find an email from \(wie) about \(over) in \(waar).", "Ich habe keine E-Mail von \(wie) über \(over) in \(waar) gefunden.")
    }
    return L("Ik vond geen mail over \(over) in \(waar).", "I didn't find an email about \(over) in \(waar).", "Ich habe keine E-Mail über \(over) in \(waar) gefunden.")
  }
}
