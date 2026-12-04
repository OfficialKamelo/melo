// HerinnerActies.swift — iets doen met herinneringen die er al staan (17 nov: "melo moet interactief met herinneringen
// kunnen werken"): de lijst van vandaag met afvinken, verzetten, weghalen en terugzetten. Elke wijziging pas na jouw tik (de
// chat vraagt eerst, Chat.herinnerRoute). In een proef (-droog) gebeurt niets echt: dan doet het alsof.
import EventKit
import SwiftUI

struct HerinneringRij: Identifiable, Equatable, Sendable {
  let id: String
  var titel: String
  var moment: Date?
  var klaar = false
}

enum HerinnerActies {
  /// Wat je vandaag nog moet doen: open herinneringen met vandaag of eerder als datum. Zonder toegang of in een proef: leeg.
  static func vandaag(nu: Date = Date()) async -> [HerinneringRij] {
    if Droog.nep { return [] }
    guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return [] }
    let w = EKEventStore(), k = Calendar.current
    let eind = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu)) ?? nu
    let p = w.predicateForIncompleteReminders(withDueDateStarting: nil, ending: eind, calendars: nil)
    return await withCheckedContinuation { c in
      w.fetchReminders(matching: p) { r in
        let rijen = (r ?? []).map { r in HerinneringRij(id: r.calendarItemIdentifier, titel: r.title ?? "", moment: r.dueDateComponents.flatMap { k.date(from: $0) }) }
        c.resume(returning: rijen.sorted { ($0.moment ?? .distantPast) < ($1.moment ?? .distantPast) })
      }
    }
  }

  /// De herinnering die Melo net zette: op id (Meteen.Terug), anders de nieuwste open met deze titel.
  static func zoek(id: String?, titel: String) async -> String? {
    if Droog.nep { return id ?? "proef" }
    let w = EKEventStore()
    if let id, w.calendarItem(withIdentifier: id) is EKReminder { return id }
    guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else { return nil }
    let p = w.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
    return await withCheckedContinuation { c in
      w.fetchReminders(matching: p) { r in
        let mooi = (r ?? []).filter { ($0.title ?? "").caseInsensitiveCompare(titel) == .orderedSame }
          .max { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }
        c.resume(returning: mooi?.calendarItemIdentifier)
      }
    }
  }

  /// Afvinken (of weer open zetten).
  @discardableResult static func vink(_ id: String, klaar: Bool = true) -> Bool {
    if Droog.aan, !Droog.mag(.herinnering, id) { return true }   // proef: alleen wat de proef zelf maakte (-opruimen)
    let w = EKEventStore()
    guard let r = w.calendarItem(withIdentifier: id) as? EKReminder else { return false }
    r.isCompleted = klaar
    return (try? w.save(r, commit: true)) != nil
  }

  /// Naar een ander moment, met de melding mee.
  @discardableResult static func verzet(_ id: String, naar d: Date) -> Bool {
    if Droog.aan, !Droog.mag(.herinnering, id) { return true }
    let w = EKEventStore()
    guard let r = w.calendarItem(withIdentifier: id) as? EKReminder else { return false }
    r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: d)
    r.alarms?.forEach { r.removeAlarm($0) }
    r.addAlarm(EKAlarm(absoluteDate: d))
    return (try? w.save(r, commit: true)) != nil
  }

  /// Weghalen. Geeft wat nodig is om hem terug te zetten.
  static func weg(_ id: String) -> (titel: String, moment: Date?)? {
    if Droog.aan, !Droog.mag(.herinnering, id) { return ("", nil) }
    let w = EKEventStore()
    guard let r = w.calendarItem(withIdentifier: id) as? EKReminder else { return nil }
    let terug = (r.title ?? "", r.dueDateComponents.flatMap { Calendar.current.date(from: $0) })
    guard (try? w.remove(r, commit: true)) != nil else { return nil }
    return terug
  }

  /// Terugzetten na weghalen: een nieuwe herinnering met dezelfde titel en tijd. Geeft het nieuwe id.
  static func zetTerug(titel: String, moment: Date?) -> String? {
    if Droog.nep { return "proef" }
    let w = EKEventStore()
    let r = EKReminder(eventStore: w)
    r.title = titel
    r.calendar = w.defaultCalendarForNewReminders()
    if let moment {
      r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: moment)
      r.addAlarm(EKAlarm(absoluteDate: moment))
    }
    guard (try? w.save(r, commit: true)) != nil else { return nil }
    Droog.noteer(.herinnering, r.calendarItemIdentifier)   // -opruimen: na het gesprek weer weg
    return r.calendarItemIdentifier
  }
}

/// "Wat moet ik nog doen vandaag": de lijst in het antwoord, één tik vinkt af (nog een tik zet hem terug open).
struct HerinneringenLijst: View {
  @State var rijen: [HerinneringRij]
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach($rijen) { $r in
        Button {
          let nieuw = !r.klaar
          if HerinnerActies.vink(r.id, klaar: nieuw) { Beweging.klik(); withAnimation(Beweging.snel) { r.klaar = nieuw } }
        } label: {
          HStack(spacing: Ruimte.groep) {
            Image(systemName: r.klaar ? "checkmark.circle.fill" : "circle")
              .font(.system(size: meeschalend(22))).foregroundStyle(r.klaar ? MeloGezicht.blauw : Color.secondary)
            VStack(alignment: .leading, spacing: Ruimte.tegen) {
              Text(r.titel).strikethrough(r.klaar).foregroundStyle(r.klaar ? .secondary : .primary)
              if let m = r.moment { Text(PlanKaart.dag(m)).font(.system(size: meeschalend(15))).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 0)
          }
          .padding(.vertical, Ruimte.bij)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(r.klaar ? L("Gedaan", "Done", "Erledigt") : L("Open", "Open", "Offen"))
      }
    }
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.bij)
    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.secondarySystemBackground)))
  }
}
