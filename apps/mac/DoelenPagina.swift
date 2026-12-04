// Doelen in de app (28 nov 2026, Muse-functies stap 5): de kaart in het gesprek, de pagina Doelen en de check-in als melding.
// De regels staan in Doelen.swift. De melding is een gewone melding van macOS, één per doel per dag, met de volgende stap.
import SwiftUI
import UserNotifications

enum DoelMeldingen {
  static let voorvoegsel = "doel-"
  /// Alle check-ins opnieuw: weg wat er stond, één per actief doel. In een toets of zonder venster: niets.
  static func plan(_ doelen: [Doel]) {
    guard !ZonderVenster.aan else { return }
    let c = UNUserNotificationCenter.current()
    c.getPendingNotificationRequests { r in
      c.removePendingNotificationRequests(withIdentifiers: r.map(\.identifier).filter { $0.hasPrefix(voorvoegsel) })
      for d in doelen where d.actief {
        let m = UNMutableNotificationContent()
        let t = DoelHerkenning.checkIn(d)
        m.title = t.titel; m.body = t.tekst; m.sound = nil
        m.interruptionLevel = .active
        m.userInfo = ["doel": d.id.uuidString]
        var dc = DateComponents(); dc.hour = d.uur; dc.minute = d.minuut
        c.add(UNNotificationRequest(identifier: voorvoegsel + d.id.uuidString, content: m, trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)))
      }
    }
  }
}

/// De kaart onder Melo's zin in het gesprek: Zet doel / Niet nu, of bij een gelijk doel Nieuw doel / Erbij.
struct DoelKaart: View {
  @ObservedObject var chat: Chat
  let voorstel: DoelVoorstel
  let bij: UUID
  @State private var klaar = false
  var body: some View {
    if !klaar {
      HStack(spacing: Ruimte.bij) {
        if let g = voorstel.gelijk {
          MuseKnop(titel: L("Nieuw doel", "New goal"), hoofd: true) { zet(nieuw: true) }
          MuseKnop(titel: L("Erbij", "Add to it")) {
            DoelenLijst.gedeeld.voegBij(voorstel, aan: g)
            antwoord(DoelenLijst.gedeeld.doel(g)?.subdoelen.contains { $0.titel == voorstel.titel } == true
                     ? L("Staat erbij, als stap bij \(voorstel.gelijkTitel ?? "").", "Added as a step to \(voorstel.gelijkTitel ?? "").")
                     : L("Dat lukte niet.", "That didn't work."))
          }
        } else {
          MuseKnop(titel: L("Zet doel", "Set goal"), hoofd: true) { zet(nieuw: true) }
          MuseKnop(titel: L("Niet nu", "Not now")) { antwoord(L("Goed, ik zet niets.", "OK, I won't set anything.")) }
        }
      }
      .frame(maxWidth: 560, alignment: .leading)
    }
  }
  func zet(nieuw: Bool) {
    let d = DoelenLijst.gedeeld.maak(voorstel)
    let bestaat = DoelenLijst.gedeeld.doel(d.id) != nil
    antwoord(DoelHerkenning.klaarZin(bestaat: bestaat, uur: d.uur, minuut: d.minuut, nu: Date()) ?? L("Dat lukte niet. Het doel staat niet in Doelen.", "That didn't work."))
  }
  func antwoord(_ t: String) {
    klaar = true
    withAnimation(Beweging.groei) { chat.msgs.append(Msg(me: false, text: t)) }
  }
}

struct DoelenPagina: View {
  @ObservedObject private var lijst = DoelenLijst.gedeeld
  @State private var open: UUID?
  var body: some View {
    MusePagina(titel: L("Doelen", "Goals"), regel: L("Zeg in een gesprek: nieuw doel: …", "Say in a chat: new goal: …")) {
      VStack(alignment: .leading, spacing: 0) {
        let actief = lijst.doelen.filter(\.actief)
        if actief.isEmpty { MuseLeeg(tekst: L("Nog geen doelen.", "No goals yet.")) }
        ForEach(DoelCategorie.allCases, id: \.self) { c in
          let hier = actief.filter { $0.categorie == c }
          if !hier.isEmpty {
            MuseKop(titel: c.naam, klein: true).padding(.top, Ruimte.groep)
            ForEach(hier) { d in
              MuseRij(titel: d.titel, regel: regel(d), tik: { open = d.id }) {
                ProgressView(value: d.voortgang).frame(width: 80).tint(MeloKleur.tekst)
                  .accessibilityLabel(L("\(Int(d.voortgang * 100)) procent", "\(Int(d.voortgang * 100)) percent"))
              }
            }
          }
        }
      }
    }
    .sheet(item: Binding(get: { open.map { IDDoos(id: $0) } }, set: { open = $0?.id })) { x in DoelBlad(id: x.id) { open = nil } }
  }
  func regel(_ d: Doel) -> String {
    let klaar = d.subdoelen.filter(\.klaar).count
    let r = d.reeks()
    return L("\(klaar) van \(d.subdoelen.count) stappen", "\(klaar) of \(d.subdoelen.count) steps") + (r > 0 ? L(" · \(r) dagen achter elkaar", " · \(r) days in a row") : "")
  }
}

struct IDDoos: Identifiable { let id: UUID }

struct DoelBlad: View {
  @ObservedObject private var lijst = DoelenLijst.gedeeld
  let id: UUID
  let sluit: () -> Void
  @State private var stap = ""
  var body: some View {
    if let d = lijst.doel(id) {
      MuseBlad(titel: d.titel, sluit: sluit) {
        Text(d.categorie.naam).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).padding(.bottom, Ruimte.groep)
        Text(L("Vandaag", "Today")).font(.system(size: 17, weight: .semibold)).padding(.bottom, Ruimte.bij)
        HStack(spacing: Ruimte.bij) {
          MuseKnop(titel: L("Gedaan", "Done"), hoofd: true) { lijst.checkIn(id, gedaan: true) }
          MuseKnop(titel: L("Niet vandaag", "Not today")) { lijst.checkIn(id, gedaan: false) }
          if let c = d.checkIns.last, Calendar.current.isDateInToday(c.dag) {
            Text(c.gedaan ? L("Genoteerd: gedaan", "Noted: done") : L("Genoteerd: niet vandaag", "Noted: not today")).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs)
          }
        }
        Text(L("Stappen", "Steps")).font(.system(size: 17, weight: .semibold)).padding(.top, 32).padding(.bottom, Ruimte.bij)
        ForEach(d.subdoelen) { s in
          MuseRij(titel: s.titel, tik: { lijst.vink(id, stap: s.id) }) {
            Image(systemName: s.klaar ? "checkmark.circle.fill" : "circle").font(.system(size: 15)).foregroundStyle(s.klaar ? MeloKleur.tekst : MeloKleur.grijs)
          }
        }
        HStack(spacing: Ruimte.bij) {
          TextField(L("Nieuwe stap", "New step"), text: $stap).textFieldStyle(.plain).font(.system(size: 15)).onSubmit { lijst.voegStapToe(id, stap); stap = "" }
          MuseKnop(titel: L("Voeg toe", "Add")) { lijst.voegStapToe(id, stap); stap = "" }
        }
        .padding(.vertical, Ruimte.bij)
        Text(L("Check-in", "Check-in")).font(.system(size: 17, weight: .semibold)).padding(.top, 32).padding(.bottom, Ruimte.bij)
        DatePicker(L("Elke dag om", "Every day at"), selection: Binding(get: {
          Calendar.current.date(bySettingHour: d.uur, minute: d.minuut, second: 0, of: Date()) ?? Date()
        }, set: { t in let c = Calendar.current.dateComponents([.hour, .minute], from: t); lijst.zetTijd(id, uur: c.hour ?? 20, minuut: c.minute ?? 0) }),
                   displayedComponents: .hourAndMinute).font(.system(size: 15))
        HStack(spacing: Ruimte.bij) {
          MuseKnop(titel: L("Stop met dit doel", "Stop this goal")) { lijst.stop(id); sluit() }
          MuseKnop(titel: L("Verwijder", "Delete")) { lijst.verwijder(id); sluit() }
        }
        .padding(.top, 32)
      }
    }
  }
}
