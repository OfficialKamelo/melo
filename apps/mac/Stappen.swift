// Stappen onder een antwoord (12 nov 2026, goedgekeurd door de maker): een ingeklapt chipje "Bezig geweest 2m · 7 stappen" dat
// openklapt en laat zien wat Melo voor dit antwoord deed (tools, zoeken, agenda lezen, mappen doorzoeken). Alleen bij minstens
// één stap. De tijd is de hele duur van de vraag tot het antwoord af is.
// Hoe het geteld wordt: Chat.send maakt per vraag een StappenBoek en zet het als TaskLocal (StappenBoek.huidig). Sessie.swift
// schrijft er de tool-aanroepen in: bij de AI van Apple uit het transcript van de sessie, bij Gemma in de toolDispatch
// (Gemma.swift). Wat de app zelf ophaalt voordat het model begint (agenda en contacten, mail, Mijn mappen, het web, Wiskunde)
// noteert Chat.send zelf. Zelfde regels als Gedeeld/Stappen.swift in melo-ios; getoetst in toets-stappen.sh.
import Foundation
import SwiftUI
import os

/// Eén stap: welke tool (of wat de app zelf deed) en eventueel een kort detail (de zoekterm, de dienst).
struct Stap: Codable, Equatable, Hashable, Sendable {
  var tool: String
  var detail: String? = nil
}

/// Wat Melo voor één antwoord deed. Blijft bewaard met het gesprek (Gesprekken.swift).
struct StappenVerslag: Codable, Equatable, Sendable {
  var stappen: [Stap]
  /// Seconden, van je vraag tot het antwoord af was.
  var duur: TimeInterval
  /// Het redeneerveld van het model, als het er een gaf (2 dec, Wat Melo doet: MeloStappen.swift). Oude gesprekken: nil.
  var nagedacht: String? = nil
}

/// Het boek van één vraag. Thread-safe: tools lopen niet op de main actor.
final class StappenBoek: @unchecked Sendable {
  @TaskLocal static var huidig: StappenBoek?
  /// Hooguit zoveel stappen (een lus mag de lijst niet eindeloos maken).
  static let maximum = 40
  let start: Date
  /// De app laat een stap meteen zien (Bezig.swift, gezet in MailOrdenenMac.haakIn); in een toets niet.
  nonisolated(unsafe) static var live: (@Sendable (Stap, UUID) -> Void)?
  private let lijst = OSAllocatedUnfairLock<[Stap]>(initialState: [])
  /// Bij welk antwoord dit boek hoort (Msg.id), voor de stappen in beeld.
  let bij: UUID?
  init(start: Date = Date(), bij: UUID? = nil) { self.start = start; self.bij = bij }

  func noteer(_ tool: String, detail: String? = nil) {
    let d = detail.map { StappenRegels.kort($0) }.flatMap { $0.isEmpty ? nil : $0 }
    lijst.withLock { if $0.count < StappenBoek.maximum { $0.append(Stap(tool: tool, detail: d)) } }
    if let bij { Self.live?(Stap(tool: tool, detail: d), bij) }
  }
  /// Een tool-aanroep met de argumenten als JSON (Apple: GeneratedContent.jsonString; Gemma: de ToolCall).
  func noteer(_ tool: String, json: String) { noteer(tool, detail: StappenRegels.detail(tool, json: json)) }

  var stappen: [Stap] { lijst.withLock { $0 } }
  /// Wat de kluis-route deed (MeloStappen, 2 dec): de stappen erbij, zonder ze nog eens live te tonen, en het redeneerveld.
  private let gedacht = OSAllocatedUnfairLock<String?>(initialState: nil)
  func voegToe(_ s: [Stap], nagedacht: String?) {
    lijst.withLock { $0 = Array(($0 + s).prefix(StappenBoek.maximum)) }
    if let nagedacht { gedacht.withLock { $0 = nagedacht } }
  }
  /// Nil zonder stappen: dan geen chipje.
  func verslag(tot eind: Date = Date()) -> StappenVerslag? {
    let s = stappen, n = gedacht.withLock { $0 }
    return s.isEmpty && n == nil ? nil : StappenVerslag(stappen: s, duur: max(0, eind.timeIntervalSince(start)), nagedacht: n)
  }
}

/// De regels zonder scherm (getoetst in toets-stappen.swift): tijd opmaken, stappen tellen, omschrijving per tool.
enum StappenRegels {
  /// "12s", "1m 20s", "2m", "1u 5m" (en: h). Onder de 10 minuten met seconden, daarna alleen minuten.
  static func duur(_ t: TimeInterval) -> String {
    let s = max(0, Int(t.rounded()))
    let uur = L("u", "h", "h")
    if s < 60 { return "\(max(1, s))s" }
    if s < 600 { let m = s / 60, r = s % 60; return r == 0 ? "\(m)m" : "\(m)m \(r)s" }
    if s < 3600 { return "\(s / 60)m" }
    let m = (s % 3600) / 60
    return m == 0 ? "\(s / 3600)\(uur)" : "\(s / 3600)\(uur) \(m)m"
  }

  static func aantal(_ n: Int) -> String {
    n == 1 ? L("1 stap", "1 step", "1 Schritt") : L("\(n) stappen", "\(n) steps", "\(n) Schritte")
  }

  /// "Bezig geweest 2m · 7 stappen".
  static func samenvatting(_ v: StappenVerslag) -> String {
    L("Bezig geweest", "Worked for", "Gearbeitet") + " " + duur(v.duur) + " · " + aantal(v.stappen.count)
  }

  /// De regel boven het antwoord (23 nov, bord "Antwoord met bron"): "Gekeken in je agenda", of met meer: "Gekeken in je agenda +2".
  static func kop(_ v: StappenVerslag) -> String {
    var gezien = Set<String>()
    let soorten = v.stappen.filter { gezien.insert($0.tool).inserted }
    guard let eerste = soorten.first else { return "" }
    let basis = omschrijving(Stap(tool: eerste.tool))
    let rest = soorten.count - 1
    return rest == 0 ? basis : "\(basis) +\(rest)"
  }

  /// Een chipje alleen bij minstens één stap.
  static func toon(_ v: StappenVerslag?) -> Bool { !(v?.stappen.isEmpty ?? true) || v?.nagedacht != nil }

  /// Wat er bij een stap staat, in de taal van Melo. Een onbekende tool: "Hulpmiddel gebruikt".
  static func omschrijving(_ s: Stap) -> String {
    // Een stap van MeloStappen (2 dec): de tekst staat er al in, in de taal van toen.
    if s.tool.hasPrefix("melo:") { return s.detail ?? "" }
    let basis: String
    switch s.tool {
    case "plan": basis = L("Iets klaargezet voor je agenda", "Prepared something for your calendar", "Etwas für deinen Kalender vorbereitet")
    case "agenda": basis = L("Gekeken in je agenda", "Checked your calendar", "In deinen Kalender geschaut")
    case "zoek": basis = L("Gezocht op internet", "Searched the web", "Im Internet gesucht")
    case "reken": basis = L("Uitgerekend", "Did the math", "Ausgerechnet")
    case "maakPlaatje": basis = L("Plaatje gemaakt", "Made a picture", "Bild erstellt")
    case "zoek_in_mijn_bestanden", "mijn_mappen": basis = L("Gezocht in je mappen", "Searched your folders", "In deinen Ordnern gesucht")
    case "lees_bestand": basis = L("Bestand gelezen", "Read a file", "Datei gelesen")
    case "vind_bestand": basis = L("Bestand gezocht", "Looked for a file", "Datei gesucht")
    case "toon_map": basis = L("Map bekeken", "Looked at a folder", "Ordner angesehen")
    case "maak_bestand": basis = L("Bestand gemaakt in je Melo-map", "Made a file in your Melo folder", "Datei in deinem Melo-Ordner erstellt")
    case "maak_map": basis = L("Map gemaakt in je Melo-map", "Made a folder in your Melo folder", "Ordner in deinem Melo-Ordner erstellt")
    case "wijzig_in_melo_map": basis = L("Iets gewijzigd in je Melo-map", "Changed something in your Melo folder", "Etwas in deinem Melo-Ordner geändert")
    case "koppelingen": basis = L("Gekeken in je agenda en contacten", "Checked your calendar and contacts", "In deinen Kalender und deine Kontakte geschaut")
    case "herinneringen": basis = L("Gekeken in je herinneringen", "Checked your reminders", "In deine Erinnerungen geschaut")
    case "connectors": basis = L("Gekeken bij je koppelingen", "Fetched data from your connections", "In deinen Verbindungen geschaut")
    case "wiskunde": basis = L("Nagerekend met het wiskundemodel", "Checked the math with the math model", "Rechnung mit dem Mathemodell geprüft")
    case "bericht": basis = L("Afspraak en nummer opgezocht", "Looked up the appointment and the number", "Termin und Nummer herausgesucht")
    case "mail": basis = L("Mail klaargezet", "Prepared an email", "E-Mail vorbereitet")
    case "mail_lezen": basis = L("Gekeken in je mail", "Checked your mail", "In deine Mail geschaut")
    case "papieren": basis = L("Gekeken in je papieren", "Checked your papers", "In deine Unterlagen geschaut")
    case "gezondheid": basis = L("Gekeken in Gezondheid", "Checked Health", "In Health geschaut")
    case "bronnen": basis = L("Betrouwbare bron gelezen", "Read a trusted source", "Verlässliche Quelle gelesen")
    default:
      basis = s.tool.hasPrefix("mcp_")
        ? L("Koppeling gebruikt", "Used a connection", "Verbindung genutzt")
        : L("Hulpmiddel gebruikt", "Used a tool", "Werkzeug genutzt")
    }
    guard let d = s.detail, !d.isEmpty else { return basis }
    return basis + ": " + d
  }

  static func icoon(_ s: Stap) -> String {
    if s.tool.hasPrefix("melo:") { return String(s.tool.dropFirst(5)) }
    return switch s.tool {
    case "plan", "agenda", "koppelingen": "calendar"
    case "herinneringen": "checklist"
    case "zoek": "globe"
    case "reken", "wiskunde": "function"
    case "maakPlaatje": "photo"
    case "zoek_in_mijn_bestanden", "mijn_mappen", "vind_bestand", "toon_map": "folder"
    case "lees_bestand": "doc.text"
    case "maak_bestand", "maak_map", "wijzig_in_melo_map": "square.and.pencil"
    case "bericht": "person.crop.circle"
    case "mail", "mail_lezen": "envelope"
    case "papieren": "doc.on.doc"
    case "gezondheid": "heart"
    case "bronnen": "book"
    default: s.tool.hasPrefix("mcp_") || s.tool == "connectors" ? "link" : "wrench.and.screwdriver"
    }
  }

  /// Een kort detail uit de argumenten: de zoekterm, de bestandsnaam, de map. Nooit de hele inhoud (een brief of een som).
  static let detailSleutels = ["term", "naam", "bestand", "map", "vak", "titel"]
  static func detail(_ tool: String, json: String) -> String? {
    if tool.hasPrefix("mcp_") { return nil }   // de dienst komt uit MCP.swift (Sessie geeft hem mee), niet uit de argumenten
    guard tool != "reken", tool != "maak_bestand",   // een som of een hele brief hoort niet in het lijstje
          let d = json.data(using: .utf8), let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] else { return nil }
    for k in detailSleutels { if let v = o[k] as? String, !v.trimmingCharacters(in: .whitespaces).isEmpty { return v } }
    return nil
  }

  /// Eén regel, hooguit 60 tekens.
  static func kort(_ t: String) -> String {
    let een = t.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    return een.count > 60 ? String(een.prefix(59)).trimmingCharacters(in: .whitespaces) + "…" : een
  }
}

/// De regel boven een antwoord: een groen vinkje, waar Melo keek en een pijltje. Open: wat Melo bekeek, en hoe lang het duurde.
struct StappenChip: View {
  let verslag: StappenVerslag
  @State private var open = false
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Button { withAnimation(Beweging.groei) { open.toggle() } } label: {
        HStack(spacing: 4) {
          Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Color(red: 0.102, green: 0.498, blue: 0.235))
          Text(StappenRegels.kop(verslag)).font(.system(size: 12.5)).foregroundStyle(.secondary).multilineTextAlignment(.leading)
          Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary).rotationEffect(.degrees(open ? 90 : 0))
        }
        .frame(minHeight: 32, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .padding(.vertical, -4)
      .accessibilityLabel(StappenRegels.kop(verslag))
      .accessibilityHint(open ? L("Klapt de stappen in", "Collapses the steps", "Klappt die Schritte ein") : L("Toont de stappen", "Shows the steps", "Zeigt die Schritte"))
      .accessibilityIdentifier("stappen")
      if open {
        VStack(alignment: .leading, spacing: 8) {
          ForEach(Array(verslag.stappen.enumerated()), id: \.offset) { _, s in
            // Agenda: een klein kalendertje met de datum van vandaag, zoals in de mockup van 12 nov (werkmappen/melo-mockup).
            if StappenRegels.icoon(s) == "calendar" {
              Label { Text(StappenRegels.omschrijving(s)) } icon: { MiniKalender(datum: Date()) }.lineLimit(2)
            } else {
              Label(StappenRegels.omschrijving(s), systemImage: StappenRegels.icoon(s)).lineLimit(2)
            }
          }
          if verslag.duur >= 1 { Text(StappenRegels.samenvatting(verslag)) }
        }
        .font(.system(size: 12.5)).foregroundStyle(.secondary)
        .padding(.leading, 16)
        .transition(Beweging.komt(.opacity.combined(with: .move(edge: .top))))
      }
    }
  }
}

/// Een klein kalendertje (zoals het icoon van Agenda): de dag in rood, het nummer eronder. Voor de stap "Gekeken in je agenda".
struct MiniKalender: View {
  let datum: Date
  var grootte: CGFloat = 16
  var body: some View {
    let f = DateFormatter()
    let _ = { f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEE") }()
    VStack(spacing: -1) {
      Text(String(f.string(from: datum).uppercased().replacingOccurrences(of: ".", with: "").prefix(2)))
        .font(.system(size: grootte * 0.26, weight: .bold)).foregroundStyle(Color(red: 1, green: 0.23, blue: 0.19))
      Text("\(Calendar.current.component(.day, from: datum))").font(.system(size: grootte * 0.55)).foregroundStyle(Color(white: 0.07))
    }
    .frame(width: grootte, height: grootte)
    .background(Color.white, in: RoundedRectangle(cornerRadius: grootte * 0.27, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: grootte * 0.27, style: .continuous).strokeBorder(Color.black.opacity(0.15), lineWidth: 0.5))
    .accessibilityHidden(true)
  }
}
