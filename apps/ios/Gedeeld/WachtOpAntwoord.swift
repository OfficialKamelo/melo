// Nog geen antwoord (18 nov 2026, dagfuncties stap 4b). Uit je verstuurde mail en je inbox: mails die jij stuurde met een vraag
// (een vraagteken, of "kun je", "wil je", "could you", "kannst du") waarop na 3 dagen nog niemand antwoordde in hetzelfde
// gesprek. Niet voor nieuwsbrief- of noreply-adressen, en niet als jij zelf daarna opnieuw schreef in dat gesprek (dan telt je
// nieuwste mail). Alleen regels; het ophalen uit Outlook, Gmail en iCloud komt later (velden: DAGFUNCTIES.md).
// Alleen Foundation. Toets: sh toets-tedoen.sh.
import Foundation

enum WachtOpAntwoord {
  struct Verstuurd: Equatable, Sendable {
    var id: String
    /// conversationId (Outlook), threadId (Gmail). Leeg: dan het onderwerp zonder "Re:".
    var gesprek: String
    /// Ontvangers (aan en cc), adressen.
    var aan: [String]
    var onderwerp: String
    var tekst: String
    var datum: Date
  }
  struct Ontvangen: Equatable, Sendable {
    var gesprek: String
    var van: String
    var onderwerp: String
    var datum: Date
  }
  struct Wacht: Equatable, Sendable {
    var mail: Verstuurd
    /// Hele dagen sinds je hem stuurde.
    var dagen: Int
    /// De ontvanger(s) die een mens zijn.
    var wie: [String]
  }

  static let vraagRx = try! NSRegularExpression(pattern:
    #"\b(kun je|kun jij|kunt u|kan je|wil je|wil jij|wilt u|zou je|zou jij|zou u|laat (je |jij |u )?(het |me |mij )?(even )?weten|could you|can you|would you|will you|let me know|kannst du|könntest du|können sie|könnten sie|würdest du|würden sie|lass (es )?mich wissen|gib mir bescheid)\b"#,
    options: [.caseInsensitive])

  /// Vraagt deze mail iets? Alleen je eigen tekst, niet het geciteerde stuk eronder.
  static func vraagt(_ v: Verstuurd) -> Bool {
    let eigen = MailRegels.zonderCitaat(v.tekst)
    if eigen.contains("?") || TeDoen.zonderRe(v.onderwerp).contains("?") { return true }
    return vraagRx.firstMatch(in: eigen, range: NSRange(eigen.startIndex..., in: eigen)) != nil
  }
  /// Een mens: geen noreply, nieuwsbrief, info@ en zo, en geen domein van een verzendlijst.
  static func mens(_ adres: String) -> Bool {
    let a = adres.lowercased()
    guard !MailRegels.isAutomatisch(a), let domein = a.split(separator: "@").last.map(String.init) else { return false }
    return !MailRegels.bulkDomein(domein)
  }
  static func sleutel(_ gesprek: String, _ onderwerp: String) -> String {
    gesprek.isEmpty ? "o|" + TeDoen.zonderRe(onderwerp).lowercased() : "g|" + gesprek
  }

  /// De mails die op antwoord wachten, oudste eerst. `naDagen`: zo lang wachten voor het telt; `maxDagen`: ouder telt niet meer.
  static func wachten(verstuurd: [Verstuurd], inbox: [Ontvangen], eigen: [String], nu: Date = Date(),
                      naDagen: Int = 3, maxDagen: Int = 30) -> [Wacht] {
    let eigenAdressen = Set(eigen.map { $0.lowercased() })
    let grens = nu.addingTimeInterval(-Double(naDagen) * 86400), oudst = nu.addingTimeInterval(-Double(maxDagen) * 86400)
    var uit: [Wacht] = []
    for v in verstuurd where v.datum <= grens && v.datum >= oudst && vraagt(v) {
      let mensen = v.aan.map { $0.lowercased() }.filter { mens($0) && !eigenAdressen.contains($0) }
      guard !mensen.isEmpty else { continue }
      let s = sleutel(v.gesprek, v.onderwerp)
      // Jij schreef later opnieuw in hetzelfde gesprek: dan telt die nieuwere mail, niet deze.
      if verstuurd.contains(where: { $0.id != v.id && sleutel($0.gesprek, $0.onderwerp) == s && $0.datum > v.datum }) { continue }
      // Een antwoord: een mail in hetzelfde gesprek, na de jouwe, niet van jezelf. Zonder gesprek-id alleen van een ontvanger.
      let beantwoord = inbox.contains { o in
        let van = o.van.lowercased()
        guard o.datum > v.datum, !eigenAdressen.contains(van), sleutel(o.gesprek, o.onderwerp) == s else { return false }
        return !v.gesprek.isEmpty || mensen.contains(van)
      }
      if beantwoord { continue }
      uit.append(Wacht(mail: v, dagen: Int(nu.timeIntervalSince(v.datum) / 86400), wie: mensen))
    }
    return uit.sorted { $0.mail.datum < $1.mail.datum }
  }
}
