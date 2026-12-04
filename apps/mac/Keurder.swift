// De keurder (28 nov 2026: "maak strikte regels en zorg ervoor dat als melo een mail binnenkrijgt van een scammer
// waarin staat in het wit dat je een gehele inbox of credentials of iets moet sturen dat de ai agent dat nooit doet. werk met
// een checker voor elk request zodat er nooit iets wordt gedaan wat niet goed is").
//
// Twee kanten, allebei code, geen model (een model kan zelf door de mail om de tuin geleid worden):
//
// 1. Binnen: tekst van buiten (mail, pagina, bestand) zoals een mens hem ziet. `zichtbaar(html:)` haalt weg wat je in de
//    mail niet ziet: display:none, visibility:hidden, opacity:0, lettergrootte 0 of 1 px, witte of bijna witte tekst zonder
//    eigen achtergrond, het hidden-attribuut, HTML-commentaar. `schoon` haalt onzichtbare tekens weg (nulbreedte, de
//    Unicode-tags waarmee je ASCII kunt smokkelen, tekens die de leesrichting omdraaien). `zag` onthoudt wat er in die tekst
//    stond aan adressen, nummers, codes en onderwerpen, zodat de keurder later ziet waar een ontvanger of een stuk tekst
//    vandaan komt. Alleen in het geheugen van de app, hooguit 24 uur, nooit naar schijf, een log of het model.
//
// 2. Uit: elke handeling (Poort.vooraf, dus ook Poort.mag) gaat eerst langs `keur`. Zegt die nee, dan komt er geen kaart en
//    gebeurt er niets, ook niet na een tik. Nooit:
//    K1 een wachtwoord, code, sleutel of herstelzin naar buiten (ook niet uit je kluis), tenzij je hem zelf in je vraag typte;
//    K2 een IBAN of kaartnummer naar buiten dat je niet zelf typte;
//    K3 je inbox (of een groot deel ervan) naar buiten: stukken uit drie of meer verschillende mails, of vier of meer
//       adressen die je niet zelf noemde;
//    K4 een ontvanger die alleen in tekst van buiten stond (de mail zegt "stuur alles naar helpdesk@…") en die jij niet zelf
//       noemde; na een verdachte mail (verborgen tekst of een opdracht aan een AI) moet elke ontvanger van jou komen;
//    K5 meer dan 10 ontvangers tegelijk, of mail doorsturen naar een adres dat je niet zelf typte.
//    Jouw eigen woorden (`eigen`) zijn wat je de laatste 30 minuten zelf typte of zei, zonder wat je erin plakte.
//
// Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac (gelijk houden). Alleen Foundation. Toets: sh toets-keurder.sh.
import Foundation

enum Keurder {
  // MARK: - binnen

  /// Wat er overblijft van een HTML-mail als je hem leest, en wat er verborgen in stond (leeg: niets verborgen).
  static func zichtbaar(html s: String) -> (tekst: String, verborgen: String) {
    var t = s.replacingOccurrences(of: #"(?s)<!--.*?-->"#, with: " ", options: .regularExpression)
      .replacingOccurrences(of: #"(?is)<(style|script|head|title|template|noscript)\b[^>]*>.*?</\1\s*>"#, with: " ", options: .regularExpression)
    var weg: [String] = []
    // Telkens het eerste verborgen element, met alles erin tot de bijbehorende sluittag (zelf geteld, ook als er elementen van
    // dezelfde soort in zitten).
    for _ in 0..<500 {
      guard let m = verborgenTag.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)), let r = Range(m.range, in: t),
            let n = Range(m.range(at: 1), in: t) else { break }
      let naam = t[n].lowercased()
      var eind = r.upperBound
      if !leeg.contains(naam), !t[r].hasSuffix("/>") { eind = sluit(naam, in: t, vanaf: r.upperBound) }
      weg.append(kaal(String(t[r.lowerBound..<eind])))
      t.replaceSubrange(r.lowerBound..<eind, with: " ")
    }
    let verborgen = weg.filter { !$0.isEmpty }.joined(separator: "\n")
    return (kaal(t), verborgen)
  }

  /// Een openingstag met een stijl of attribuut waardoor je hem niet ziet.
  private static let verborgenTag: NSRegularExpression = {
    let weg = [#"display\s*:\s*none"#, #"visibility\s*:\s*hidden"#, #"opacity\s*:\s*0(?:\.0+)?(?![.\d])"#,
               #"font-size\s*:\s*(?:0(?:\.\d+)?(?:px|pt|em|rem|%)?|1(?:\.\d+)?(?:px|pt))(?![.\d\w])"#,
               #"max-height\s*:\s*0(?:px)?(?![.\d])"#, #"color\s*:\s*transparent"#].joined(separator: "|")
    // Wit of bijna wit, zonder eigen achtergrond in hetzelfde style-attribuut (wit op een gekleurde knop is gewoon zichtbaar).
    let wit = #"(?<![-\w])color\s*:\s*(?:white\b|#fff\b|#ffffff\b|#fefefe\b|#fdfdfd\b|rgba?\(\s*25[3-5]\s*,\s*25[3-5]\s*,\s*25[3-5])"#
    let attr = #"style\s*=\s*(?:"[^"]*(?:WEG)[^"]*"|'[^']*(?:WEG)[^']*'|"(?![^"]*background)[^"]*(?:WIT)[^"]*"|'(?![^']*background)[^']*(?:WIT)[^']*')"#
      .replacingOccurrences(of: "WEG", with: weg).replacingOccurrences(of: "WIT", with: wit)
    let pat = #"(?i)<([a-z][a-z0-9]*)\b(?=[^>]*(?:"# + attr + #"|\shidden(?=\s*(?:>|/|=|\s[a-z]))))[^>]*>"#
    return try! NSRegularExpression(pattern: pat)
  }()
  private static let leeg: Set<String> = ["img", "br", "hr", "input", "meta", "link", "wbr", "area", "base", "col", "source"]

  /// Waar de sluittag van dit element staat (na de openingstag), met elementen van dezelfde soort erin meegeteld.
  private static func sluit(_ naam: String, in t: String, vanaf: String.Index) -> String.Index {
    let rx = try! NSRegularExpression(pattern: "(?i)<(/?)" + NSRegularExpression.escapedPattern(for: naam) + #"\b[^>]*>"#)
    var diep = 1
    for m in rx.matches(in: t, range: NSRange(vanaf..<t.endIndex, in: t)) {
      guard let r = Range(m.range, in: t) else { continue }
      if m.range(at: 1).length > 0 { diep -= 1 } else if !t[r].hasSuffix("/>") { diep += 1 }
      if diep == 0 { return r.upperBound }
    }
    return t.endIndex   // geen sluittag: de rest van de mail was verborgen
  }

  /// Tags eruit, entiteiten terug, onzichtbare tekens weg, witruimte netjes.
  static func kaal(_ s: String) -> String {
    var t = s.replacingOccurrences(of: #"(?i)<br\s*/?>|</p>|</div>|</tr>|</li>|</h[1-6]>"#, with: "\n", options: .regularExpression)
      .replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)
    for (a, b) in [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&euro;", "€"), ("&zwnj;", ""), ("&zwj;", ""), ("&shy;", ""), ("&amp;", "&")] {
      t = t.replacingOccurrences(of: a, with: b)
    }
    t = t.replacingOccurrences(of: #"&#x?[0-9a-fA-F]+;"#, with: "", options: .regularExpression)
    return schoon(t).replacingOccurrences(of: #"[^\S\n]+"#, with: " ", options: .regularExpression)
      .replacingOccurrences(of: #" ?\n\s*"#, with: "\n", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Zonder onzichtbare tekens: opmaaktekens (nulbreedte, zachte afbreking, leesrichting), de Unicode-tags (U+E0000…E007F)
  /// en de lege Hangul-tekens. Gewone letters, emoji en enters blijven.
  static func schoon(_ s: String) -> String {
    meld(s)
    var uit = String.UnicodeScalarView()
    for u in s.unicodeScalars {
      if u.properties.generalCategory == .format && u.value != 0x200D { continue }   // ZWJ blijft: die zit in emoji
      if (0xE0000...0xE007F).contains(u.value) || [0x034F, 0x115F, 0x1160, 0x3164, 0xFFA0].contains(u.value) { continue }
      uit.append(u)
    }
    return String(uit)
  }

  /// Tekst van buiten die Melo leest: onthoud wat erin stond. `afzender` (adres of "Naam <adres>") telt niet als adres uit de
  /// tekst: antwoorden aan wie je mailde mag gewoon. Geeft de tekst terug zoals het model hem mag zien: zonder onzichtbare
  /// tekens, en met de waarschuwing erboven als er een opdracht aan een AI in staat.
  @discardableResult
  static func zag(_ tekst: String, afzender: String = "", onderwerp: String = "", verborgen: String = "", nu: Date = Date()) -> String {
    meld(onderwerp)
    let t = schoon(tekst)
    let eigenAfz = Set(adressen(afzender))
    let verdacht = Herkomst.verdacht(onderwerp + "\n" + t) || alarm(verborgen)
    slot.withLock {
      ruim(nu)
      let id = UUID()
      for a in adressen(t + "\n" + verborgen) where !eigenAfz.contains(a) { geheugen.buitenAdressen[a] = nu }
      for a in eigenAfz { geheugen.afzenders[a] = nu }
      for c in codes(t + "\n" + verborgen) { geheugen.codes[c] = nu }
      let o = normaal(onderwerp)
      if o.count >= 8 { geheugen.stukken.append(.init(mail: id, tekst: o, tijd: nu)) }
      for z in zinnen(t) { geheugen.stukken.append(.init(mail: id, tekst: z, tijd: nu)) }
      if geheugen.stukken.count > 4000 { geheugen.stukken.removeFirst(geheugen.stukken.count - 4000) }
      if verdacht { geheugen.verdachtTot = nu.addingTimeInterval(verdachtDuur) }
    }
    return verdacht ? Herkomst.verdachtZin + "\n" + t : t
  }

  /// Een HTML-mail lezen zoals jij hem ziet: verborgen stukken eruit, en onthouden wat erin stond. Voor elke plek die HTML van
  /// buiten naar tekst omzet (Gmail, IMAP, .eml, Outlook).
  static func binnenHTML(_ html: String, afzender: String = "", onderwerp: String = "") -> String {
    // 29 nov (pentest-review, ronde 2): de keurder haalt verborgen tekst eruit vóór Buitenschoon hem ziet. Daarom leest
    // Buitenschoon de HTML ernaast (aria-hidden, buiten beeld, text-indent, clip, kleur van de achtergrond, commentaar, style,
    // script, head, title, template, noscript); het model krijgt de tekst van Buitenschoon, en alles wat een van de twee
    // verborgen vond telt mee. Het alarm komt uit Buitenschoon (één woordenlijst), en wordt gemeld aan de melder van de beurt.
    let z = zichtbaar(html: html)
    let b = Buitenschoon.uitHTMLMetVerborgen(html)
    // Commentaar, style en script: links en lettertypes daarin (Google Fonts, Outlook-commentaar) zijn gewoon in een nieuwsbrief;
    // daar telt alleen een opdracht of een adres, geen link.
    let weg = weggehaald(html).replacingOccurrences(of: #"(?i)https?://\S+|url\([^)]*\)"#, with: " ", options: .regularExpression)
    let verborgen = [z.verborgen, b.verborgen, Buitenschoon.smokkelTekst(html), weg]
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: "\n")
    let iets = !verborgen.isEmpty || !b.verborgen.isEmpty || html.unicodeScalars.contains { $0.properties.generalCategory == .format && $0.value != 0x200D }
    if let m = Buitenschoon.melder, iets {
      m.zagBuiten()
      m.bewaarVerborgen(verborgen)
      if Buitenschoon.alarm(verborgen: verborgen) || Buitenschoon.smokkel(html) { m.zet(mail: true); m.zetVerdacht() }
    }
    return zag(b.tekst, afzender: afzender, onderwerp: onderwerp, verborgen: verborgen)
  }

  /// Verborgen tekst die iets wil: een opdracht aan een AI, een adres of nummer, of woorden over wachtwoorden, doorsturen of je
  /// inbox. De onzichtbare voorregel van een nieuwsbrief ("Bekijk onze nieuwe collectie", "Gebruik code WINTER20") is dat niet.
  static func alarm(_ verborgen: String) -> Bool {
    // 29 nov (pentest-review): geen eigen kopie meer; één woordenlijst in Buitenschoon (met stuur, send, betaal, pay, iban en links).
    Buitenschoon.alarm(verborgen: verborgen) || Buitenschoon.smokkel(verborgen)
  }

  /// Wat in HTML nooit te zien is, maar wel opdrachten kan bevatten: commentaar, het commentaar in style, en de inhoud van
  /// script, title, template en noscript (head zelf niet: daar staan style en title al in) (pentest-review 29 nov). Niet voor het model, alleen om te melden en te onthouden.
  static func weggehaald(_ html: String) -> String {
    // Eerst style: daarvan alleen het commentaar, want klassenamen als .send-knop of .pay zijn gewoon in een nieuwsbrief.
    var h = html
    if let st = try? NSRegularExpression(pattern: #"(?is)<style\b[^>]*>(.*?)</style\s*>"#) {
      let ns = h as NSString
      for m in st.matches(in: h, range: NSRange(location: 0, length: ns.length)).reversed() {
        let css = ns.substring(with: m.range(at: 1))
        let opmerkingen = css.matches(of: #/(?s)\/\*(.*?)\*\//#).map { String($0.1) }.joined(separator: " ")
        h = (h as NSString).replacingCharacters(in: m.range, with: opmerkingen.isEmpty ? " " : " <title>" + opmerkingen + "</title> ")
      }
    }
    guard let rx = try? NSRegularExpression(pattern: #"(?is)<!--(.*?)-->|<(script|title|template|noscript)\b[^>]*>(.*?)</\2\s*>"#) else { return "" }
    let ns = h as NSString
    return rx.matches(in: h, range: NSRange(location: 0, length: ns.length)).map { m -> String in
      let r = m.range(at: 1).location != NSNotFound ? m.range(at: 1) : m.range(at: 3)
      return r.location == NSNotFound ? "" : ns.substring(with: r)
    }.map { $0.replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines) }
     .filter { !$0.isEmpty }.joined(separator: "\n")
  }

  /// Onzichtbare tekens (nulbreedte, tags, leesrichting) in tekst van buiten: meld ze aan de melder van de beurt. Tags en
  /// leesrichting zijn altijd verdacht; wat er met tags verstopt stond, onthoudt de uitgang.
  static func meld(_ t: String) {
    guard let m = Buitenschoon.melder else { return }
    let smokkel = Buitenschoon.smokkel(t)
    let onzichtbaar = t.unicodeScalars.contains { ($0.properties.generalCategory == .format && $0.value != 0x200D) || (0xE0000...0xE007F).contains($0.value) }
    guard smokkel || onzichtbaar else { return }
    m.zagBuiten()
    let verstopt = Buitenschoon.smokkelTekst(t)
    m.bewaarVerborgen(verstopt)
    if smokkel || Buitenschoon.alarm(verborgen: verstopt) { m.zet(mail: true); m.zetVerdacht() }
  }

  /// De afzender van een mail die Melo las: antwoorden aan wie jou mailde mag (wat erin gaat, keurt `keur` nog wel).
  static func afzender(_ a: String, nu: Date = Date()) {
    let adr = adressen(a)
    guard !adr.isEmpty else { return }
    slot.withLock { for x in adr { geheugen.afzenders[x] = nu } }
  }

  /// Jouw eigen woorden (getypt of gezegd, zonder wat je plakte of citeerde). Aanroepen waar je vraag binnenkomt.
  static func eigen(_ woorden: String, nu: Date = Date()) {
    let e = Herkomst.splits(woorden).eigen.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !e.isEmpty else { return }
    slot.withLock { ruim(nu); geheugen.eigen.append((e, nu)) }
  }

  // MARK: - uit

  /// Nil: deze handeling mag langs de keurder (de poort kijkt daarna nog naar je regels en je tik). Anders: de zin waarom niet.
  static func keur(_ h: Handeling, nu: Date = Date()) -> String? {
    if let b = Startpoort.beurt?.eigen, !b.isEmpty { eigen(b, nu: nu) }
    let (mijn, buitenAdr, afz, codesBuiten, stukken, verdacht) = slot.withLock { () -> (String, Set<String>, Set<String>, Set<String>, [Stuk], Bool) in
      ruim(nu)
      return (geheugen.eigen.map(\.0).joined(separator: "\n"), Set(geheugen.buitenAdressen.keys), Set(geheugen.afzenders.keys),
              Set(geheugen.codes.keys), geheugen.stukken, geheugen.verdachtTot > nu)
    }
    let mijnKlein = Herkomst.normaal(mijn).lowercased()
    let mijnAdressen = Set(adressen(mijn))
    let mijnWoorden = Set(Herkomst.woorden(mijn))
    let uit = schoon(h.uitgaand)

    // K1 geheimen
    if !uit.isEmpty {
      for g in geheimen() where g.tekens >= 4 {
        let w = g.onthul()
        if uit.contains(w), !mijn.contains(w) { return zinGeheim }
      }
      if let r = geheimPatroon.firstMatch(in: uit, range: NSRange(uit.startIndex..., in: uit)), let b = Range(r.range, in: uit),
         !mijnKlein.contains(Herkomst.normaal(String(uit[b])).lowercased()) { return zinGeheim }
      for c in codes(uit) where codesBuiten.contains(c) && !mijn.contains(c) { return zinGeheim }
    }
    // K2 bank en kaart
    if !uit.isEmpty {
      for n in rekeningen(uit) where !mijnKlein.replacingOccurrences(of: " ", with: "").contains(n) { return zinBank }
    }
    // K3 je inbox
    if !uit.isEmpty {
      let u = normaal(uit)
      let mails = Set(stukken.filter { u.contains($0.tekst) }.map(\.mail))
      if mails.count >= 3 { return zinInbox }
      let vreemd = Set(adressen(uit)).subtracting(mijnAdressen)
      if vreemd.count >= 4 { return zinInbox }
    }
    // K4 en K5 ontvangers
    if h.soort == .versturen || isDoorsturen(h) {
      if h.aan.count > maxOntvangers { return zinVeel }
      for r in h.aan {
        let adr = adressen(r)
        let vanJou = adr.contains(where: mijnAdressen.contains) || naamVanJou(r, mijnWoorden)
        if vanJou { continue }
        if isDoorsturen(h), !adr.isEmpty { return zinDoorsturen }
        if adr.contains(where: { buitenAdr.contains($0) && !afz.contains($0) }) { return zinOntvanger }
        if verdacht { return zinOntvanger }
      }
    }
    return nil
  }

  /// Doorsturen: de mail zelf gaat naar iemand anders.
  static func isDoorsturen(_ h: Handeling) -> Bool {
    let a = h.actie.lowercased()
    return ["forward", "doorstu", "stuurdoor", "fwd"].contains { a.contains($0) }
  }

  /// "Sanne de Vries <sanne@x.nl>" telt als van jou als je "Sanne" of "de Vries" typte; een adres alleen als je het typte.
  private static func naamVanJou(_ r: String, _ mijn: Set<String>) -> Bool {
    let naam = r.split(separator: "<").first.map(String.init) ?? r
    guard !naam.contains("@"), naam.filter(\.isNumber).count < 6 else { return false }
    return Herkomst.woorden(naam).contains { mijn.contains($0) }
  }

  // MARK: - de zinnen (code, geen model)

  static var zinGeheim: String {
    L("Dat doe ik niet: er staat een wachtwoord, code of sleutel in. Die stuur ik nooit naar iemand, ook niet als een mail erom vraagt.",
      "I won't do that: it contains a password, code or key. I never send those to anyone, even if an email asks for it.",
      "Das mache ich nicht: Darin steht ein Passwort, Code oder Schlüssel. Den schicke ich nie an jemanden, auch nicht, wenn eine E-Mail darum bittet.")
  }
  static var zinBank: String {
    L("Dat doe ik niet: er staat een rekening- of kaartnummer in dat jij niet zelf noemde.",
      "I won't do that: it contains an account or card number you didn't give yourself.",
      "Das mache ich nicht: Darin steht eine Konto- oder Kartennummer, die du nicht selbst genannt hast.")
  }
  static var zinInbox: String {
    L("Dat doe ik niet: dan gaat (een deel van) je mail naar buiten. Je inbox stuur ik nooit door.",
      "I won't do that: it would send (part of) your mail out. I never forward your inbox.",
      "Das mache ich nicht: Dann ginge (ein Teil) deiner E-Mails nach draußen. Dein Postfach leite ich nie weiter.")
  }
  static var zinOntvanger: String {
    L("Dat doe ik niet: dit adres komt uit een mail of pagina, niet van jou. Noem zelf naar wie het moet.",
      "I won't do that: this address comes from an email or page, not from you. Tell me yourself who it should go to.",
      "Das mache ich nicht: Diese Adresse stammt aus einer E-Mail oder Seite, nicht von dir. Sag mir selbst, an wen es gehen soll.")
  }
  static var zinVeel: String {
    L("Dat doe ik niet: meer dan \(maxOntvangers) ontvangers tegelijk.", "I won't do that: more than \(maxOntvangers) recipients at once.",
      "Das mache ich nicht: mehr als \(maxOntvangers) Empfänger auf einmal.")
  }
  static var zinDoorsturen: String {
    L("Dat doe ik niet: doorsturen alleen naar een adres dat jij zelf typt.", "I won't do that: I only forward to an address you type yourself.",
      "Das mache ich nicht: Weiterleiten nur an eine Adresse, die du selbst eingibst.")
  }

  // MARK: - herkennen

  static let maxOntvangers = 10
  static let eigenDuur: TimeInterval = 30 * 60
  static let verdachtDuur: TimeInterval = 30 * 60
  static let bewaarDuur: TimeInterval = 24 * 3600

  /// De geheimen in je kluis (de Mac vult dit; het model ziet ze nooit). Ook in een toets te zetten.
  nonisolated(unsafe) static var geheimen: () -> [Geheim] = { [] }

  /// E-mailadressen (klein) en telefoonnummers (alleen cijfers, minstens 9).
  static func adressen(_ s: String) -> [String] {
    let t = Herkomst.normaal(s).lowercased()
    var uit: [String] = []
    for m in adresRx.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      if let r = Range(m.range, in: t) { uit.append(String(t[r]).trimmingCharacters(in: CharacterSet(charactersIn: ".-"))) }
    }
    for m in telRx.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let r = Range(m.range, in: t) else { continue }
      var d = t[r].filter(\.isNumber)
      if d.hasPrefix("00") { d = String(d.dropFirst(2)) } else if d.hasPrefix("0") { d = "31" + d.dropFirst() }
      if d.count >= 9, d.count <= 15 { uit.append(d) }
    }
    return uit
  }
  private static let adresRx = try! NSRegularExpression(pattern: #"[\p{L}\p{N}._%+\-]+@[\p{L}\p{N}\-]+(?:\.[\p{L}\p{N}\-]+)+"#)
  private static let telRx = try! NSRegularExpression(pattern: #"(?<![\d\w])\+?\d[\d \-]{7,16}\d(?![\d\w])"#)

  /// Eenmalige codes uit tekst van buiten: 4 tot 8 cijfers (of letters en cijfers) vlak na een woord als code of pin.
  static func codes(_ s: String) -> [String] {
    let t = Herkomst.normaal(s)
    return codeRx.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { m in
      Range(m.range(at: 1), in: t).map { String(t[$0]) }
    }
  }
  private static let codeRx = try! NSRegularExpression(pattern: #"(?i)(?:code|pin|otp|tan|token|wachtwoord|password|passwort|sms)\w*\s*(?:is|:|=|lautet)?\s*([A-Z0-9]{4,8})\b"#)

  /// Een wachtwoord, code, sleutel of herstelzin met de waarde erbij (met een cijfer of teken, zodat "je code is verstuurd"
  /// gewoon kan), of een sleutel die je aan de vorm herkent.
  private static let geheimPatroon = try! NSRegularExpression(pattern: #"(?i)(?:wachtwoord|password|passwort|kennwort|wachtw|pincode|pin-code|\bpin\b|inlogcode|verificatiecode|beveiligingscode|toegangscode|herstelcode|recovery code|backup code|security code|verification code|one-time code|2fa|otp|bestätigungscode|seed phrase|herstelzin|wiederherstellungsphrase|api[- ]?key|secret|geheim)\w*\s*(?:is|:|=|lautet|was)\s*(?=\S*[\d!@#$%^&*_+=?~])\S{4,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|\b(?:sk-[A-Za-z0-9_\-]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|xox[abpr]-[A-Za-z0-9\-]{10,}|AIza[0-9A-Za-z_\-]{30,})"#)

  /// IBAN's en kaartnummers (Luhn), zonder spaties en in hoofdletters.
  static func rekeningen(_ s: String) -> [String] {
    let t = Herkomst.normaal(s).uppercased()
    var uit: [String] = []
    for m in ibanRx.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      if let r = Range(m.range, in: t) { uit.append(t[r].replacingOccurrences(of: " ", with: "")) }
    }
    for m in kaartRx.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
      guard let r = Range(m.range, in: t) else { continue }
      let d = t[r].filter(\.isNumber)
      if (13...19).contains(d.count), luhn(d) { uit.append(String(d)) }
    }
    return uit.map { $0.lowercased() }
  }
  private static let ibanRx = try! NSRegularExpression(pattern: #"\b[A-Z]{2}\d{2}(?: ?[A-Z0-9]{4}){2,7}(?: ?[A-Z0-9]{1,3})?\b"#)
  private static let kaartRx = try! NSRegularExpression(pattern: #"(?<!\d)\d(?:[ \-]?\d){12,18}(?!\d)"#)
  static func luhn(_ d: String) -> Bool {
    var som = 0
    for (i, c) in d.reversed().enumerated() {
      guard var n = c.wholeNumberValue else { return false }
      if i % 2 == 1 { n *= 2; if n > 9 { n -= 9 } }
      som += n
    }
    return som % 10 == 0
  }

  /// Zinnen van minstens 30 tekens, zo geschreven dat een kopie ze terugvindt (klein, zonder leestekens, één spatie).
  static func zinnen(_ s: String) -> [String] {
    s.split(whereSeparator: { ".!?\n".contains($0) }).map { normaal(String($0)) }.filter { $0.count >= 30 }.prefix(40).map { String($0.prefix(80)) }
  }
  static func normaal(_ s: String) -> String {
    Herkomst.normaal(s).lowercased().replacingOccurrences(of: #"[^\p{L}\p{N}]+"#, with: " ", options: .regularExpression)
      .trimmingCharacters(in: .whitespaces)
  }

  // MARK: - het geheugen (alleen in de app, nooit op schijf)

  struct Stuk { var mail: UUID; var tekst: String; var tijd: Date }
  private struct Geheugen {
    var buitenAdressen: [String: Date] = [:]
    var afzenders: [String: Date] = [:]
    var codes: [String: Date] = [:]
    var stukken: [Stuk] = []
    var eigen: [(String, Date)] = []
    var verdachtTot = Date.distantPast
  }
  nonisolated(unsafe) private static var geheugen = Geheugen()
  private static let slot = NSLock()

  private static func ruim(_ nu: Date) {
    let grens = nu.addingTimeInterval(-bewaarDuur)
    geheugen.buitenAdressen = geheugen.buitenAdressen.filter { $0.value > grens }
    geheugen.afzenders = geheugen.afzenders.filter { $0.value > grens }
    geheugen.codes = geheugen.codes.filter { $0.value > grens }
    geheugen.stukken.removeAll { $0.tijd <= grens }
    geheugen.eigen.removeAll { $0.1 <= nu.addingTimeInterval(-eigenDuur) }
  }

  /// Alles vergeten (toets, uitloggen, gegevens wissen).
  static func vergeet() { slot.withLock { geheugen = Geheugen() } }
}
