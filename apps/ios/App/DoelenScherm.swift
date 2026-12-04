// Doelen op de iPhone (28 nov 2026, Muse-functies stap 5; regels in Gedeeld/Doelen.swift, gelijk aan de Mac). Bovenaan typ je
// "elke week hardlopen"; Melo kijkt eerst of je al iets gelijks hebt ("Je hebt al … Nieuw doel of erbij?"), anders een plan in
// drie stappen met Zet doel. Elke dag één gewone melding met de volgende stap. (Op de Mac kan het ook in het gesprek.)
import SwiftUI
import UserNotifications

enum DoelMeldingen {
  static let voorvoegsel = "doel-"
  static func plan(_ doelen: [Doel]) {
    if Droog.aan { return }   // proef: je meldingen blijven zoals ze waren
    let c = UNUserNotificationCenter.current()
    c.getPendingNotificationRequests { r in
      c.removePendingNotificationRequests(withIdentifiers: r.map(\.identifier).filter { $0.hasPrefix(voorvoegsel) })
      for d in doelen where d.actief {
        let m = UNMutableNotificationContent()
        let t = DoelHerkenning.checkIn(d)
        m.title = t.titel; m.body = t.tekst; m.interruptionLevel = .active
        m.userInfo = ["doel": d.id.uuidString]
        var dc = DateComponents(); dc.hour = d.uur; dc.minute = d.minuut
        c.add(UNNotificationRequest(identifier: voorvoegsel + d.id.uuidString, content: m, trigger: UNCalendarNotificationTrigger(dateMatching: dc, repeats: true)))
      }
    }
  }
}

struct DoelenScherm: View {
  @ObservedObject private var lijst = DoelenLijst.gedeeld
  @State private var nieuw = ""
  @State private var voorstel: DoelVoorstel?
  @State private var zin: String?
  @State private var open: UUID?
  var body: some View {
    List {
      Section {
        TextField(L("Nieuw doel, bijvoorbeeld elke week hardlopen", "New goal, e.g. run every week", "Neues Ziel"), text: $nieuw).onSubmit(stelVoor)
        if let v = voorstel {
          Text(DoelHerkenning.vraag(v)).font(.system(size: meeschalend(15), weight: .semibold))
          if v.gelijk == nil { ForEach(v.plan, id: \.self) { Text("· " + $0).foregroundStyle(MeloKleur.grijs) } }
          HStack {
            Button(v.gelijk == nil ? L("Zet doel", "Set goal", "Ziel setzen") : L("Nieuw doel", "New goal", "Neues Ziel")) { zet(v) }.buttonStyle(.borderedProminent).tint(MeloKleur.hoofd)
            if let g = v.gelijk { Button(L("Erbij", "Add to it", "Dazu")) { lijst.voegBij(v, aan: g); zin = L("Staat erbij.", "Added.", "Hinzugefügt."); voorstel = nil; nieuw = "" }.buttonStyle(.bordered) }
          }
        }
        if let zin { Text(zin).foregroundStyle(MeloKleur.grijs) }
      }
      let actief = lijst.doelen.filter(\.actief)
      if actief.isEmpty { Section { Text(L("Nog geen doelen.", "No goals yet.", "Noch keine Ziele.")).foregroundStyle(MeloKleur.grijs) } }
      ForEach(DoelCategorie.allCases, id: \.self) { c in
        let hier = actief.filter { $0.categorie == c }
        if !hier.isEmpty {
          Section(c.naam) {
            ForEach(hier) { d in
              NavigationLink { DoelDetail(id: d.id) } label: {
                HStack {
                  VStack(alignment: .leading, spacing: 4) {
                    Text(d.titel).font(.system(size: meeschalend(15)))
                    let r = d.reeks()
                    Text(L("\(d.subdoelen.filter(\.klaar).count) van \(d.subdoelen.count) stappen", "\(d.subdoelen.filter(\.klaar).count) of \(d.subdoelen.count) steps", "Schritte") + (r > 0 ? L(" · \(r) dagen achter elkaar", " · \(r) days in a row", "") : ""))
                      .font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
                  }
                  Spacer()
                  ProgressView(value: d.voortgang).frame(width: 60).tint(MeloKleur.tekst)
                }
              }
            }
          }
        }
      }
    }
    .listStyle(.insetGrouped)
  }
  func stelVoor() {
    guard let d = DoelHerkenning.verzoek("nieuw doel: " + nieuw) else { zin = L("Schrijf in een paar woorden wat je wilt.", "Write in a few words what you want.", "Ein paar Worte."); return }
    zin = nil; voorstel = DoelHerkenning.voorstel(d.titel, d.categorie, bestaande: lijst.doelen)
  }
  func zet(_ v: DoelVoorstel) {
    let d = lijst.maak(v)
    zin = DoelHerkenning.klaarZin(bestaat: lijst.doel(d.id) != nil, uur: d.uur, minuut: d.minuut, nu: Date()) ?? L("Dat lukte niet.", "That didn't work.", "Hat nicht geklappt.")
    voorstel = nil; nieuw = ""
    Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) }
  }
}

struct DoelDetail: View {
  @ObservedObject private var lijst = DoelenLijst.gedeeld
  let id: UUID
  @State private var stap = ""
  @Environment(\.dismiss) private var weg
  var body: some View {
    if let d = lijst.doel(id) {
      List {
        Section(L("Vandaag", "Today", "Heute")) {
          HStack {
            Button(L("Gedaan", "Done", "Erledigt")) { lijst.checkIn(id, gedaan: true) }.buttonStyle(.borderedProminent).tint(MeloKleur.hoofd)
            Button(L("Niet vandaag", "Not today", "Heute nicht")) { lijst.checkIn(id, gedaan: false) }.buttonStyle(.bordered)
          }
        }
        Section(L("Stappen", "Steps", "Schritte")) {
          ForEach(d.subdoelen) { s in
            Button { lijst.vink(id, stap: s.id) } label: {
              Label(s.titel, systemImage: s.klaar ? "checkmark.circle.fill" : "circle").foregroundStyle(MeloKleur.tekst)
            }
          }
          HStack {
            TextField(L("Nieuwe stap", "New step", "Neuer Schritt"), text: $stap).onSubmit { lijst.voegStapToe(id, stap); stap = "" }
            Button(L("Voeg toe", "Add", "Hinzufügen")) { lijst.voegStapToe(id, stap); stap = "" }
          }
        }
        Section(L("Check-in", "Check-in", "Check-in")) {
          DatePicker(L("Elke dag om", "Every day at", "Jeden Tag um"), selection: Binding(get: {
            Calendar.current.date(bySettingHour: d.uur, minute: d.minuut, second: 0, of: Date()) ?? Date()
          }, set: { t in let c = Calendar.current.dateComponents([.hour, .minute], from: t); lijst.zetTijd(id, uur: c.hour ?? 20, minuut: c.minute ?? 0) }), displayedComponents: .hourAndMinute)
        }
        Section {
          Button(L("Stop met dit doel", "Stop this goal", "Ziel beenden")) { lijst.stop(id); weg() }
          Button(L("Verwijder", "Delete", "Löschen"), role: .destructive) { lijst.verwijder(id); weg() }
        }
      }
      .listStyle(.insetGrouped)
      .navigationTitle(d.titel).navigationBarTitleDisplayMode(.inline)
    }
  }
}
