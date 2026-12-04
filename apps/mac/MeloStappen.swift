// Wat Melo doet (2 dec 2026: "als Melo iets doet, moet het net als bij Claude als die nadenkt laten zien wat hij doet").
// Eén kleine bron voor de stappen van één vraag: de plekken die echt iets doen melden hier (zoeken, je agenda of mail lezen,
// Mijn mappen, de kluis controleren, het model vragen, een stille herkansing, een afspraak klaarzetten, een taak). Het scherm
// toont tijdens het werk de laatste stap als één regel (MeloStappenVlak.swift) en na het antwoord één dunne regel
// "4 stappen · 6 s" die openklapt. Gaf het model een redeneerveld terug, dan staat dat ingeklapt onder Nagedacht.
// Geen nepstappen: alleen wat gebeurt. Privacy: nooit inhoud van mail of agenda, alleen de soort en een aantal, en de zoekterm
// die je zelf al zag. Nooit een modelnaam ("Denkt na", niet het model). Zelfde bestand op de iPhone (App/) en de Mac.
// Toets: sh toets-melostappen.sh.
import Foundation
import os

struct MeloStap: Codable, Equatable, Hashable, Sendable {
  enum Soort: String, Codable, Sendable, CaseIterable { case zoekt, agenda, mail, mappen, kluis, denkt, afspraak, herinnering, opnieuw, taak }
  var soort: Soort
  var aantal: Int? = nil
  var term: String? = nil
  var dag: String? = nil

  static let maxTerm = 60

  init(_ soort: Soort, aantal: Int? = nil, term: String? = nil, dag: String? = nil) {
    self.soort = soort
    self.aantal = soort == .mail ? aantal.map { max(0, $0) } : nil
    self.term = soort == .zoekt ? term.map(Self.kort).flatMap { $0.isEmpty ? nil : $0 } : nil
    self.dag = soort == .agenda ? dag.map(Self.kort).flatMap { $0.isEmpty ? nil : $0 } : nil
  }

  /// Eén regel, hooguit 60 tekens.
  static func kort(_ t: String) -> String {
    let een = t.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    return een.count > maxTerm ? String(een.prefix(maxTerm - 1)).trimmingCharacters(in: .whitespaces) + "…" : een
  }

  /// De regel tijdens het werk.
  var tekst: String {
    switch soort {
    case .zoekt: term.map { L("Zoekt op het web: \($0)", "Searching the web: \($0)") } ?? L("Zoekt op het web", "Searching the web")
    case .agenda: dag.map { L("Leest je agenda van \($0)", "Reading your calendar for \($0)") } ?? L("Leest je agenda", "Reading your calendar")
    case .mail:
      switch aantal {
      case nil: L("Leest je mail", "Reading your mail")
      case 1?: L("Leest 1 mail", "Reading 1 email")
      case let n?: L("Leest \(n) mails", "Reading \(n) emails")
      }
    case .mappen: L("Kijkt in Mijn mappen", "Looking in My folders")
    case .kluis: L("Controleert de kluis", "Checking the vault")
    case .denkt: L("Denkt na", "Thinking")
    case .afspraak: L("Zet een afspraak klaar", "Preparing an event")
    case .herinnering: L("Zet een herinnering klaar", "Preparing a reminder")
    case .opnieuw: L("Probeert het opnieuw", "Trying again")
    case .taak: L("Werkt aan je taak", "Working on your task")
    }
  }

  /// Dezelfde stap achteraf, in de opengeklapte lijst.
  var gedaan: String {
    switch soort {
    case .zoekt: term.map { L("Op het web gezocht: \($0)", "Searched the web: \($0)") } ?? L("Op het web gezocht", "Searched the web")
    case .agenda: dag.map { L("Je agenda van \($0) gelezen", "Read your calendar for \($0)") } ?? L("Je agenda gelezen", "Read your calendar")
    case .mail:
      switch aantal {
      case nil: L("Je mail gelezen", "Read your mail")
      case 1?: L("1 mail gelezen", "Read 1 email")
      case let n?: L("\(n) mails gelezen", "Read \(n) emails")
      }
    case .mappen: L("In Mijn mappen gekeken", "Looked in My folders")
    case .kluis: L("De kluis gecontroleerd", "Checked the vault")
    case .denkt: L("Nagedacht", "Thought it through")
    case .afspraak: L("Een afspraak klaargezet", "Prepared an event")
    case .herinnering: L("Een herinnering klaargezet", "Prepared a reminder")
    case .opnieuw: L("Opnieuw geprobeerd", "Tried again")
    case .taak: L("Aan je taak gewerkt", "Worked on your task")
    }
  }

  var icoon: String {
    switch soort {
    case .zoekt: "globe"
    case .agenda, .afspraak: "calendar"
    case .mail: "envelope"
    case .mappen: "folder"
    case .kluis: "lock"
    case .denkt: "sparkle"
    case .herinnering: "bell"
    case .opnieuw: "arrow.clockwise"
    case .taak: "checklist"
    }
  }
}

struct MeloStappenVerslag: Codable, Equatable, Sendable {
  var stappen: [MeloStap]
  var duur: TimeInterval
  var nagedacht: String? = nil

  /// "4 stappen · 6 s", "1 stap · 1 s", "2 stappen · 1 min 5 s", "2 min".
  var samenvatting: String {
    let n = stappen.count
    let wat = n == 1 ? L("1 stap", "1 step") : L("\(n) stappen", "\(n) steps")
    return wat + " · " + Self.tijd(duur)
  }

  static func tijd(_ t: TimeInterval) -> String {
    let s = max(1, Int(t.rounded()))
    if s < 60 { return "\(s) s" }
    let m = s / 60, r = s % 60
    return r == 0 ? "\(m) min" : "\(m) min \(r) s"
  }
}

/// De stappen van de vraag die nu loopt. Veilig vanaf elke thread: de kluis meldt vanuit zijn eigen actor.
final class MeloStappen: @unchecked Sendable {
  static let gedeeld = MeloStappen()
  static let maximum = 12
  static let maxNagedacht = 600
  /// Het scherm hoort elke nieuwe stap (de app zet dit; een toets meestal niet).
  nonisolated(unsafe) static var live: (@Sendable (MeloStap) -> Void)?

  private struct Stand { var actief = false; var start = Date(); var stappen: [MeloStap] = []; var nagedacht: String? = nil }
  private let slot = OSAllocatedUnfairLock<Stand>(initialState: Stand())

  init() {}

  func begin(nu: Date = Date()) { slot.withLock { $0 = Stand(actief: true, start: nu) } }

  func meld(_ s: MeloStap) {
    let nieuw: Bool = slot.withLock { st in
      guard st.actief, st.stappen.last != s, st.stappen.count < Self.maximum else { return false }
      st.stappen.append(s)
      return true
    }
    if nieuw { Self.live?(s) }
  }

  func nagedacht(_ tekst: String) {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return }
    let kort = t.count > Self.maxNagedacht ? String(t.prefix(Self.maxNagedacht - 1)).trimmingCharacters(in: .whitespacesAndNewlines) + "…" : t
    slot.withLock { if $0.actief { $0.nagedacht = kort } }
  }

  var actief: Bool { slot.withLock { $0.actief } }
  var nu: MeloStap? { slot.withLock { $0.stappen.last } }
  var stappen: [MeloStap] { slot.withLock { $0.stappen } }

  func klaar(nu: Date = Date()) -> MeloStappenVerslag? {
    let st = slot.withLock { s -> Stand in let oud = s; s = Stand(); return oud }
    guard !st.stappen.isEmpty || st.nagedacht != nil else { return nil }
    return MeloStappenVerslag(stappen: st.stappen, duur: max(0, nu.timeIntervalSince(st.start)), nagedacht: st.nagedacht)
  }
}

/// Het redeneerveld uit een chatantwoord in OpenAI-vorm (vLLM bij Tinfoil, Ollama, LM Studio): reasoning_content, anders reasoning.
/// Alleen wat er echt in staat; zonder veld nil.
enum MeloStappenRedenering {
  static func uit(_ data: Data) -> String? {
    guard let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let m = ((j["choices"] as? [[String: Any]])?.first)?["message"] as? [String: Any] else { return nil }
    for k in ["reasoning_content", "reasoning"] {
      if let t = m[k] as? String, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return t }
    }
    return nil
  }
}
