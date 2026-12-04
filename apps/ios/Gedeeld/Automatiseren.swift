// Automatiseren (29 nov 2026: "als je steeds hetzelfde vraagt, zoals ruim mijn mail op, stelt Melo voor om er een
// automatisering van te maken"; "gwn de features"). Ontwerp: canvas Melo strakker v109, bord 13. Plan:
// docs/melo-ios/AUTOMATISEREN-EN-NIEUWS.md.
// - Melo herkent een vaste klus aan vaste woorden (geen model): je mail opruimen, je dag, je nieuws. Melo bewaart alleen welke
//   klus en wanneer. Nooit je tekst. Alleen je eigen woorden tellen (getypt of gezegd), geen geplakte tekst.
// - Voorstel als je dezelfde klus op 3 verschillende dagen in de laatste 7 dagen vroeg. Eén kaart, onder het antwoord, geen
//   melding. De tijd is het gemiddelde van je eigen vragen (op het kwartier), zodat Melo het doet als jij het anders vroeg.
// - Ja: Melo zet een bestaande, al gekeurde automatisering aan (Netjes houden, Je dag, Je nieuws). Zet terug zet alles terug
//   zoals het was. Nee: 30 dagen geen voorstel voor die klus. Teruggezet: ook 30 dagen stil.
// - Wat Melo vanzelf mag, verandert hier niet: Netjes houden zet alleen mail in Archief (Poort.netjesHouden), met Zet terug.
//   Versturen, wissen, betalen en opzeggen doet een automatisering nooit.
// - Uit met Instellingen › Privacy › Melo leert je ritme (Patronen.aan); Wis wat Melo leerde haalt ook dit weg.
// Alleen Foundation: de toets draait zonder toestel (sh toets-automatiseren.sh).
import Foundation

enum Klus: String, Codable, CaseIterable, Sendable {
  case mailOpruimen, jeDag, nieuws

  /// Zinnen die de klus herkennen (nl, en, de), als woordgroep in je vraag. Kort: een lange vraag is een andere klus.
  var zinnen: [String] {
    switch self {
    case .mailOpruimen: ["ruim mijn mail op", "ruim mijn inbox op", "ruim mijn e-mail op", "ruim de mail op", "mail opruimen", "inbox opruimen",
                         "ruim mijn mailbox op", "maak mijn inbox leeg", "opruimen in mijn mail", "clean up my inbox", "clean up my email",
                         "clean up my mail", "tidy my inbox", "tidy up my inbox", "declutter my inbox", "räum meine mails auf",
                         "räum mein postfach auf", "posteingang aufräumen", "räum meinen posteingang auf"]
    case .jeDag: ["wat staat er vandaag in mijn agenda", "wat heb ik vandaag", "wat staat er vandaag", "mijn dag vandaag", "hoe ziet mijn dag eruit",
                  "what's on my calendar today", "whats on my calendar today", "what do i have today", "how does my day look",
                  "was steht heute in meinem kalender", "was habe ich heute", "wie sieht mein tag aus"]
    case .nieuws: ["wat is het nieuws", "het nieuws van vandaag", "laatste nieuws", "nieuws van vandaag", "wat is er gebeurd vandaag",
                   "what's the news", "whats the news", "today's news", "todays news", "latest news", "was gibt es neues",
                   "die nachrichten von heute", "neueste nachrichten"]
    }
  }

  /// De klus van een vraag, of nil. Hooguit 80 tekens: een lange vraag of een geplakt stuk is iets anders.
  static func van(_ tekst: String) -> Klus? {
    guard tekst.count <= 80 else { return nil }
    let t = " " + tekst.lowercased().replacingOccurrences(of: "’", with: "'")
      .replacingOccurrences(of: #"[^\p{L}\p{N}'\- ]"#, with: " ", options: .regularExpression)
      .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression) + " "
    return allCases.first { k in k.zinnen.contains { t.contains(" " + $0 + " ") } }
  }

  /// "je mail opruimen", voor in de uitleg.
  var watIkDoe: String {
    switch self {
    case .mailOpruimen: L("ruim ik je mail op. Wat ik weghaal, kun je terugzetten.", "I tidy your mail. You can move back what I put away.", "räume ich deine Mails auf. Was ich weglege, kannst du zurücklegen.")
    case .jeDag: L("zet ik je dag klaar: je afspraken en het weer.", "I get your day ready: your events and the weather.", "bereite ich deinen Tag vor: deine Termine und das Wetter.")
    case .nieuws: L("maak ik je nieuwspagina, met wat bij jou past.", "I make your news page, with what suits you.", "mache ich deine Nachrichtenseite, mit dem, was zu dir passt.")
    }
  }

  /// Waar je hem weer uitzet (de regel na Ja).
  var uitzetten: String {
    switch self {
    case .mailOpruimen: L("Uitzetten kan altijd: Instellingen › Netjes houden.", "Turn it off any time: Settings › Keep it tidy.", "Ausschalten geht immer: Einstellungen › Ordnung halten.")
    case .jeDag: L("Uitzetten kan altijd: Instellingen › Je ochtend.", "Turn it off any time: Settings › Your morning.", "Ausschalten geht immer: Einstellungen › Dein Morgen.")
    case .nieuws: L("Uitzetten kan altijd: Je nieuws › Aanpassen.", "Turn it off any time: Your news › Adjust.", "Ausschalten geht immer: Deine Nachrichten › Anpassen.")
    }
  }

  /// De naam op de regel na Ja en in Taken.
  var naam: String {
    switch self {
    case .mailOpruimen: L("Mail opruimen", "Tidy mail", "Mails aufräumen")
    case .jeDag: L("Je dag", "Your day", "Dein Tag")
    case .nieuws: L("Je nieuws", "Your news", "Deine Nachrichten")
    }
  }
}

struct KlusGebeurtenis: Codable, Equatable, Sendable {
  enum Bron: String, Codable, Sendable { case vraag, ja, nee, teruggezet }
  let klus: Klus
  let wanneer: Date
  let bron: Bron
}

struct KlusVoorstel: Equatable, Sendable {
  let klus: Klus
  /// Minuten na middernacht, op het kwartier.
  let minuut: Int
  /// Op hoeveel dagen je het de laatste 7 dagen vroeg.
  let keer: Int

  var tijd: String { String(format: "%d:%02d", minuut / 60, minuut % 60) }
  /// "ochtend", "middag", "avond".
  var dagdeel: String {
    minuut < 12 * 60 ? L("ochtend", "morning", "Morgen") : minuut < 18 * 60 ? L("middag", "afternoon", "Nachmittag") : L("avond", "evening", "Abend")
  }
  var vraag: String {
    minuut < 12 * 60 ? L("Zal ik dit elke ochtend doen?", "Shall I do this every morning?", "Soll ich das jeden Morgen machen?")
      : minuut < 18 * 60 ? L("Zal ik dit elke middag doen?", "Shall I do this every afternoon?", "Soll ich das jeden Nachmittag machen?")
      : L("Zal ik dit elke avond doen?", "Shall I do this every evening?", "Soll ich das jeden Abend machen?")
  }
  /// "Je vroeg dit deze week al 4 keer. Ik ruim dan om 8:00 je mail op. Wat ik weghaal, kun je terugzetten."
  var uitleg: String {
    L("Je vroeg dit deze week al \(keer) keer. Om \(tijd) ", "You asked this \(keer) times this week. At \(tijd) ", "Du hast das diese Woche schon \(keer)-mal gefragt. Um \(tijd) ")
      + klus.watIkDoe
  }
  var jaKnop: String {
    minuut < 12 * 60 ? L("Ja, elke ochtend", "Yes, every morning", "Ja, jeden Morgen")
      : minuut < 18 * 60 ? L("Ja, elke middag", "Yes, every afternoon", "Ja, jeden Nachmittag") : L("Ja, elke avond", "Yes, every evening", "Ja, jeden Abend")
  }
  /// De regel na Ja: "Elke ochtend om 8:00".
  var gepland: String {
    minuut < 12 * 60 ? L("Elke ochtend om \(tijd)", "Every morning at \(tijd)", "Jeden Morgen um \(tijd)")
      : minuut < 18 * 60 ? L("Elke middag om \(tijd)", "Every afternoon at \(tijd)", "Jeden Nachmittag um \(tijd)")
      : L("Elke avond om \(tijd)", "Every evening at \(tijd)", "Jeden Abend um \(tijd)")
  }
}

/// Het rekenwerk, zonder opslag: makkelijk te toetsen.
enum KlusRegels {
  static let minDagen = 3, venster = 7.0, stilDagen = 30.0, maxDagen = 90.0, maxGebeurtenissen = 1_000

  /// Het voorstel na deze vraag, of nil. `kan`: kan Melo deze klus nu vanzelf doen (Outlook met schrijfrechten voor de mail),
  /// `staatAan`: draait hij al vanzelf (dan geen voorstel).
  static func voorstel(_ g: [KlusGebeurtenis], klus: Klus, nu: Date, kan: Bool, staatAan: Bool, kalender k: Calendar = .current) -> KlusVoorstel? {
    guard kan, !staatAan else { return nil }
    let deze = g.filter { $0.klus == klus && $0.wanneer <= nu }
    // Nee of Zet terug in de laatste 30 dagen: stil.
    if deze.contains(where: { ($0.bron == .nee || $0.bron == .teruggezet) && nu.timeIntervalSince($0.wanneer) < stilDagen * 86_400 }) { return nil }
    // Vandaag al een voorstel aangenomen: niet nog een.
    if deze.contains(where: { $0.bron == .ja && k.isDate($0.wanneer, inSameDayAs: nu) }) { return nil }
    let vragen = deze.filter { $0.bron == .vraag && nu.timeIntervalSince($0.wanneer) < venster * 86_400 }
    // Eén keer per dag telt (de eerste keer die dag).
    var perDag: [DateComponents: Date] = [:]
    for e in vragen { let d = k.dateComponents([.year, .month, .day], from: e.wanneer); if perDag[d] == nil || e.wanneer < perDag[d]! { perDag[d] = e.wanneer } }
    guard perDag.count >= minDagen else { return nil }
    let (m, _) = PatroonRegels.klok(perDag.values.map { PatroonRegels.minuut($0, k) })
    let kwartier = (Int((Double(m) / 15).rounded()) * 15) % 1_440
    return KlusVoorstel(klus: klus, minuut: kwartier, keer: perDag.count)
  }

  static func bijgewerkt(_ g: [KlusGebeurtenis], nu: Date) -> [KlusGebeurtenis] {
    Array(g.filter { nu.timeIntervalSince($0.wanneer) <= maxDagen * 86_400 }.suffix(maxGebeurtenissen))
  }
}

/// Wat er stond vóór Ja, zodat Zet terug het precies zo terugzet (UserDefaults-sleutels en hun oude waarde; nil = er stond niets).
struct KlusVoorheen: Codable, Equatable, Sendable {
  var klus: Klus
  var waarden: [String: Int?]
}

/// Wie de klus aanzet en terugzet. De app (App/Automatiseren.swift) vult dit in; de toets gebruikt een nep.
@MainActor protocol KlusUitvoerder {
  /// Kan Melo deze klus vanzelf doen (bijvoorbeeld: Outlook gekoppeld met schrijfrechten)?
  func kan(_ k: Klus) -> Bool
  /// Draait hij al vanzelf?
  func staatAan(_ k: Klus) -> Bool
  /// Zet aan op deze tijd. Geeft terug wat er stond.
  func zetAan(_ k: Klus, minuut: Int) async -> KlusVoorheen
  /// Zet terug zoals het was.
  func zetTerug(_ v: KlusVoorheen) async
}

/// De opslag op het toestel: Application Support/Melo/klussen.json. Eén voorstel tegelijk.
@MainActor final class Automatiseren: ObservableObject {
  static let gedeeld = Automatiseren()

  enum Stand: Equatable { case voorstel(KlusVoorstel), gepland(KlusVoorstel), nee }
  /// Wat de kaart onder het laatste antwoord toont, of nil.
  @Published private(set) var stand: Stand?
  private var lijst: [KlusGebeurtenis]
  private var voorheen: KlusVoorheen?
  var uitvoerder: KlusUitvoerder?
  /// Voor de toets: een eigen bestand.
  let bestand: URL

  nonisolated static var standaardBestand: URL { URL.applicationSupportDirectory.appending(path: "Melo/klussen.json") }

  init(bestand: URL = Automatiseren.standaardBestand) {
    self.bestand = bestand
    lijst = (try? Data(contentsOf: bestand)).flatMap { try? JSONDecoder().decode([KlusGebeurtenis].self, from: $0) } ?? []
  }

  /// Je stelde een vraag (je eigen woorden). Is het een vaste klus, dan telt Melo hem en kijkt of er een voorstel is.
  /// Een nieuwe vraag haalt een oude kaart weg.
  func zag(_ tekst: String, nu: Date = Date()) {
    guard Patronen.aan else { stand = nil; return }
    if case .voorstel = stand { stand = nil }
    guard let k = Klus.van(tekst) else { if stand == .nee { stand = nil }; return }
    voegToe(KlusGebeurtenis(klus: k, wanneer: nu, bron: .vraag))
    if let u = uitvoerder, let v = KlusRegels.voorstel(lijst, klus: k, nu: nu, kan: u.kan(k), staatAan: u.staatAan(k)) { stand = .voorstel(v) }
  }

  /// "Ja, elke ochtend": de automatisering aan. Daarna de regel met Zet terug.
  func ja(nu: Date = Date()) async {
    guard case .voorstel(let v) = stand, let u = uitvoerder else { return }
    voorheen = await u.zetAan(v.klus, minuut: v.minuut)
    voegToe(KlusGebeurtenis(klus: v.klus, wanneer: nu, bron: .ja))
    stand = .gepland(v)
  }

  /// "Nee": 30 dagen geen voorstel voor deze klus.
  func nee(nu: Date = Date()) {
    guard case .voorstel(let v) = stand else { return }
    voegToe(KlusGebeurtenis(klus: v.klus, wanneer: nu, bron: .nee))
    stand = .nee
  }

  /// "Zet terug" op de regel na Ja: alles zoals het was, en 30 dagen stil.
  func zetTerug(nu: Date = Date()) async {
    guard case .gepland(let v) = stand else { return }
    if let w = voorheen, let u = uitvoerder { await u.zetTerug(w) }
    voorheen = nil
    voegToe(KlusGebeurtenis(klus: v.klus, wanneer: nu, bron: .teruggezet))
    stand = nil
  }

  /// Een nieuw gesprek: de kaart weg.
  func vergeetKaart() { stand = nil; voorheen = nil }

  /// Alles weg (Wis wat Melo leerde, Gegevens wissen).
  func wis() {
    lijst = []; stand = nil; voorheen = nil
    if Droog.aan { return }   // proef: alleen in het geheugen
    let b = bestand
    Self.schrijfRij.async { try? FileManager.default.removeItem(at: b) }
  }

  var gebeurtenissen: [KlusGebeurtenis] { lijst }

  private func voegToe(_ e: KlusGebeurtenis) {
    lijst = KlusRegels.bijgewerkt(lijst + [e], nu: e.wanneer)
    if Droog.aan { return }   // proef: alleen in het geheugen, je klussen op schijf blijven
    let l = lijst, b = bestand
    // Op één rij, in volgorde: twee losse taken konden elkaar inhalen, en dan won de oudere lijst.
    Self.schrijfRij.async {
      try? FileManager.default.createDirectory(at: b.deletingLastPathComponent(), withIntermediateDirectories: true)
      try? JSONEncoder().encode(l).write(to: b, options: [.atomic, .completeFileProtection])
    }
  }
  nonisolated private static let schrijfRij = DispatchQueue(label: "eu.kamelo.melo.klussen", qos: .utility)
  /// Voor de toets: wachten tot alles geschreven is.
  nonisolated static func wachtOpSchrijven() { schrijfRij.sync {} }
}
