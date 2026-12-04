// Wekker (31 okt 2026: "dat je eig alles wat melo kan ook in de vraag chat kan. dus bijvoorbeeld een wekker zetten";
// "zet om 10:00 mijn wekker" werd een som). Met AlarmKit van Apple: de wekker gaat af zoals die van Klok, ook in de stille
// modus. Herkennen doen regels, zonder model: een wekkerwoord en een tijd. Zonder tijd of zonder toestemming zegt Melo dat.
// Alleen op het apparaat; niets gaat naar Kamelo. Gebruikt door de chat (Chat.stuur) en Vraag Melo (Intenties.swift).
import AlarmKit
import SwiftUI

struct MeloWekkerData: AlarmMetadata {}

enum Wekker {
  static let woord = Vormen.rx("(?<!\\p{L})(wekkers?|wekken|wek me|maak me wakker|alarms?|wake me|wecker|weck mich|réveils?|reveils?|despertador(?:es)?|sveglia|sveglie)(?!\\p{L})")

  static let avond = Vormen.rx("(?<!\\p{L})(pm|p\\.m\\.|'s avonds|savonds|avond|middag|vanmiddag|vanavond|evening|afternoon|tonight|night|abends|nachmittags|heute abend)(?!\\p{L})")

  /// De tijd van de wekker, of nil (geen wekkervraag). `zonderTijd`: wel een wekker, maar geen tijd.
  enum Herkend: Equatable { case op(Date), zonderTijd }

  static func herken(_ invoer: String, nu: Date = Date()) -> Herkend? {
    let t = Herkenning.naarEngels(invoer.trimmingCharacters(in: .whitespacesAndNewlines))
    guard t.count <= 120, Vormen.treft(woord, t.lowercased()) else { return nil }
    // "hoe zet ik een wekker?" en "wanneer gaat mijn wekker?" zijn vragen, geen opdracht.
    let k = t.lowercased()
    if Vormen.treft(Vormen.vraagWoord, k) && !Vormen.treft(Vormen.beleefd, k) { return nil }
    // "welke wekkers staan er", "zet mijn wekker van 10:00 uit": geen nieuwe wekker (beheer).
    if soortBeheer(k) != nil { return nil }
    let d = Vormen.dagEnTijd(t, nu: nu)
    guard var (u, m) = d.uur else { return .zonderTijd }
    // De agenda leest "6 uur" als 18:00 (een afspraak om 6 uur 's ochtends is zeldzaam); een wekker om 6 uur is 's ochtends,
    // tenzij er 's avonds, pm of abends staat.
    if u >= 13, !k.contains("\(u)"), !Vormen.treft(avond, k) { u -= 12 }
    let kal = Calendar.current
    var dag = d.dag.map { kal.startOfDay(for: $0) } ?? kal.startOfDay(for: nu)
    guard var op = kal.date(bySettingHour: u, minute: m, second: 0, of: dag) else { return .zonderTijd }
    // Zonder dag: de eerstvolgende keer (om 7:00 's avonds gevraagd is morgen).
    if d.dag == nil && op <= nu { dag = kal.date(byAdding: .day, value: 1, to: dag) ?? dag; op = kal.date(bySettingHour: u, minute: m, second: 0, of: dag) ?? op }
    return .op(op)
  }

  enum Fout: Error { case geenToegang, eersteKeer }

  /// Zet de wekker. `vragen`: om toestemming vragen mag (de app is open); op de achtergrond kan dat niet.
  static func zet(_ op: Date, vragen: Bool) async throws {
    if Droog.nep { return }   // proef: in -droog nep; in -opruimen echt, met journaal (14 nov)
    let m = AlarmManager.shared
    switch m.authorizationState {
    case .authorized: break
    case .denied: throw Fout.geenToegang
    case .notDetermined:
      guard vragen else { throw Fout.eersteKeer }
      guard try await m.requestAuthorization() == .authorized else { throw Fout.geenToegang }
    @unknown default: throw Fout.geenToegang
    }
    let stop = AlarmButton(text: LocalizedStringResource(stringLiteral: L("Stop", "Stop", "Stopp")), textColor: .white, systemImageName: "stop.circle")
    let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: L("Wekker", "Alarm", "Wecker")), stopButton: stop)
    let attr = AlarmAttributes<MeloWekkerData>(presentation: AlarmPresentation(alert: alert), tintColor: Color(red: 0.05, green: 0.53, blue: 1))
    let id = UUID()
    _ = try await m.schedule(id: id, configuration: .alarm(schedule: .fixed(op), attributes: attr))
    Droog.noteer(.wekker, id.uuidString)
  }

  /// Gaat de zin over een wekker: zetten, of beheren (welke staan er, een weghalen)? Voor de chat (Chat.stuur).
  static func gaatOver(_ invoer: String) -> Bool {
    herken(invoer) != nil || soortBeheer(Herkenning.naarEngels(invoer).lowercased()) != nil
  }

  /// Herkennen en zetten in één keer: de zin voor de chat of het snelle venster, of nil (geen wekkervraag).
  @MainActor static func doe(_ invoer: String, vragen: Bool, nu: Date = Date()) async -> String? {
    if let b = beheer(invoer, nu: nu) { return b }
    guard let h = herken(invoer, nu: nu) else { return nil }
    guard case .op(let op) = h else {
      return L("Hoe laat moet de wekker gaan? Zeg bijvoorbeeld: zet mijn wekker om 7:00.", "What time should the alarm go off? Say for example: set my alarm for 7:00.",
               "Wann soll der Wecker klingeln? Sag zum Beispiel: Stell meinen Wecker auf 7:00.")
    }
    do {
      try await zet(op, vragen: vragen)
      // Wekkers van een app staan niet in Klok (dat laat Apple niet toe); in Melo wel (31 okt: "ik zie em niet staan in de klok app").
      return L("Je wekker staat op \(zin(op, nu: nu)). Je vindt hem in Melo onder Automatiseringen, niet in Klok.",
               "Your alarm is set for \(zin(op, nu: nu)). You'll find it in Melo under Automations, not in Clock.",
               "Dein Wecker ist auf \(zin(op, nu: nu)) gestellt. Du findest ihn in Melo unter Automationen, nicht in der Uhr.")
    } catch Fout.eersteKeer {
      return L("Open Melo één keer en vraag daar om een wekker. Dan vraagt je iPhone of Melo wekkers mag zetten.",
               "Open Melo once and ask for an alarm there. Your iPhone will then ask whether Melo may set alarms.",
               "Öffne Melo einmal und bitte dort um einen Wecker. Dann fragt dein iPhone, ob Melo Wecker stellen darf.")
    } catch Fout.geenToegang {
      return L("Melo mag geen wekkers zetten. Zet het aan in Instellingen › Apps › Melo › Wekkers.",
               "Melo isn't allowed to set alarms. Turn it on in Settings › Apps › Melo › Alarms.",
               "Melo darf keine Wecker stellen. Schalte es ein unter Einstellungen › Apps › Melo › Wecker.")
    } catch {
      return L("De wekker zetten lukte niet. Probeer het nog eens.", "Setting the alarm didn't work. Try again.", "Den Wecker zu stellen hat nicht geklappt. Versuch es noch einmal.")
    }
  }

  // MARK: beheren (31 okt: wekkers onder Automatiseringen, en vragen in het venster van de actieknop)

  static let lijstWoord = Vormen.rx("(?<!\\p{L})(welke wekkers|mijn wekkers|wekkers staan|staat er een wekker|staan er wekkers|which alarms|my alarms|any alarms|alarms set|welche wecker|meine wecker)(?!\\p{L})")
  static let uitWoord = Vormen.rx("(?<!\\p{L})(uit|uitzetten|weg|verwijder|verwijderen|annuleer|annuleren|wis|cancel|delete|remove|turn off|switch off|aus|ausschalten|lösch|löschen|entfern)(?!\\p{L})")
  static let allesWoord = Vormen.rx("(?<!\\p{L})(alle|all|alles)(?!\\p{L})")
  enum Beheer: Equatable { case lijst, uit(alle: Bool) }
  /// Een opdracht om een wekker te zetten ("zet een wekker om 7", "wake me at 6"); "zet mijn wekker uit" is dat niet.
  static let zetWoord = Vormen.rx("(?<!\\p{L})(zet|stel|set|maak|wek me|wake me|stell|weck mich)(?!\\p{L})")
  static let zetUit = Vormen.rx("(?<!\\p{L})(zet|set|schakel|switch|turn|stell|mach)\\s+(?:\\p{L}+\\s+){0,2}(wekkers?|alarms?|wecker)(?:\\s+(?:van|om|for|at|von|um)\\s+[^,.!?]{1,12})?\\s+(uit|off|aus|af)(?!\\p{L})")
  static func soortBeheer(_ k: String) -> Beheer? {
    guard Vormen.treft(woord, k) else { return nil }
    // "zet een wekker om 7, ik ga uit eten" is een nieuwe wekker, geen wissen (review koppelingen 4 nov: "uit" wiste de enige
    // wekker). Met een zet-opdracht alleen wissen als er echt "zet de wekker … uit" staat.
    if (Vormen.treft(uitWoord, k) && !Vormen.treft(zetWoord, k)) || Vormen.treft(zetUit, k) { return .uit(alle: Vormen.treft(allesWoord, k)) }
    if Vormen.treft(lijstWoord, k) { return .lijst }
    return nil
  }

  /// "welke wekkers staan er?", "zet mijn wekker van 10:00 uit", "haal alle wekkers weg". Nil: geen beheervraag.
  @MainActor static func beheer(_ invoer: String, nu: Date = Date()) -> String? {
    let t = Herkenning.naarEngels(invoer.trimmingCharacters(in: .whitespacesAndNewlines))
    guard let b = soortBeheer(t.lowercased()) else { return nil }
    let w = Wekkers.gedeeld
    w.ververs()
    switch b {
    case .lijst:
      return beschrijf(w.lijst, nu: nu)
    case .uit(let alle):
      guard !w.lijst.isEmpty else { return geen }
      var weg: [WekkerRegel]
      if alle { weg = w.lijst }
      else if let (u, m) = Vormen.dagEnTijd(t, nu: nu).uur {
        // "van 6 uur" is 's ochtends of 's avonds: beide tellen. De agenda leest "6 uur" als 18:00; "22:00" is alleen 22:00.
        let k = t.lowercased(), los = u >= 13 && !k.contains("\(u)")
        weg = w.lijst.filter { r in
          let c = Calendar.current.dateComponents([.hour, .minute], from: r.op)
          return c.minute == m && (c.hour == u || (u < 12 && c.hour == u + 12) || (los && c.hour == u - 12))
        }
        if weg.isEmpty { return L("Ik vond geen wekker van Melo op die tijd. ", "I didn't find a Melo alarm at that time. ", "Ich habe keinen Melo-Wecker zu dieser Zeit gefunden. ") + beschrijf(w.lijst, nu: nu) }
      } else if w.lijst.count == 1 { weg = w.lijst }
      else { return L("Welke wekker? ", "Which alarm? ", "Welcher Wecker? ") + beschrijf(w.lijst, nu: nu) }
      for r in weg { w.weg(r.id) }
      return weg.count == 1
        ? L("Je wekker van \(zin(weg[0].op, nu: nu)) is weg.", "Your alarm for \(zin(weg[0].op, nu: nu)) is off.", "Dein Wecker für \(zin(weg[0].op, nu: nu)) ist weg.")
        : L("\(weg.count) wekkers zijn weg.", "\(weg.count) alarms are off.", "\(weg.count) Wecker sind weg.")
    }
  }
  static let geen = L("Er staat geen wekker van Melo. Wekkers uit Klok kan Melo niet zien.", "There's no Melo alarm set. Melo can't see alarms from Clock.",
                      "Es ist kein Melo-Wecker gestellt. Wecker aus der Uhr kann Melo nicht sehen.")
  static func beschrijf(_ l: [WekkerRegel], nu: Date) -> String {
    guard !l.isEmpty else { return geen }
    let tijden = l.map { zin($0.op, nu: nu) }
    return l.count == 1 ? L("Er staat één wekker: \(tijden[0]).", "One alarm is set: \(tijden[0]).", "Ein Wecker ist gestellt: \(tijden[0]).")
      : L("Er staan \(l.count) wekkers: ", "\(l.count) alarms are set: ", "\(l.count) Wecker sind gestellt: ") + tijden.joined(separator: ", ") + "."
  }

  /// "morgen 7:00" of "vandaag 22:30".
  static func zin(_ op: Date, nu: Date) -> String {
    let kal = Calendar.current
    let tijd = op.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(MeloTaal.nu.locale))
    let dag = kal.isDate(op, inSameDayAs: nu) ? L("vandaag", "today", "heute")
      : kal.isDate(op, inSameDayAs: kal.date(byAdding: .day, value: 1, to: nu) ?? nu) ? L("morgen", "tomorrow", "morgen")
      : op.formatted(Date.FormatStyle().weekday(.wide).day().month(.wide).locale(MeloTaal.nu.locale))
    return dag + " " + L("om", "at", "um") + " " + tijd
  }
}

/// Een wekker die Melo zette, zoals AlarmKit hem kent.
struct WekkerRegel: Identifiable, Equatable { var id: UUID; var op: Date }

/// De wekkers van Melo (AlarmKit), voor Automatiseringen (TakenScherm.swift) en "welke wekkers staan er?". Een wekker die
/// afging en gestopt is, is weg. Wekkers uit Klok kan een app niet zien.
@MainActor final class Wekkers: ObservableObject {
  static let gedeeld = Wekkers()
  @Published private(set) var lijst: [WekkerRegel] = []
  private var luistert = false

  func ververs() {
    guard AlarmManager.shared.authorizationState == .authorized else { lijst = []; return }
    zet((try? AlarmManager.shared.alarms) ?? [])
    guard !luistert else { return }
    luistert = true
    Task { for await a in AlarmManager.shared.alarmUpdates { self.zet(a) } }
  }

  private func zet(_ alarms: [Alarm], nu: Date = Date()) {
    let kal = Calendar.current
    lijst = alarms.compactMap { a -> WekkerRegel? in
      switch a.schedule {
      case .fixed(let d)?: return WekkerRegel(id: a.id, op: d)
      case .relative(let r)?:
        let op = kal.nextDate(after: nu, matching: DateComponents(hour: r.time.hour, minute: r.time.minute), matchingPolicy: .nextTime) ?? nu
        return WekkerRegel(id: a.id, op: op)
      default: return nil
      }
    }.sorted { $0.op < $1.op }
  }

  func weg(_ id: UUID) {
    if !Droog.mag(.wekker, id.uuidString) { return }   // proef: alleen een wekker die de proef zelf zette
    try? AlarmManager.shared.cancel(id: id)
    lijst.removeAll { $0.id == id }
  }
}
