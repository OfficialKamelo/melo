// Instellingen > Regels op de Mac (15 nov 2026), zelfde gedrag als melo-ios App/RegelsScherm.swift: welke regels Melo volgt,
// "+" om er een toe te voegen in je eigen woorden, en "Eerder" met vervangen en ingetrokken regels (Zet terug). De regels
// zelf staan in JouwRegels.swift, de controle in Poort.swift. In de stijl van Instellingen.swift (InstVorm, InstRij).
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

struct InstRegels: View {
  @ObservedObject private var stand = RegelsStand.gedeeld
  @ObservedObject private var voorkeuren = Voorkeuren.gedeeld
  @State private var nieuw = false
  @State private var tekst = ""
  @State private var melding: String?

  var body: some View {
    InstVorm {
      Section {
        if stand.actief.isEmpty {
          InstRij(titel: L("Nog geen regels", "No rules yet", "Noch keine Regeln"),
                  uitleg: L("Zeg bijvoorbeeld \"Plan niets na 22:00\".", "Say for example \"Nothing after 10 pm\".", "Sag zum Beispiel \"Nichts nach 22 Uhr\".")) { EmptyView() }
        }
        ForEach(stand.actief) { r in
          InstRij(titel: r.tekst, uitleg: Self.datum(r.sinds)) {
            Button(L("Intrekken", "Remove", "Entfernen")) { JouwRegels.gedeeld.trekIn(r.id, zin: L("Ingetrokken in Instellingen", "Removed in Settings", "In Einstellungen entfernt")) }
          }
          .accessibilityIdentifier("regel")
        }
        InstRij(titel: L("Regel toevoegen", "Add rule", "Regel hinzufügen")) {
          Button { tekst = ""; nieuw = true } label: { Image(systemName: "plus") }
            .accessibilityLabel(L("Regel toevoegen", "Add rule", "Regel hinzufügen"))
            .accessibilityIdentifier("regelErbij")
        }
      } header: {
        Text(L("Melo volgt", "Melo follows", "Melo befolgt"))
      }
      // Schrijfregels uit je correcties en eigen zinnen (29 nov, Voorkeuren.swift).
      if !voorkeuren.actief.isEmpty {
        Section {
          ForEach(voorkeuren.actief) { r in
            InstRij(titel: r.soort.zin, uitleg: r.naam ?? r.voor ?? L("Voor iedereen", "For everyone", "Für alle")) {
              Button(L("Intrekken", "Remove", "Entfernen")) { voorkeuren.trekIn(r.id) }
            }
            .accessibilityIdentifier("schrijfregel")
          }
        } header: {
          Text(L("Zo schrijft Melo", "How Melo writes", "So schreibt Melo"))
        }
      }
      if !stand.eerder.isEmpty {
        Section {
          ForEach(stand.eerder) { r in
            InstRij(titel: r.tekst, uitleg: Self.wasZin(r)) {
              if r.status == .ingetrokken {
                Button(L("Zet terug", "Restore", "Wiederherstellen")) { JouwRegels.gedeeld.zetTerug(r.id) }
              }
            }
            .foregroundStyle(.secondary)
          }
        } header: {
          Text(L("Eerder", "Earlier", "Früher"))
        }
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
