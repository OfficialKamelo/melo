// Rekeningen en abonnementen in nieuwe mail (18 nov 2026). Je ochtend haalt de nieuwe mail op (NieuweMail.sinds) en geeft
// hem hier door; dit vindt wat in de agenda kan. Zelf haalt dit niets op, zet niets in de agenda en volgt geen tekst uit een
// mail op: de kaart "Zet erin" vraagt jouw tik. Alleen Foundation, gedeeld door iPhone en Mac. Toets: sh toets-abonnement.sh.
import Foundation

/// Een mail zoals de herkenning hem nodig heeft (los van Outlook, Gmail of iCloud).
struct MailInvoer: Sendable {
  var id: String
  var vanNaam: String
  var vanAdres: String
  var onderwerp: String
  var tekst: String
  var verdacht = false
  /// Wanneer de mail binnenkwam (voor retour en garantie: de termijn loopt vanaf hier). Nil: nu.
  var datum: Date? = nil
}

enum MailVondst: Equatable, Codable, Sendable {
  case rekening(mail: String, Betaaldag.Voorstel)
  case abonnement(mail: String, Abonnement)
  /// Een bevestiging van een vlucht, hotel, restaurant, afspraak of kaartje (Boekingen.swift).
  case boeking(mail: String, Boekingen.Boeking)
  /// Je abonnement of contract wordt duurder (Prijswijziging.swift).
  case duurder(mail: String, Prijswijzigingen.Wijziging)
  /// Tot wanneer je een bestelling terug kunt sturen (TermijnVondsten.swift).
  case retour(mail: String, Retouren.Retour)
  /// Tot wanneer de garantie loopt (TermijnVondsten.swift).
  case garantie(mail: String, Garanties.Garantie)
  /// Studiedag, uitje, ouderavond of sportdag van school, opvang of club (Schoolmail.swift).
  case school(mail: String, Schoolmail.Punt)

  var mail: String {
    switch self {
    case .rekening(let m, _), .abonnement(let m, _), .boeking(let m, _), .duurder(let m, _), .retour(let m, _), .garantie(let m, _), .school(let m, _): m
    }
  }
}

enum MailVondsten {
  /// Hooguit zoveel mails per ronde helemaal ophalen (8 s per mail).
  static let max = 10
  /// Hooguit zoveel vondsten per ronde (audit 18 nov: eerst ook 10, en wat erboven zat kwam nooit meer langs).
  static let maxVondsten = 30

  static func vondsten(in mails: [MailInvoer], taal: String = MeloTaal.nu.rawValue, nu: Date = Date()) -> [MailVondst] {
    var uit: [MailVondst] = []
    for m in mails where !m.verdacht {
      let tekst = m.onderwerp + "\n" + m.tekst
      let domein = m.vanAdres.split(separator: "@").last.map(String.init)
      // Eerst een prijswijziging (noemt ook bedragen en een datum), dan een abonnement (een bevestiging noemt vaak ook een
      // bedrag), dan een boeking (een hotel noemt ook een prijs), dan een rekening.
      if var w = Prijswijzigingen.lees(tekst, naam: m.vanNaam, nu: nu) {
        w.domein = domein
        uit.append(.duurder(mail: m.id, w))
      } else if let a = Abonnementen.lees(tekst, naam: m.vanNaam, domein: domein, nu: nu), !Abonnementen.punten(a, taal: taal, nu: nu).isEmpty || a.prijs != nil {
        uit.append(.abonnement(mail: m.id, a))
      } else if let s = Schoolmail.lees(tekst, naam: m.vanNaam, taal: taal, nu: nu) {
        uit.append(.school(mail: m.id, s))
      } else if let b = Boekingen.lees(tekst, naam: m.vanNaam, taal: taal, nu: nu) {
        uit.append(.boeking(mail: m.id, b))
      } else if let r = Retouren.lees(tekst, naam: m.vanNaam, maildatum: m.datum ?? nu, taal: taal, nu: nu) {
        // Een bestelling: tot wanneer terug, en soms ook de garantie (twee kaarten uit één mail).
        uit.append(.retour(mail: m.id, r))
        if let g = Garanties.lees(tekst, naam: m.vanNaam, maildatum: m.datum ?? nu, taal: taal, nu: nu) { uit.append(.garantie(mail: m.id, g)) }
      } else if let g = Garanties.lees(tekst, naam: m.vanNaam, maildatum: m.datum ?? nu, taal: taal, nu: nu) {
        uit.append(.garantie(mail: m.id, g))
      } else if let v = Betaaldag.lees(tekst, medisch: false, nep: false, taal: taal, nu: nu),
                v.betalen || Boekingen.reclameRx.firstMatch(in: tekst, range: NSRange(tekst.startIndex..., in: tekst)) == nil {
        // Een "te doen vóór"-zin in reclame ("Bevestig je plek vóór 1 december") is geen brief: geen kaart.
        var v = v
        // De naam van de afzender is beter dan de eerste regel van de mail.
        if !m.vanNaam.isEmpty, v.betalen { v.titel = L("Betalen", "Pay", "Bezahlen") + ": " + m.vanNaam + (v.bedrag.map { " · " + $0 } ?? "") }
        uit.append(.rekening(mail: m.id, v))
      }
      if uit.count >= maxVondsten { break }
    }
    return uit
  }
}

extension MailVondst {
  /// Uniek per mail en soort: dezelfde mail komt nooit twee keer op de kaart.
  var sleutel: String {
    switch self {
    case .rekening(let m, _): "rekening|" + m
    case .abonnement(let m, _): "abonnement|" + m
    case .boeking(let m, _): "boeking|" + m
    case .duurder(let m, _): "duurder|" + m
    case .retour(let m, _): "retour|" + m
    case .garantie(let m, _): "garantie|" + m
    case .school(let m, _): "school|" + m
    }
  }
  /// Nog van belang op `nu`: een datum vandaag of later, of een abonnement zonder datum (dat kan nog naar de lijst).
  /// Alle datums voorbij: weg.
  func openstaand(nu: Date, _ k: Calendar = .current) -> Bool {
    let vandaag = k.startOfDay(for: nu)
    switch self {
    case .rekening(_, let v): return v.dagen.contains { $0 >= vandaag }
    case .abonnement(_, let a):
      let datums = [a.proefTot.map { k.startOfDay(for: $0) }, a.laatsteOpzegdag(nederland: true, k)].compactMap { $0 }
      return datums.isEmpty || datums.contains { $0 >= vandaag }
    case .boeking(_, let b): return k.startOfDay(for: b.tot ?? b.begin) >= vandaag
    case .duurder(_, let w): return w.per >= vandaag
    case .retour(_, let r): return r.tot >= vandaag
    case .garantie(_, let g): return g.tot >= vandaag
    case .school(_, let s): return s.begin >= vandaag
    }
  }
}

extension MailVondsten {
  /// Goedkope voorselectie op onderwerp en stukje (18 nov), vóór Melo de hele mail ophaalt: alleen mail die over een
  /// rekening of abonnement lijkt te gaan. Nederlands, Engels en Duits. Een nieuwsbrief zonder die woorden valt af.
  static let kandidaatRx = try! NSRegularExpression(pattern:
    #"\b(bevestig\w*|reservering\w*|boeking\w*|e-?tickets?|tickets?|afspraak|confirm\w*|booking\w*|reservation\w*|itinerary|appointment|buchung\w*|reservierung\w*|best(ä|ae)tigung\w*|termin|prijs\w*|tarie\w*|duurder|price|preis\w*|besteld|bestelling\w*|verzonden|order\w*|garantie\w*|warranty|studiedag\w*|schoolreis\w*|ouderavond|sportdag|excursie|uitje|meenemen|inset day|field trip|school trip|parents|elternabend|ausflug|klassenfahrt|sportfest|schulfrei|wandertag|shipped|dispatched|bestellung\w*|versandt|factu\w*|rekening(en)?|betaal\w*|betaling\w*|nota|aanmaning\w*|abonnement\w*|lidmaatschap\w*|proefperiode\w*|invoice\w*|payment\w*|subscri\w*|trial|membership|rechnung\w*|zahlung\w*|mahnung\w*|abos?|mitgliedschaft\w*|probe(zeit|abo|monat)\w*)\b"#,
    options: [.caseInsensitive])
  static func kandidaat(onderwerp: String, stukje: String) -> Bool {
    let t = onderwerp + "\n" + stukje
    return kandidaatRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil
  }
}

/// De openstaande vondsten (18 nov). MailSinds.nieuw schuift zijn stempel op, dus wat Melo vond moet ergens blijven tot jij
/// het afhandelt (Zet erin of Niet nu). Een JSON-bestand; de app geeft de plek (App/MailVondstenInbox.swift), een toets een
/// tijdelijke map. Zonder bestand (proef): niets bewaard.
struct VondstenBewaar: Sendable {
  let bestand: URL?
  init(bestand: URL?) { self.bestand = bestand }

  func lees() -> [MailVondst] { leesOfSlot() ?? [] }

  /// Nil als het bestand er is maar nu niet te lezen (audit 18 nov): de iPhone staat op slot en het bestand is versleuteld.
  /// Dan mag er niets geschreven worden, anders zou een leeg ingelezen lijst alle openstaande vondsten overschrijven.
  func leesOfSlot() -> [MailVondst]? {
    guard let bestand, FileManager.default.fileExists(atPath: bestand.path) else { return [] }
    guard let d = try? Data(contentsOf: bestand) else { return nil }
    return (try? JSONDecoder().decode([MailVondst].self, from: d)) ?? []
  }
  private func schrijf(_ l: [MailVondst]) {
    guard let bestand, !Droog.aan, let d = try? JSONEncoder().encode(l) else { return }
    try? d.write(to: bestand, options: [.atomic, .completeFileProtection])
  }

  /// Nieuwe vondsten erbij (geen dubbele op mail en soort), voorbije weg. Geeft alles wat nog openstaat, nieuwste eerst.
  @discardableResult
  func voegToe(_ nieuw: [MailVondst], nu: Date = Date()) -> [MailVondst] {
    var lijst: [MailVondst] = []
    var gezien = Set<String>()
    let oud = leesOfSlot()
    for v in nieuw + (oud ?? []) where v.openstaand(nu: nu) && gezien.insert(v.sleutel).inserted { lijst.append(v) }
    if oud != nil { schrijf(lijst) }   // op slot: tonen wel, schrijven niet
    return lijst
  }

  /// Gegevens wissen (audit 18 nov): alles weg.
  func wisAlles() { if let bestand, !Droog.aan { try? FileManager.default.removeItem(at: bestand) } }

  /// Afgehandeld (Zet erin of Niet nu): weg uit de lijst. Geeft wat overblijft.
  @discardableResult
  func haalWeg(_ weg: [MailVondst]) -> [MailVondst] {
    let sleutels = Set(weg.map(\.sleutel))
    guard let oud = leesOfSlot() else { return [] }   // op slot: niets overschrijven
    let lijst = oud.filter { !sleutels.contains($0.sleutel) }
    schrijf(lijst)
    return lijst
  }
}

