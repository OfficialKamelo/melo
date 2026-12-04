// Je ochtend (18 nov 2026: "Melo zet elke ochtend je dag klaar: afspraken, belangrijke mail, pakketjes en het weer.
// Alles blijft op je telefoon."). De dagstart (Gedeeld/ProactiefRegels.swift) heet nu Je ochtend en krijgt mail en pakketten
// erbij. Hier alleen de regels, zonder mail, agenda of meldingen, zodat toets-ochtend.sh ze op de Mac kan nakijken.
// - Mail: wat op jouw antwoord wacht (MailBron.opvolgen), dezelfde bron en hetzelfde tijdvak als het beginscherm (7 dagen),
//   zodat de melding en het scherm hetzelfde aantal noemen.
// - Pakketten: wat Melo onthoudt (App/Pakketten.swift) en nog niet bezorgd is, met een DHL-status eerst.
// - Wat erin staat kies je in Instellingen › Meldingen › Je ochtend. Standaard alles aan.
import Foundation

enum Ochtend {
  struct Mail: Equatable, Sendable { var van: String; var onderwerp: String; var datum: Date }
  /// `vervoerder`: de naam ("DHL", "PostNL"). `status`: de laatste status van DHL live, of nil.
  struct Pakket: Equatable, Sendable { var vervoerder: String; var titel: String; var status: String?; var sinds: Date }

  enum Deel: String, CaseIterable, Sendable {
    // teDoen en voorAgenda (18 nov, dagfuncties): bovenaan in Je ochtend, elk apart aan of uit.
    case teDoen, voorAgenda, agenda, herinneringen, mail, pakketten, weer, reizen
    var sleutel: String { "ochtend.deel." + rawValue }
    var naam: String {
      switch self {
      case .teDoen: L("Te doen", "To do", "Zu erledigen")
      case .voorAgenda: L("Voor je agenda", "For your calendar", "Für deinen Kalender")
      case .agenda: L("Agenda", "Calendar", "Kalender")
      case .herinneringen: L("Herinneringen", "Reminders", "Erinnerungen")
      case .mail: L("Belangrijke mail", "Important mail", "Wichtige Mails")
      case .pakketten: L("Pakketten", "Parcels", "Pakete")
      case .weer: L("Weer", "Weather", "Wetter")
      case .reizen: L("Trein en vlucht", "Train and flight", "Zug und Flug")
      }
    }
  }
  /// Staat dit deel aan? Nog nooit gekozen: aan.
  static func aan(_ d: Deel, in w: UserDefaults = .standard) -> Bool { w.object(forKey: d.sleutel) as? Bool ?? true }

  /// Mail voor Je ochtend: van de laatste 7 dagen, nieuwste eerst.
  static func kiesMail(_ m: [Mail], nu: Date) -> [Mail] {
    m.filter { nu.timeIntervalSince($0.datum) < 7 * 86400 && $0.datum <= nu.addingTimeInterval(300) }.sorted { $0.datum > $1.datum }
  }

  /// Bezorgd of opgehaald volgens de status: niet meer in Je ochtend. Gelijk aan StartRegels.bezorgd (App/StartWidgets.swift).
  static func bezorgd(_ status: String?) -> Bool {
    guard let s = status?.lowercased() else { return false }
    return s.range(of: #"(bezorgd|afgeleverd|delivered|zugestellt|opgehaald|picked up|abgeholt)"#, options: .regularExpression) != nil
      && s.range(of: #"(wordt|vandaag|morgen|verwacht|expected|will be|wird)"#, options: .regularExpression) == nil
  }

  /// Pakketten van de laatste 7 dagen die nog niet bezorgd zijn: met een status eerst, verder de nieuwste eerst.
  static func kiesPakketten(_ p: [Pakket], nu: Date) -> [Pakket] {
    let open = p.filter { nu.timeIntervalSince($0.sinds) < 7 * 86400 && !bezorgd($0.status) }.sorted { $0.sinds > $1.sinds }
    return open.filter { $0.status != nil } + open.filter { $0.status == nil }
  }

  /// "2 belangrijke mails, Belastingdienst eerst." Leeg: nil.
  static func mailRegel(_ m: [Mail]) -> String? {
    guard let e = m.first else { return nil }
    let van = kort(e.van, 30)
    if m.count == 1 { return L("Belangrijke mail van \(van).", "Important mail from \(van).", "Wichtige Mail von \(van).") }
    return L("\(m.count) belangrijke mails, \(van) eerst.", "\(m.count) important emails, \(van) first.", "\(m.count) wichtige Mails, zuerst \(van).")
  }

  /// "DHL: wordt vandaag bezorgd." of "2 pakketten onderweg, DHL eerst: …". Leeg: nil.
  static func pakketRegel(_ p: [Pakket]) -> String? {
    guard let e = p.first else { return nil }
    let stand = e.status.map { kort($0, 60) } ?? L("onderweg", "on its way", "unterwegs")
    if p.count == 1 { return "\(e.vervoerder): \(stand)." }
    return L("\(p.count) pakketten onderweg. \(e.vervoerder): \(stand).", "\(p.count) parcels on the way. \(e.vervoerder): \(stand).",
             "\(p.count) Pakete unterwegs. \(e.vervoerder): \(stand).")
  }

  /// Eén regel, zonder punt aan het eind en hooguit `n` tekens (een melding blijft kort).
  static func kort(_ s: String, _ n: Int) -> String {
    var t = s.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
    while t.hasSuffix(".") { t.removeLast() }
    return t.count > n ? String(t.prefix(n - 1)).trimmingCharacters(in: .whitespaces) + "…" : t
  }
}
