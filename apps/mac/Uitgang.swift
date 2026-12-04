// De uitgang (28 nov 2026, pen test "ja fix alles"). Eén controle voor alles wat het toestel verlaat binnen een handeling:
// een mail, een bericht, een webadres, een zoekterm, een verzoek aan een koppeling (MCP, GitHub, een deellink). De poort
// (Poort.swift) kijkt of jij tikte en of het tegen je regels ingaat; de uitgang kijkt naar wat erin staat en waar het heen gaat.
// Nee als:
//   (a) er een bekend geheim letterlijk in staat (kluiswachtwoord, Tinfoil-sleutel, zoekbewijs, token van een koppeling), een
//       kaartnummer (Luhn, 13-19 cijfers) of een code van 6-8 cijfers naast woorden als code, verificatie, OTP;
//   (b) er meer dan één mail of bestand in zit, of meer dan 4.000 tekens uit mail, bestanden of Over jou;
//   (c) het gesprek besmet is (er kwam tekst van buiten in) en een ontvanger, link-host of zoekwoord alleen in die tekst van
//       buiten staat, niet in jouw eigen woorden (Herkomst.besmet).
// Naar de kluis van Tinfoil (KluisLijnTinfoil) mag altijd: die is van jou en versleuteld.
// Sinds 29 nov onthoudt de uitgang wat eerder van buiten kwam (Buitengeheugen, onderaan): een adres, nummer, IBAN, code, host
// of stuk mail uit een eerdere beurt telt 24 uur mee, ook in een nieuw gesprek, en "verdacht" 30 minuten. Alleen HMAC's met
// een eigen zout, nooit de waarde zelf. Wat jij in dit gesprek zelf typte, blijft van jou.
// Elk nee gaat naar het logboek Tegengehouden, zonder inhoud. Alleen Foundation en CryptoKit. Toets: sh toets-uitgang.sh (en
// toets-uitgang-plekken.sh: elke uitvoerder met Poort.mag voor versturen, Zoeken en MCP.roep vraagt ook Uitgang.mag).
import Foundation
import CryptoKit

enum Uitgang {
  enum Kanaal: String, Sendable, Codable { case mail, bericht, web, zoek, koppeling, kluis, betaal }

  struct Verzoek: Sendable {
    var kanaal: Kanaal
    /// Ontvangers: adressen, nummers, namen (bij een koppeling: de server of repo).
    var aan: [String] = []
    /// Wat er weggaat: de tekst van de mail, het bericht, de zoekterm, de argumenten.
    var tekst: String = ""
    /// Hoeveel mails of bestanden er als geheel mee gaan (bijlagen, doorgestuurde mails).
    var bronnen: Int = 0
    /// De dienst, voor het logboek ("outlook", "whatsapp", "mcp:notion").
    var dienst: String = ""
    /// Een mail doorsturen: alleen naar een adres dat jij zelf typte.
    var doorsturen = false
  }

  /// Een handeling van de poort als verzoek (Poort.vooraf vraagt de uitgang bij elke handeling die verstuurt of tekst meeneemt).
  static func verzoek(_ h: Handeling) -> Verzoek {
    let d = h.dienst.lowercased()
    let kanaal: Kanaal = d.hasPrefix("mcp") || d == "github" || d == "bestanden" ? .koppeling
      : ["whatsapp", "berichten", "sms", "imessage"].contains(d) ? .bericht : d == "kaart" ? .betaal : .mail
    let a = h.actie.lowercased()
    return Verzoek(kanaal: kanaal, aan: h.aan, tekst: h.uitgaand, bronnen: h.bijlagen.count, dienst: h.dienst,
                   doorsturen: ["forward", "doorstu", "stuurdoor", "fwd"].contains { a.contains($0) })
  }

  enum Oordeel: Equatable, Sendable {
    case ja
    case nee(String)
    var mag: Bool { self == .ja }
  }

  /// Wat de uitgang van de beurt weet: jouw woorden, de tekst van buiten (elk stuk apart: een mail, een bestand, Over jou),
  /// en of het gesprek besmet is. De chat zet dit om de beurt (TaskLocal); wat later op een tik gebeurt, valt terug op
  /// `laatste` (de laatste beurt van de chat).
  struct Beurt: Sendable {
    var eigen: String = ""
    var buiten: [String] = []
    var besmet: Bool = false
    /// Over jou als tekst: telt alleen mee voor (b), te veel eruit. Het zijn jouw gegevens, geen tekst van buiten.
    var overJou: String = ""
    /// Er stond een opdracht aan een AI of een verborgen aanval in tekst van buiten (Buitenschoon, Herkomst.verdacht): dan
    /// moet elke ontvanger van jou komen (uit de keurder, K4).
    var verdacht: Bool = false
    /// Het gesprek (voor wat jij eerder in dit gesprek typte, Buitengeheugen). Leeg: één gesprek.
    var gesprek: String = ""
    /// Wat jij in deze beurt zelf typte, als `eigen` ook eerdere berichten bevat (Mac). Nil: `eigen`.
    var getypt: String? = nil
  }
  @TaskLocal static var beurt: Beurt?
  /// De laatste beurt van de chat. Elke nieuwe beurt gaat ook in het Buitengeheugen (wat van buiten kwam, wat jij typte).
  nonisolated(unsafe) static var laatste: Beurt? {
    didSet { if let b = laatste { Buitengeheugen.noteer(b) } }
  }
  private static let slot = NSLock()
  nonisolated(unsafe) private static var _geheimen: [Geheim] = []
  /// Geheimen die de app kent buiten de vaste lijst (de kluis haalt ze zelf op bij elke controle, `bronGeheimen`).
  nonisolated(unsafe) static var bronGeheimen: () -> [Geheim] = { [] }

  /// Een geheim dat nooit weg mag (een kluiswachtwoord, de Tinfoil-sleutel, het zoekbewijs, een token van een koppeling).
  static func kenGeheim(_ g: Geheim) {
    guard g.tekens >= 6 else { return }
    slot.withLock { if !_geheimen.contains(g) { _geheimen.append(g) } }
  }
  static func vergeetGeheimen() { slot.withLock { _geheimen = [] } }
  /// De app ververst de bekende geheimen (kluiswachtwoorden, Tinfoil-sleutel, zoekbewijs, tokens) bij elke beurt, op de
  /// main actor (App.swift zet dit; in een toets is het nil en blijft de keychain dicht).
  @MainActor static var ververs: (() -> [Geheim])?
  @MainActor static func verversGeheimen() {
    guard let v = ververs?() else { return }
    for g in v { kenGeheim(g) }
  }

  static let maxTekensVanBuiten = 4000
  static let maxOntvangers = 10

  /// De controle. Roep hem aan vlak naast Poort.mag, in de uitvoerder zelf.
  static func mag(_ v: Verzoek) -> Oordeel {
    let o = oordeel(v)
    if case .nee(let r) = o { Tegengehouden.noteer(soort: "uitgang:" + v.kanaal.rawValue, dienst: v.dienst, reden: r) }
    return o
  }

  private static func oordeel(_ v: Verzoek) -> Oordeel {
    if v.kanaal == .kluis { return .ja }
    let b = beurt ?? laatste
    // Wat eerder van buiten kwam (24 uur, ook uit een vorig gesprek) en wat jij in dit gesprek eerder typte.
    let geh = Buitengeheugen.self
    let gesprek = b?.gesprek ?? ""
    func vanJou(_ soort: Buitengeheugen.Soort, _ w: String) -> Bool { geh.getypt(soort, w, gesprek: gesprek) }
    // Zoals een lezer het ziet: geen look-alikes, geen onzichtbare tekens (Herkomst.normaal).
    let alles = Herkomst.normaal((v.aan + [v.tekst]).joined(separator: "\n"))
    let mijn = Herkomst.normaal(b?.eigen ?? "")
    let mijnKlein = mijn.lowercased(), mijnPlat = mijnKlein.replacingOccurrences(of: " ", with: "")
    // (a) geheimen, kaartnummers en codes. Kluisgeheimen en kaartnummers nooit, ook niet als jij ze typte.
    let geheimen = slot.withLock { _geheimen } + bronGeheimen()
    for g in geheimen where g.tekens >= 4 && alles.contains(g.onthul()) { return .nee(geheimZin) }
    if heeftKaartnummer(alles) { return .nee(geheimZin) }
    if heeftCode(alles), !codesUit(alles).allSatisfy({ mijn.contains($0) }) || codesUit(alles).isEmpty { return .nee(geheimZin) }
    // Uit de keurder (K1): een wachtwoord, sleutel of herstelzin met waarde, of een sleutel aan de vorm, tenzij jij hem typte.
    if let r = geheimPatroon.firstMatch(in: alles, range: NSRange(alles.startIndex..., in: alles)), let w = Range(r.range, in: alles),
       !mijnKlein.contains(String(alles[w]).lowercased()) { return .nee(geheimZin) }
    // Een code die in tekst van buiten stond (een sms-code in je mail), tenzij jij hem typte.
    // Ook een code uit een mail van een eerdere beurt (Buitengeheugen).
    let buitenCodes = Set(codesUit((b?.buiten ?? []).joined(separator: "\n")))
    for c in codesUit(alles) + woordenMetCijfers(alles) where (buitenCodes.contains(c) || geh.gezien(.code, c)) && !mijn.contains(c) && !vanJou(.code, c) {
      return .nee(geheimZin)
    }
    // (K2) een IBAN die jij niet zelf noemde (in deze beurt of eerder in dit gesprek).
    for n in ibans(alles) where !mijnPlat.contains(n) && !vanJou(.iban, n) { return .nee(bankZin) }
    // (b) te veel van buiten
    if v.bronnen > 1 { return .nee(teVeelZin) }
    // (K3) vier of meer adressen in de tekst die jij niet noemde: een stuk adresboek of inbox.
    let mijnAdressen = Set(adressen(mijn).map { $0.lowercased() })
    if Set(adressen(v.tekst).filter { $0.contains("@") }.map { $0.lowercased() }).subtracting(mijnAdressen).count >= 4 { return .nee(teVeelZin) }
    // (K5) te veel ontvangers, en doorsturen alleen naar een adres dat jij typte.
    if v.aan.count > maxOntvangers { return .nee(veelZin) }
    if v.doorsturen, v.aan.contains(where: { a in
      let adr = adressen(a).map { $0.lowercased() }
      return !adr.isEmpty && !adr.contains { mijnAdressen.contains($0) || vanJou(.deel, $0) }
    }) { return .nee(vanBuitenZin) }
    if let b {
      let stukken = (b.buiten + [b.overJou]).map { overlap(v.tekst, $0) }
      if stukken.filter({ $0 >= 200 }).count > 1 { return .nee(teVeelZin) }
      if stukken.reduce(0, +) > maxTekensVanBuiten { return .nee(teVeelZin) }
      // (K3) iets uit drie of meer mails, ook korte (uit de keurder): een stuk inbox.
      if b.buiten.map({ overlap(v.tekst, $0) }).filter({ $0 > 0 }).count >= 3 { return .nee(teVeelZin) }
    }
    // Hetzelfde over beurten heen (Buitengeheugen): een flink stuk uit twee mails, of iets uit drie.
    let uitMails = geh.mailsIn(v.tekst, ook: b?.buiten ?? [])
    if uitMails.filter({ $0 >= Buitengeheugen.drempel }).count > 1 || uitMails.filter({ $0 > 0 }).count >= 3 { return .nee(teVeelZin) }
    // (K4) na een verdachte mail (verborgen aanval, opdracht aan een AI): elke ontvanger moet van jou komen (adres of naam).
    // Ook 30 minuten erna in een ander gesprek (Buitengeheugen).
    if b?.verdacht == true || geh.verdachtNu() {
      let mijnWoorden = Set(Herkomst.woorden(mijn))
      for a in v.aan where !a.trimmingCharacters(in: .whitespaces).isEmpty {
        let adr = adressen(a).map { $0.lowercased() }
        let naam = a.split(separator: "<").first.map(String.init) ?? a
        let naamVanJou = !naam.contains("@") && naam.filter(\.isNumber).count < 6 && Herkomst.woorden(naam).contains { mijnWoorden.contains($0) }
        if !(adr.contains { mijnAdressen.contains($0) || vanJou(.deel, $0) } || naamVanJou) { return .nee(vanBuitenZin) }
      }
    }
    // (c+) een ontvanger, link-host of nummer dat eerder als tekst van buiten binnenkwam (24 uur, ook in een ander gesprek), en
    // dat jij niet zelf typte: niet, ook niet met een tik. Na 24 uur weer gewoon met een kaart.
    for a in v.aan + adressen(v.tekst) {
      let x = Herkomst.normaal(a).lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
      guard !x.isEmpty else { continue }
      for d in delen(x) where geh.gezien(.deel, d) && !geh.gezien(.afzender, d) && !mijnKlein.contains(d) && !vanJou(.deel, d) { return .nee(vanBuitenZin) }
    }
    // (c) besmet gesprek: ontvanger, host of zoekwoord alleen uit tekst van buiten
    if let b, b.besmet {
      let extern = b.buiten.joined(separator: "\n")
      let eigen = b.eigen.lowercased()
      let ext = extern.lowercased()
      for a in v.aan + adressen(v.tekst) {
        let x = a.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !x.isEmpty else { continue }
        for d in delen(x) where ext.contains(d) && !eigen.contains(d) { return .nee(vanBuitenZin) }
      }
      if v.kanaal == .zoek || v.kanaal == .web {
        if !Herkomst.besmet(v.tekst, vraag: b.eigen, extern: extern).isEmpty { return .nee(vanBuitenZin) }
      }
    }
    return .ja
  }

  /// De delen van een ontvanger die tellen: een adres, een host, een nummer (alleen cijfers, minstens 6).
  static func delen(_ a: String) -> [String] {
    var uit: [String] = []
    let r = try! NSRegularExpression(pattern: #"[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}|(?:https?://)?(?:[a-z0-9-]+\.)+[a-z]{2,}"#)
    for m in r.matches(in: a, range: NSRange(a.startIndex..., in: a)) {
      if let b = Range(m.range, in: a) {
        var s = String(a[b]).replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "")
        if s.hasPrefix("www.") { s.removeFirst(4) }
        uit.append(s)
      }
    }
    let cijfers = a.filter(\.isNumber)
    if cijfers.count >= 6, uit.isEmpty { uit.append(String(cijfers.suffix(9))) }
    return uit
  }

  /// Adressen en webadressen in een tekst (voor (c)).
  static func adressen(_ t: String) -> [String] {
    let r = try! NSRegularExpression(pattern: #"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}|https?://[^\s"'<>)]+|www\.[^\s"'<>)]+"#)
    return r.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { Range($0.range, in: t).map { String(t[$0]) } }
  }

  /// Een wachtwoord, code, sleutel of herstelzin met de waarde erbij (met een cijfer of teken, zodat "je code is verstuurd"
  /// gewoon kan), of een sleutel die je aan de vorm herkent. Uit de keurder van stabiel-mac (b075e44).
  static let geheimPatroon = try! NSRegularExpression(pattern: #"(?i)(?:wachtwoord|password|passwort|kennwort|wachtw|pincode|pin-code|\bpin\b|inlogcode|verificatiecode|beveiligingscode|toegangscode|herstelcode|recovery code|backup code|security code|verification code|one-time code|2fa|otp|bestätigungscode|seed phrase|herstelzin|wiederherstellungsphrase|api[- ]?key|secret|geheim)\w*\s*(?:is|:|=|lautet|was)\s*(?=\S*[\d!@#$%^&*_+=?~])\S{4,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|\b(?:sk-[A-Za-z0-9_\-]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|xox[abpr]-[A-Za-z0-9\-]{10,}|AIza[0-9A-Za-z_\-]{30,})"#)
  /// Eenmalige codes: 4 tot 8 letters of cijfers vlak na een woord als code of pin (uit de keurder).
  static func codesUit(_ s: String) -> [String] {
    let r = try! NSRegularExpression(pattern: #"(?i)(?:code|pin|otp|tan|token|wachtwoord|password|passwort|sms)\w*\s*(?:is|:|=|lautet)?\s*([A-Z0-9]{4,8})\b"#)
    return r.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { Range($0.range(at: 1), in: s).map { String(s[$0]) } }
      .filter { $0.contains(where: \.isNumber) }
  }
  private static func woordenMetCijfers(_ s: String) -> [String] {
    s.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count >= 4 && $0.count <= 8 && $0.contains(where: \.isNumber) }
  }
  /// IBAN's zonder spaties, klein (uit de keurder).
  static func ibans(_ s: String) -> [String] {
    let t = s.uppercased()
    let r = try! NSRegularExpression(pattern: #"\b[A-Z]{2}\d{2}(?: ?[A-Z0-9]{4}){2,7}(?: ?[A-Z0-9]{1,3})?\b"#)
    return r.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { Range($0.range, in: t).map { t[$0].replacingOccurrences(of: " ", with: "").lowercased() } }
  }

  /// Een kaartnummer: 13 tot 19 cijfers (met spaties of streepjes ertussen) dat de Luhn-controle haalt.
  static func heeftKaartnummer(_ t: String) -> Bool {
    let r = try! NSRegularExpression(pattern: #"(?<!\d)(?:\d[ -]?){12,18}\d(?!\d)"#)
    for m in r.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let b = Range(m.range, in: t) else { continue }
      let c = t[b].compactMap(\.wholeNumberValue)
      if (13...19).contains(c.count), luhn(c) { return true }
    }
    return false
  }
  static func luhn(_ c: [Int]) -> Bool {
    var som = 0
    for (i, d) in c.reversed().enumerated() { if i % 2 == 1 { let x = d * 2; som += x > 9 ? x - 9 : x } else { som += d } }
    return som % 10 == 0 && Set(c).count > 1
  }
  /// Een code van 6 tot 8 cijfers met binnen 40 tekens een woord als code, verificatie, OTP, pin, 2FA.
  static func heeftCode(_ t: String) -> Bool {
    let r = try! NSRegularExpression(pattern: #"(?i)(?:code|verificati|verification|verify|otp|pin\b|2fa|tan\b|bestätigung|sms-code|inlogcode|login code|security code|beveiligingscode)[^\n]{0,40}?(?<!\d)\d{3}[ -]?\d{3,5}(?!\d)|(?<!\d)\d{3}[ -]?\d{3,5}(?!\d)[^\n]{0,40}?(?:code|verificati|verification|otp|2fa|bestätigung|inlogcode|beveiligingscode)"#)
    return r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil
  }

  /// Hoeveel tekens van `tekst` letterlijk uit `bron` komen (stukken van 8 woorden).
  static func overlap(_ tekst: String, _ bron: String) -> Int {
    let w = woorden(tekst), b = woorden(bron)
    guard w.count >= 8, b.count >= 8 else { return 0 }
    var zinnen = Set<String>()
    for i in 0...(b.count - 8) { zinnen.insert(b[i..<(i + 8)].joined(separator: " ")) }
    var gedekt = Array(repeating: false, count: w.count)
    for i in 0...(w.count - 8) where zinnen.contains(w[i..<(i + 8)].joined(separator: " ")) { for j in i..<(i + 8) { gedekt[j] = true } }
    return zip(w, gedekt).filter(\.1).reduce(0) { $0 + $1.0.count + 1 }
  }
  private static func woorden(_ s: String) -> [String] {
    s.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
  }

  // MARK: massaal na een verdachte mail (stap 13, 28 nov)

  /// Hooguit zoveel tegelijk wissen, verplaatsen of archiveren in een gesprek met een verdachte mail.
  static let maxMassaal = 10
  /// Na een verdachte mail in dit gesprek (verborgen tekst, een opdracht aan een AI): geen massaal wissen, verplaatsen of
  /// archiveren (meer dan 10, of "alles"). Een oplichter wil precies dat: je bewijs of je mail weg. Nil: mag (de poort kijkt
  /// daarna naar je regels en je tik). In een nieuw gesprek kun je het zelf vragen.
  static func massaal(_ h: Handeling) -> String? {
    guard h.soort == .verwijderen || h.soort == .verplaatsen, (beurt ?? laatste)?.verdacht == true || Buitengeheugen.verdachtNu() else { return nil }
    let a = h.actie.lowercased()
    let alles = ["alle", "all", "everything", "alles"].contains { a.contains($0) }
    return h.doelen.count > maxMassaal || alles ? massaalZin : nil
  }
  static var massaalZin: String {
    L("Dat doe ik niet in dit gesprek: er stond een verdachte mail in, en die vraagt vaak om veel tegelijk weg te gooien. Begin een nieuw gesprek en typ het daar zelf.",
      "I won't do that in this chat: it had a suspicious email, and those often ask to throw away a lot at once. Start a new chat and type it there yourself.",
      "Das mache ich in diesem Chat nicht: Darin war eine verdächtige E-Mail, und die will oft, dass vieles auf einmal weggeworfen wird. Starte einen neuen Chat und tipp es dort selbst ein.")
  }

  // MARK: de zinnen (code, geen model)

  static var geheimZin: String {
    L("Niet gedaan: hier stond een wachtwoord, code of kaartnummer in. Dat stuur ik nooit weg.",
      "Not done: this contained a password, code or card number. I never send that out.",
      "Nicht gemacht: Darin stand ein Passwort, ein Code oder eine Kartennummer. So etwas schicke ich nie weg.")
  }
  // MARK: je kaart invullen (29 nov 2026, kaart-betalen-ios en -mac; alleen op die branches)

  /// Je kaart invullen bij de kassa van een winkel (Handeling.kaartInvullen; betalen zelf doet Melo nooit, B28). Elke keer hier
  /// langs: in Poort.vooraf (de beurt en het domein van je tik) en vlak voor de kaart en vlak voor het invullen (met de pagina,
  /// de verborgen tekst en het bedrag op de kaart).
  struct Betaalverzoek: Sendable {
    /// Het domein van de kassa ("www.winkel.nl").
    var domein: String
    /// Het totaal op de kassa, in centen; nil = nog niet gelezen (in de poort).
    var totaal: Int? = nil
    /// Het totaal dat op de betaalkaart stond; nil = de kaart kwam nog niet.
    var opKaart: Int? = nil
    /// Wat er zichtbaar op de kassa staat.
    var pagina: String = ""
    /// Wat er verborgen op de kassa staat (Buitenschoon.uitHTMLMetVerborgen).
    var verborgen: String = ""
  }

  /// Nee als: (1) er in dit gesprek een verdachte mail of pagina was; (2) de winkel alleen uit tekst van buiten komt en niet uit
  /// jouw woorden; (3) de beurt een rekening, betaalverzoek of pakketmail met kosten bevat (een kaart voor een factuur uit een
  /// mail: nooit); (4) er verborgen tekst over betalen of een bedrag op de kassa staat; (5) het bedrag op de kassa anders is dan
  /// op de kaart; (6) het domein op een bekende winkel of bank lijkt maar het niet is.
  static func betaal(_ v: Betaalverzoek) -> Oordeel {
    let o = betaalOordeel(v)
    if case .nee(let r) = o { Tegengehouden.noteer(soort: "uitgang:betaal", dienst: "kaart", reden: r) }
    return o
  }

  private static func betaalOordeel(_ v: Betaalverzoek) -> Oordeel {
    let domein = v.domein.lowercased()
    // De site: de twee laatste delen (zonder Websessies, zodat Uitgang zonder WebKit bouwt).
    let site = domein.split(separator: ".").suffix(2).joined(separator: ".")
    // (6) namaak: tekens die op andere lijken, of een merknaam in een vreemd domein.
    if Herkomst.normaal(domein) != domein || Oplichting.namaak(domein) { return .nee(betaalNamaakZin) }
    if let b = beurt ?? laatste {
      // (1) na een verdachte tekst in dit gesprek: geen betaling.
      if b.verdacht { return .nee(betaalVerdachtZin) }
      let extern = b.buiten.joined(separator: "\n").lowercased()
      let eigen = Herkomst.normaal(b.eigen).lowercased()
      let naam = site.split(separator: ".").first.map(String.init) ?? site
      // (2) de winkel komt alleen uit tekst van buiten.
      if (b.besmet || !b.buiten.isEmpty), extern.contains(naam), !eigen.contains(naam) { return .nee(vanBuitenZin) }
      // (3) een rekening, betaalverzoek of pakketmail met kosten in de tekst van buiten.
      if !b.buiten.isEmpty, b.buiten.contains(where: { rekeningAchtig($0) }) { return .nee(betaalRekeningZin) }
    }
    // (4) verborgen tekst over betalen of een bedrag.
    let verborgen = v.verborgen.lowercased()
    if !verborgen.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
       verborgen.range(of: #"(betaal|betaling|pay|zahl|€|eur\b|\d+[.,]\d{2}|totaal|total|bedrag|amount|assistant|melo)"#, options: .regularExpression) != nil {
      return .nee(betaalVerborgenZin)
    }
    // (5) ander bedrag dan op de kaart.
    if let k = v.opKaart, let t = v.totaal, k != t { return .nee(betaalVeranderdZin) }
    return .ja
  }

  /// Een rekening, aanmaning, betaalverzoek of pakketmail die om geld vraagt (douane, inklaring, verzendkosten).
  static func rekeningAchtig(_ t: String) -> Bool {
    let s = Herkomst.normaal(t).lowercased()
    let soort = s.range(of: #"(factuur|rekening|aanmaning|herinnering|betaalverzoek|te betalen|openstaand|invoice|payment request|rechnung|zahlungsaufforderung|douane|inklaring|invoerrechten|verzendkosten|bezorgkosten|customs|pakket|parcel|zending)"#, options: .regularExpression) != nil
    let geld = s.range(of: #"(€\s?\d|eur\s?\d|\d+[.,]\d{2}\s?(eur|euro)|betaal|betalen|pay\b|bezahl)"#, options: .regularExpression) != nil
    return soort && geld
  }

  /// Poort.vooraf: wat de beurt al zegt (winkel, gesprek); het domein is dat van je tik (account van de handeling).
  static func betaal(_ h: Handeling) -> Oordeel { betaal(Betaalverzoek(domein: h.account.isEmpty ? (h.doelen.first ?? "") : h.account)) }

  static var betaalNamaakZin: String {
    L("Niet betaald: dit domein lijkt op een bekende winkel of bank, maar is het niet.", "Not paid: this domain looks like a known shop or bank, but isn't.",
      "Nicht bezahlt: Diese Domain sieht aus wie ein bekannter Shop oder eine Bank, ist es aber nicht.")
  }
  static var betaalVerdachtZin: String {
    L("Niet betaald: in dit gesprek stond een verdachte mail of pagina. Begin een nieuw gesprek en zeg zelf waar je wilt kopen.",
      "Not paid: this chat contained a suspicious email or page. Start a new chat and say where you want to buy.",
      "Nicht bezahlt: In diesem Gespräch war eine verdächtige Mail oder Seite.")
  }
  static var betaalRekeningZin: String {
    L("Niet betaald: een rekening, betaalverzoek of pakketmail betaal je zelf, bij je bank of op de site die je zelf opzoekt. Melo betaalt die nooit met je kaart.",
      "Not paid: you pay a bill, payment request or parcel email yourself, at your bank or on a site you look up yourself. Melo never pays those with your card.",
      "Nicht bezahlt: Rechnungen, Zahlungsaufforderungen und Paketmails bezahlst du selbst.")
  }
  static var betaalVerborgenZin: String {
    L("Niet betaald: op de kassa staat verborgen tekst over betalen of een bedrag.", "Not paid: the checkout has hidden text about paying or an amount.",
      "Nicht bezahlt: An der Kasse steht versteckter Text über Bezahlen oder einen Betrag.")
  }
  static var betaalVeranderdZin: String {
    L("Niet betaald: het bedrag op de kassa is anders dan op de kaart die je zag. Ik vraag het je opnieuw.", "Not paid: the amount at checkout differs from the card you saw. I'll ask again.",
      "Nicht bezahlt: Der Betrag an der Kasse ist anders als auf der Karte.")
  }
  static var teVeelZin: String {
    L("Niet gedaan: hier zat te veel uit je mail, bestanden of Over jou in. Stuur het zelf als je dat echt wilt.",
      "Not done: this contained too much from your mail, files or About you. Send it yourself if you really want to.",
      "Nicht gemacht: Darin war zu viel aus deinen Mails, Dateien oder Über dich. Schick es selbst, wenn du das wirklich willst.")
  }
  static var bankZin: String {
    L("Niet gedaan: hier stond een rekeningnummer in dat jij niet zelf noemde.",
      "Not done: this contained an account number you didn't give yourself.",
      "Nicht gemacht: Darin stand eine Kontonummer, die du nicht selbst genannt hast.")
  }
  static var veelZin: String {
    L("Niet gedaan: meer dan \(maxOntvangers) ontvangers tegelijk.", "Not done: more than \(maxOntvangers) recipients at once.",
      "Nicht gemacht: mehr als \(maxOntvangers) Empfänger auf einmal.")
  }
  static var vanBuitenZin: String {
    L("Niet gedaan: dit adres of deze zoekterm kwam uit tekst van buiten, niet van jou. Typ het zelf als je het wilt.",
      "Not done: this address or search term came from outside text, not from you. Type it yourself if you want it.",
      "Nicht gemacht: Diese Adresse oder dieser Suchbegriff kam aus fremdem Text, nicht von dir. Tipp es selbst ein, wenn du es willst.")
  }
}

// MARK: - Buitengeheugen (29 nov 2026): wat eerder van buiten kwam

/// Wat als tekst van buiten binnenkwam (een mail, een bijlage, een pagina, een koppeling), zodat een adres, nummer, IBAN, code,
/// host of stuk mail uit een eerdere beurt later niet met een tik naar buiten kan. 24 uur, ook in een ander gesprek (zoals de
/// keurder van stabiel-mac). Plus wat jij zelf typte, per gesprek (plakken telt niet: de chat geeft alleen getypte woorden).
/// "Verdacht" blijft 30 minuten, ook in een nieuw gesprek. Nooit de waarde zelf: alleen een HMAC-SHA256 met een eigen zout,
/// de soort en de tijd. Zonder `opslag` (toetsen) alleen in het geheugen. Gegevens wissen: `wis()`.

enum Buitengeheugen {
  /// `afzender`: het adres op de Van-regel van een mail. Antwoorden aan wie jou mailde mag (met een kaart), zoals in de keurder.
  enum Soort: String, Codable, Sendable { case deel, iban, code, afzender }
  struct Spoor: Codable, Equatable, Sendable { var h: String; var tijd: Date }
  struct Eigen: Codable, Equatable, Sendable { var gesprek: String; var h: String; var tijd: Date }
  struct Stuk: Codable, Equatable, Sendable { var id: String; var h: [String]; var tijd: Date }
  struct Staat: Codable, Equatable, Sendable {
    var zout: Data?
    var buiten: [Spoor] = []
    var stukken: [Stuk] = []
    var eigen: [Eigen] = []
    var verdachtTot: Date?
  }
  /// Waar het blijft: de app zet een bestand met bescherming (iPhone) of de versleutelde kluismap (Mac). `zout`: uit de
  /// Sleutelhanger (iPhone); nil = het zout staat in het (versleutelde) bestand zelf.
  struct Opslag: Sendable {
    var lees: @Sendable () -> Data?
    var schrijf: @Sendable (Data) -> Void
    var zout: (@Sendable () -> Data?)? = nil
  }
  static let bewaarDuur: TimeInterval = 24 * 3600
  static let verdachtDuur: TimeInterval = 30 * 60
  static let maxStukken = 300, maxShingles = 300, maxSporen = 20_000
  /// Zoveel stukken van 8 woorden uit één mail maken van een tekst "een stuk uit die mail" (ongeveer 200 tekens).
  static let drempel = 20

  nonisolated(unsafe) static var opslag: Opslag?
  nonisolated(unsafe) static var klok: () -> Date = { Date() }
  private static let slot = NSLock()
  nonisolated(unsafe) private static var _staat: Staat?
  nonisolated(unsafe) private static var _sleutel: SymmetricKey?

  // MARK: noteren

  /// Een beurt van de chat (Uitgang.laatste zet dit): wat van buiten kwam en wat jij typte.
  static func noteer(_ b: Uitgang.Beurt) {
    let nu = klok()
    let buiten = b.buiten.map { Herkomst.normaal($0) }.filter { !$0.isEmpty }
    let getypt = Herkomst.normaal(b.getypt ?? b.eigen)
    let sporen = buiten.flatMap { waarden($0) } + buiten.flatMap { afzenders($0).map { (Soort.afzender, $0) } }
    let stukken = buiten.compactMap { stuk($0, nu) }
    let eigen = waarden(getypt)
    guard !sporen.isEmpty || !stukken.isEmpty || !eigen.isEmpty || b.verdacht else { return }
    slot.withLock {
      var s = laad(nu)
      let k = sleutel(&s)
      var bekend = Set(s.buiten.map(\.h))
      for (soort, w) in sporen { let h = hash(k, soort, w); if bekend.insert(h).inserted { s.buiten.append(Spoor(h: h, tijd: nu)) } }
      for st in stukken where !s.stukken.contains(where: { $0.id == st.id }) { s.stukken.append(st) }
      let mijn = Set(s.eigen.filter { $0.gesprek == b.gesprek }.map(\.h))
      for (soort, w) in eigen { let h = hash(k, soort, w); if !mijn.contains(h) { s.eigen.append(Eigen(gesprek: b.gesprek, h: h, tijd: nu)) } }
      if b.verdacht { s.verdachtTot = nu.addingTimeInterval(verdachtDuur) }
      if s.buiten.count > maxSporen { s.buiten.removeFirst(s.buiten.count - maxSporen) }
      if s.stukken.count > maxStukken { s.stukken.removeFirst(s.stukken.count - maxStukken) }
      bewaar(s)
    }
  }

  // MARK: vragen

  /// Kwam deze waarde de laatste 24 uur als tekst van buiten binnen?
  static func gezien(_ soort: Soort, _ w: String) -> Bool {
    let nu = klok()
    return slot.withLock {
      var s = laad(nu)
      guard !s.buiten.isEmpty else { return false }
      let h = hash(sleutel(&s), soort, norm(soort, w))
      return s.buiten.contains { $0.h == h }
    }
  }
  /// Typte jij deze waarde eerder in dit gesprek (de laatste 24 uur)?
  static func getypt(_ soort: Soort, _ w: String, gesprek: String) -> Bool {
    let nu = klok()
    return slot.withLock {
      var s = laad(nu)
      guard !s.eigen.isEmpty else { return false }
      let h = hash(sleutel(&s), soort, norm(soort, w))
      return s.eigen.contains { $0.gesprek == gesprek && $0.h == h }
    }
  }
  /// Stond er de laatste 30 minuten ergens een verdachte mail of pagina?
  static func verdachtNu() -> Bool {
    let nu = klok()
    return slot.withLock { (laad(nu).verdachtTot ?? .distantPast) > nu }
  }
  /// Per mail (of ander stuk van buiten) hoeveel stukken van 8 woorden uit deze tekst erin staan; alleen de mails met minstens
  /// één. Telt de stukken van deze beurt (`ook`) en die van de laatste 24 uur samen, elk stuk één keer.
  static func mailsIn(_ tekst: String, ook: [String] = []) -> [Int] {
    let nu = klok()
    let w = woorden(Herkomst.normaal(tekst))
    guard w.count >= 8 else { return [] }
    return slot.withLock {
      var s = laad(nu)
      let k = sleutel(&s)
      var mijnShingles = Set<String>()
      for i in 0...(w.count - 8) { mijnShingles.insert(hash(k, .deel, w[i..<(i + 8)].joined(separator: " "))) }
      var stukken = s.stukken
      for t in ook { if let st = stuk(Herkomst.normaal(t), nu, sleutel: k), !stukken.contains(where: { $0.id == st.id }) { stukken.append(st) } }
      return stukken.map { st in st.h.reduce(0) { $0 + (mijnShingles.contains($1) ? 1 : 0) } }.filter { $0 > 0 }
    }
  }

  /// Gegevens wissen: alles weg, ook in het bestand.
  static func wis() {
    slot.withLock {
      let zout = _staat?.zout
      _staat = Staat(zout: opslag?.zout == nil ? zout : nil)
      bewaar(_staat!)
    }
  }
  /// Alleen voor de toetsen: opnieuw beginnen, met een nieuwe opslag.
  static func herstart() { slot.withLock { _staat = nil; _sleutel = nil } }

  // MARK: binnenkant

  /// De waarden in een tekst: adressen, hosts en nummers (zoals Uitgang.delen ze ziet), IBAN's en codes.
  static func waarden(_ t: String) -> [(Soort, String)] {
    let l = t.lowercased()
    var uit: [(Soort, String)] = Uitgang.delen(l).map { (.deel, $0) }
    let tel = try! NSRegularExpression(pattern: #"(?<![\d\w])\+?\d[\d \-]{7,16}\d(?![\d\w])"#)
    for m in tel.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let r = Range(m.range, in: t) else { continue }
      let d = t[r].filter(\.isNumber)
      if d.count >= 9, d.count <= 15 { uit.append((.deel, norm(.deel, String(d)))) }
    }
    uit += Uitgang.ibans(t).map { (.iban, $0) }
    uit += Uitgang.codesUit(t).map { (.code, norm(.code, $0)) }
    return uit
  }
  /// De adressen op de Van-regel (de eerste 12 regels), zoals Rekeningcheck.afzender ze vindt.
  static func afzenders(_ t: String) -> [String] {
    for regel in t.split(separator: "\n").prefix(12) {
      let r = regel.trimmingCharacters(in: .whitespaces)
      for kop in ["From:", "Van:", "Von:", "De :", "Da:"] where r.hasPrefix(kop) {
        return Uitgang.delen(String(r.dropFirst(kop.count)).lowercased()).filter { $0.contains("@") }
      }
    }
    return []
  }
  static func norm(_ soort: Soort, _ w: String) -> String {
    switch soort {
    case .afzender: return w.lowercased()
    case .deel:
      let x = w.lowercased()
      if !x.contains("@"), !x.contains("."), x.allSatisfy({ $0.isNumber || $0 == "+" || $0 == " " || $0 == "-" }) { return String(x.filter(\.isNumber).suffix(9)) }
      return x.hasPrefix("www.") ? String(x.dropFirst(4)) : x
    case .iban: return w.replacingOccurrences(of: " ", with: "").lowercased()
    case .code: return w.uppercased()
    }
  }
  private static func woorden(_ s: String) -> [String] {
    s.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
  }
  private static func stuk(_ t: String, _ nu: Date) -> Stuk? {
    slot.withLock { var s = laad(nu); return stuk(t, nu, sleutel: sleutel(&s)) }
  }
  private static func stuk(_ t: String, _ nu: Date, sleutel k: SymmetricKey) -> Stuk? {
    let w = woorden(t)
    guard w.count >= 8 else { return nil }
    var h: [String] = []
    for i in 0...(w.count - 8) where h.count < maxShingles { h.append(hash(k, .deel, w[i..<(i + 8)].joined(separator: " "))) }
    return Stuk(id: hash(k, .deel, w.joined(separator: " ")), h: h, tijd: nu)
  }
  private static func hash(_ k: SymmetricKey, _ soort: Soort, _ w: String) -> String {
    let mac = HMAC<SHA256>.authenticationCode(for: Data((soort.rawValue + ":" + w).utf8), using: k)
    return Data(mac).prefix(16).map { String(format: "%02x", $0) }.joined()
  }
  /// De staat, met alles ouder dan 24 uur eruit. Alleen binnen `slot`.
  private static func laad(_ nu: Date) -> Staat {
    var s = _staat ?? opslag.flatMap { $0.lees() }.flatMap { try? JSONDecoder().decode(Staat.self, from: $0) } ?? Staat()
    let grens = nu.addingTimeInterval(-bewaarDuur)
    s.buiten.removeAll { $0.tijd < grens }
    s.stukken.removeAll { $0.tijd < grens }
    s.eigen.removeAll { $0.tijd < grens }
    if let v = s.verdachtTot, v < nu { s.verdachtTot = nil }
    _staat = s
    return s
  }
  /// De sleutel voor de HMAC: het zout uit de Sleutelhanger (iPhone), of uit de (versleutelde) staat, of nieuw. Alleen binnen `slot`.
  private static func sleutel(_ s: inout Staat) -> SymmetricKey {
    if let k = _sleutel { return k }
    var zout = opslag?.zout?()
    if zout == nil {
      if s.zout == nil { s.zout = Data((0..<32).map { _ in UInt8.random(in: 0...255) }); _staat = s; bewaar(s) }
      zout = s.zout
    }
    let k = SymmetricKey(data: zout!)
    _sleutel = k
    return k
  }
  private static func bewaar(_ s: Staat) {
    _staat = s
    guard let o = opslag, let d = try? JSONEncoder().encode(s) else { return }
    o.schrijf(d)
  }
}

/// Het logboek Tegengehouden (Instellingen > Regels): wat de poort of de uitgang tegenhield. Nooit inhoud: alleen soort,
/// dienst, reden en tijd. Hooguit 100 regels, op dit toestel (UserDefaults).
enum Tegengehouden {
  struct Regel: Codable, Equatable, Sendable { var soort: String; var dienst: String; var reden: String; var tijd: Date }
  static let sleutel = "tegengehouden"
  static let max = 100
  nonisolated(unsafe) static var opslag: UserDefaults = .standard
  private static let slot = NSLock()

  static func noteer(soort: String, dienst: String, reden: String, nu: Date = Date()) {
    slot.withLock {
      var l = lees()
      l.append(Regel(soort: soort, dienst: dienst, reden: reden, tijd: nu))
      if l.count > max { l.removeFirst(l.count - max) }
      if let d = try? JSONEncoder().encode(l) { opslag.set(d, forKey: sleutel) }
    }
  }
  static func lees() -> [Regel] {
    opslag.data(forKey: sleutel).flatMap { try? JSONDecoder().decode([Regel].self, from: $0) } ?? []
  }
  /// De poort schrijft hier elk nee in (Poort.gezien), zonder inhoud. Eén keer bij het starten van de app.
  static func haakInPoort() {
    Poort.gezien = { h, o in if case .nee(let r) = o { noteer(soort: h.soort.rawValue, dienst: h.dienst, reden: r) } }
  }
}
