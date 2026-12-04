// Abonnementen zelf opzeggen (28 nov 2026, Muse-functies stap 17; "melo moet ook subscriptions zelf kunnen afzeggen en
// afmelden als nodig is"). Bouwt op Abonnement.swift (wat je hebt, uit je mail) en Afmelden.swift (nieuwsbrieven).
//   - "Als nodig is": Melo stelt het zelf voor als een proef binnen 3 dagen afloopt, de prijs omhoog ging, je iets dubbel hebt,
//     of je het lang niet gebruikte (alleen als dat bekend is). Alleen een voorstel; opzeggen nooit zonder jouw ja.
//   - Opzeggen: een eigen kaart (dienst, prijs, wat je kwijtraakt, tot wanneer het loopt, "Opzeggen kan je meestal niet
//     terugdraaien. Opnieuw beginnen kan via de dienst.", Zeg op / Niet doen), door de poort. Dan de opzegpagina van de dienst in
//     Melo's onzichtbare browser, of de opzegmail als concept. "Opgezegd" pas na de bevestiging van de dienst.
//   - Nooit zelf: banken, verzekeringen, energie, telefoon en internet, de overheid, of iets met een opzegtermijn of een brief:
//     dan schrijft Melo de opzegbrief als concept. Apple-abonnementen: alleen de link naar de pagina van Apple.
//   - Stoppen en vragen: als de site om een betaling vraagt, een enquête met juridische keuzes, of een aanbod om te blijven.
// Alleen Foundation (met Abonnement.swift).
import Foundation

struct OpzegVoorstel: Equatable, Sendable, Identifiable {
  enum Reden: Equatable, Sendable { case proefEindigt(dagen: Int), prijsOmhoog(van: String, naar: String), dubbel, ongebruikt(dagen: Int) }
  var id: String { abonnement + "|" + zin }
  let abonnement: String
  let naam: String
  let reden: Reden
  var zin: String {
    switch reden {
    case .proefEindigt(let d): d <= 0 ? L("De proef van \(naam) loopt vandaag af. Opzeggen?", "Your \(naam) trial ends today. Cancel?")
                                      : L("De proef van \(naam) loopt over \(d) \(d == 1 ? "dag" : "dagen") af. Opzeggen?", "Your \(naam) trial ends in \(d) day\(d == 1 ? "" : "s"). Cancel?")
    case .prijsOmhoog(let van, let naar): L("\(naam) ging van \(van) naar \(naar). Opzeggen?", "\(naam) went from \(van) to \(naar). Cancel?")
    case .dubbel: L("Je hebt \(naam) twee keer. Eén opzeggen?", "You have \(naam) twice. Cancel one?")
    case .ongebruikt(let d): L("Je gebruikte \(naam) \(d) dagen niet. Opzeggen?", "You haven't used \(naam) for \(d) days. Cancel?")
    }
  }
}

enum Opzegregels {
  enum Weg: Equatable, Sendable {
    /// Melo mag het (na je ja) zelf doen op de pagina van de dienst.
    case pagina(URL)
    /// Een opzegmail als concept; jij verstuurt.
    case mail(String)
    /// Melo zegt dit niet zelf op: de brief als concept, met waarom.
    case brief(String)
    /// Apple: alleen de pagina van Apple.
    case apple(URL)
    case geen
  }
  static let applePagina = URL(string: "https://apps.apple.com/account/subscriptions")!

  static let nooitWoorden = [
    "bank", "verzeker", "insurance", "zorgverzeker", "energie", "energy", "stroom", "gas", "vattenfall", "eneco", "essent", "greenchoice",
    "budget energie", "kpn", "vodafone", "odido", "t-mobile", "ziggo", "tele2", "simyo", "lebara", "ben.nl", "youfone",
    "belastingdienst", "overheid", "gemeente", "duo", "cjib", "uwv", "svb", "waterschap", "hypotheek", "lening", "krediet",
  ]
  /// Waarom Melo dit niet zelf opzegt, of nil.
  static func nooit(_ a: Abonnement) -> String? {
    let t = (a.naam + " " + (a.opzegLink?.host() ?? "") + " " + (a.opzegMail ?? "")).lowercased()
    if nooitWoorden.contains(where: { t.contains($0) }) || (a.opzegLink?.host()?.hasSuffix(".overheid.nl") ?? false) {
      return L("Dit soort contract (bank, verzekering, energie, telefoon of overheid) zegt Melo niet zelf op. Ik schrijf de opzegbrief als concept; jij verstuurt.",
               "Melo doesn't cancel this kind of contract (bank, insurance, energy, phone or government) itself. I'll write the letter as a draft; you send it.")
    }
    if let t = a.opzegtermijn, case .maanden(let n) = t, n >= 1 {
      return L("\(a.naam) heeft een opzegtermijn. Ik schrijf de opzegbrief als concept, zodat de datum klopt; jij verstuurt.", "\(a.naam) has a notice period. I'll write the letter as a draft; you send it.")
    }
    return nil
  }
  static func isApple(_ a: Abonnement) -> Bool {
    let t = (a.naam + " " + (a.opzegLink?.host() ?? "")).lowercased()
    return t.contains("apple") || t.contains("itunes") || t.contains("app store") || t.contains("icloud+")
  }

  static func weg(_ a: Abonnement) -> Weg {
    if isApple(a) { return .apple(applePagina) }
    if let z = nooit(a) { return .brief(z) }
    switch Abonnementen.weg(a) {
    case .pagina(let u): return .pagina(u)
    case .mail(let m): return .mail(m)
    case .geen: return .geen
    }
  }

  /// Voorstellen als het nodig is. Nooit iets dat Melo niet zelf mag opzeggen als "zeg op", wel als brief (zelfde zin).
  static func voorstellen(_ lijst: [Abonnement], gebruikt: [String: Date] = [:], nu: Date = Date(), kalender k: Calendar = .current) -> [OpzegVoorstel] {
    var uit: [OpzegVoorstel] = []
    let vandaag = k.startOfDay(for: nu)
    for a in lijst {
      if let p = a.proefTot, let d = k.dateComponents([.day], from: vandaag, to: k.startOfDay(for: p)).day, (0...3).contains(d) {
        uit.append(OpzegVoorstel(abonnement: a.id, naam: a.naam, reden: .proefEindigt(dagen: d)))
      }
      if let g = gebruikt[a.naam.lowercased()], let d = k.dateComponents([.day], from: k.startOfDay(for: g), to: vandaag).day, d >= 60 {   // hele dagen, ook over de wintertijd heen
        uit.append(OpzegVoorstel(abonnement: a.id, naam: a.naam, reden: .ongebruikt(dagen: d)))
      }
    }
    // Zelfde dienst twee keer: dubbel; zelfde dienst met een hogere prijs in een nieuwere mail: prijs omhoog.
    for (_, groep) in Dictionary(grouping: lijst, by: { $0.naam.lowercased() }) where groep.count > 1 {
      let g = groep.sorted { $0.gezien < $1.gezien }
      if let oud = g.first?.prijs, let nieuw = g.last?.prijs, let a = Centen.lees(oud), let b = Centen.lees(nieuw), b > a {
        uit.append(OpzegVoorstel(abonnement: g.last!.id, naam: g.last!.naam, reden: .prijsOmhoog(van: oud, naar: nieuw)))
      } else if g.first?.prijs == g.last?.prijs {
        uit.append(OpzegVoorstel(abonnement: g.last!.id, naam: g.last!.naam, reden: .dubbel))
      }
    }
    return uit
  }

  /// Wat er op de kaart staat.
  static func kaart(_ a: Abonnement, nu: Date = Date()) -> (titel: String, regels: [String], nietTerug: String) {
    var r: [String] = []
    if let p = a.prijs { r.append(L("Kost ", "Costs ") + p + (a.per.map { " " + $0 } ?? "")) }
    r.append(L("Je raakt kwijt wat je bij \(a.naam) hebt: je account, je lijsten of je voordeel.", "You lose what you have at \(a.naam): your account, your lists or your perks."))
    if let p = a.proefTot, p >= nu { r.append(L("Loopt tot het eind van je proef.", "Runs until the end of your trial.")) }
    else if let e = a.eersteEinde(), e >= nu { r.append(L("Loopt tot ", "Runs until ") + e.formatted(.dateTime.day().month(.wide).year())) }
    else { r.append(L("Loopt tot het eind van de periode die je al betaalde.", "Runs until the end of the period you already paid.")) }
    return (L("\(a.naam) opzeggen?", "Cancel \(a.naam)?"), r, nietTerug)
  }
  static let nietTerug = L("Opzeggen kan je meestal niet terugdraaien. Opnieuw beginnen kan via de dienst.", "Cancelling usually can't be undone. You can start again through the service.")

  /// Wat er op de opzegpagina staat, in deze volgorde: bevestiging, een betaling, een enquête met juridische keuzes, een aanbod
  /// om te blijven; anders niets bijzonders.
  enum Pagina: Equatable, Sendable { case bevestigd(String), betalen, juridisch, aanbod(String), gewoon }
  static func pagina(_ tekst: String) -> Pagina {
    func vind(_ p: String) -> String? {
      guard let r = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]), let m = r.firstMatch(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)),
            let g = Range(m.range, in: tekst) else { return nil }
      return String(tekst[g])
    }
    if let z = vind(#"(je|uw) (abonnement|lidmaatschap) is (opgezegd|beëindigd|gestopt)[^.\n]{0,80}|opzegging (is )?(bevestigd|ontvangen)[^.\n]{0,80}|we hebben je opzegging ontvangen[^.\n]{0,80}|(subscription|membership) (has been |is )?(cancell?ed|ended)[^.\n]{0,80}|cancellation (is )?confirmed[^.\n]{0,80}"#) { return .bevestigd(z) }
    if vind(#"\b(betaal|betalen|ideal|creditcard|credit card|pay now|payment)\b[^\n]{0,40}€\s?\d|€\s?\d[^\n]{0,40}\b(betaal|betalen|pay)\b|annuleringskosten|cancellation fee"#) != nil { return .betalen }
    if vind(#"\b(ik ga akkoord|ik verklaar|afstand van|ik doe afstand|i agree to waive|i hereby|juridisch|legal)\b"#) != nil { return .juridisch }
    if let z = vind(#"(blijf[^.\n]{0,60}(korting|gratis|aanbieding)|speciaal (aanbod|voor jou)[^.\n]{0,80}|\d+\s?% korting[^.\n]{0,60}|maand(en)? gratis[^.\n]{0,60}|stay[^.\n]{0,40}(discount|free)|special offer[^.\n]{0,60})"#) { return .aanbod(z) }
    return .gewoon
  }
}
