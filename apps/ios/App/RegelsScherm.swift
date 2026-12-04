// Instellingen > Regels (15 nov 2026): welke regels Melo volgt, en wat eerder gold. De regels zelf staan in
// Gedeeld/JouwRegels.swift, de controle in Gedeeld/Poort.swift. Weinig tekst (15 nov): een rij per regel, "+" om er een
// toe te voegen in je eigen woorden, en "Eerder" met vervangen en ingetrokken regels.
import SwiftUI

@MainActor final class RegelsStand: ObservableObject {
  static let gedeeld = RegelsStand()
  @Published private(set) var actief: [Regel] = []
  @Published private(set) var eerder: [Regel] = []
  private init() {
    ververs()
    JouwRegels.gedeeld.veranderd = { Task { @MainActor in RegelsStand.gedeeld.ververs() } }
  }
  func ververs() {
    actief = JouwRegels.gedeeld.actief.sorted { $0.sinds > $1.sinds }
    eerder = JouwRegels.gedeeld.eerder
  }
}

struct RegelsScherm: View {
  @ObservedObject private var stand = RegelsStand.gedeeld
  @ObservedObject private var voorkeuren = Voorkeuren.gedeeld
  @State private var nieuw = false
  @State private var tekst = ""
  @State private var melding: String?

  var body: some View {
    InstPaginaScherm(titel: L("Regels", "Rules", "Regeln")) {
      InstKaart(kop: L("Melo volgt", "Melo follows", "Melo befolgt")) {
        if stand.actief.isEmpty {
          Text(L("Nog geen regels. Zeg bijvoorbeeld \"Plan niets na 22:00\".", "No rules yet. Say for example \"Nothing after 10 pm\".", "Noch keine Regeln. Sag zum Beispiel \"Nichts nach 22 Uhr\"."))
            .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).padding(Ruimte.groep)
        }
        ForEach(stand.actief) { r in
          InstRijInhoud(titel: r.tekst, uitleg: Self.datum(r.sinds)) {
            Button(role: .destructive) { JouwRegels.gedeeld.trekIn(r.id, zin: L("Ingetrokken in Instellingen", "Removed in Settings", "In Einstellungen entfernt")) } label: {
              Image(systemName: "minus.circle.fill").font(.system(size: meeschalend(20))).foregroundStyle(.red)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Intrekken", "Remove", "Entfernen"))
          }
          .accessibilityIdentifier("regel")
        }
      }
      // Schrijfregels uit je correcties en eigen zinnen (29 nov, Gedeeld/Voorkeuren.swift).
      if !voorkeuren.actief.isEmpty {
        InstKaart(kop: L("Zo schrijft Melo", "How Melo writes", "So schreibt Melo")) {
          ForEach(voorkeuren.actief) { r in
            InstRijInhoud(titel: r.soort.zin, uitleg: r.naam ?? r.voor ?? L("Voor iedereen", "For everyone", "Für alle")) {
              Button(role: .destructive) { voorkeuren.trekIn(r.id) } label: {
                Image(systemName: "minus.circle.fill").font(.system(size: meeschalend(20))).foregroundStyle(.red)
              }
              .buttonStyle(.plain)
              .accessibilityLabel(L("Intrekken", "Remove", "Entfernen"))
            }
            .accessibilityIdentifier("schrijfregel")
          }
        }
      }
      if !stand.eerder.isEmpty {
        InstKaart(kop: L("Eerder", "Earlier", "Früher")) {
          ForEach(stand.eerder) { r in
            InstRijInhoud(titel: r.tekst, uitleg: Self.wasZin(r)) {
              if r.status == .ingetrokken {
                Button(L("Zet terug", "Restore", "Wiederherstellen")) { JouwRegels.gedeeld.zetTerug(r.id) }
                  .font(.system(size: meeschalend(14)))
              }
            }
            .foregroundStyle(.secondary)
          }
        }
      }
    }
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button { tekst = ""; nieuw = true } label: { Image(systemName: "plus") }
          .accessibilityLabel(L("Regel toevoegen", "Add rule", "Regel hinzufügen"))
          .accessibilityIdentifier("regelErbij")
      }
    }
    .alert(L("Nieuwe regel", "New rule", "Neue Regel"), isPresented: $nieuw) {
      TextField(L("Plan niets na 22:00", "Nothing after 10 pm", "Nichts nach 22 Uhr"), text: $tekst)
      Button(L("Bewaar", "Save", "Speichern")) {
        melding = JouwRegels.gedeeld.verwerk(tekst) ?? L("Dat herken ik niet als regel.", "I don't recognize that as a rule.", "Das erkenne ich nicht als Regel.")
      }
      Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
    }
    .alert(melding ?? "", isPresented: Binding(get: { melding != nil }, set: { if !$0 { melding = nil } })) {
      Button("OK", role: .cancel) {}
    }
    .accessibilityIdentifier("regelsScherm")
  }

  static func datum(_ d: Date) -> String {
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("d MMM yyyy")
    return f.string(from: d)
  }
  static func wasZin(_ r: Regel) -> String {
    let wanneer = datum(r.geschiedenis.last?.wanneer ?? r.sinds)
    return r.status == .vervangen ? L("Vervangen · \(wanneer)", "Replaced · \(wanneer)", "Ersetzt · \(wanneer)")
      : L("Ingetrokken · \(wanneer)", "Removed · \(wanneer)", "Entfernt · \(wanneer)")
  }
}
