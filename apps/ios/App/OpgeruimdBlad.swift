// OpgeruimdBlad.swift — wat Melo zelf opruimde, achter de melding "Inbox opgeruimd" (23 nov 2026).
import SwiftUI

// MARK: wat Melo opruimde (23 nov)

/// Een tik op de melding "Inbox opgeruimd" (23 nov: "als ik op zo'n melding klik moet ik wel zien wat hij heeft
/// opgeruimd"): de chat toont dan dit blad. Blijft staan tot de chat het toont, zoals DagstartOpener.
@MainActor final class OpgeruimdOpener: ObservableObject {
  static let gedeeld = OpgeruimdOpener()
  struct Keuze: Identifiable, Equatable { let id: String }
  @Published var open: Keuze?
}

/// Het blad achter de melding: wat er naar Archief ging, en Zet terug.
struct OpgeruimdBlad: View {
  let id: String
  @ObservedObject private var mail = MailVoorstellen.gedeeld
  @Environment(\.dismiss) private var dicht
  @State private var bezig = false
  private var v: InboxVoorstel? { mail.lijst.first { $0.id == id } }

  var body: some View {
    NavigationStack {
      List {
        if let v {
          Section {
            Text(v.tekst).font(.system(size: meeschalend(17)))
          }
          Section(L("Naar Archief", "Moved to Archive", "Ins Archiv")) {
            if let wat = v.wat, !wat.isEmpty {
              ForEach(Array(wat.enumerated()), id: \.offset) { _, r in Text(r).font(.system(size: meeschalend(16))).lineLimit(2) }
            } else {
              Text(L("Welke mails het waren, weet ik niet meer (van vóór 23 nov).", "I no longer know which emails they were (from before 23 Nov).", "Welche E-Mails es waren, weiß ich nicht mehr (vor dem 23. Nov.)."))
                .font(.system(size: meeschalend(16))).foregroundStyle(.secondary)
            }
          }
          Section {
            if v.teruggezet == true {
              Label(L("Staat weer in je inbox", "Back in your inbox", "Wieder im Posteingang"), systemImage: "checkmark.circle")
                .font(.system(size: meeschalend(17)))
            } else if !(v.terugIDs ?? []).isEmpty {
              Button {
                bezig = true
                Task { await mail.zetTerug(id); bezig = false }
              } label: {
                Text(bezig ? L("Even geduld…", "One moment…", "Einen Moment…") : L("Zet alles terug", "Move all back", "Alles zurücklegen"))
                  .font(.system(size: meeschalend(17), weight: .semibold)).frame(maxWidth: .infinity, minHeight: 44)
              }
              .disabled(bezig)
            }
          }
        } else {
          Text(L("Dit opruimen kan ik niet meer vinden.", "I can’t find this tidy-up anymore.", "Dieses Aufräumen finde ich nicht mehr."))
            .font(.system(size: meeschalend(17))).foregroundStyle(.secondary)
        }
      }
      .navigationTitle(L("Opgeruimd", "Tidied", "Aufgeräumt"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { dicht() } } }
    }
  }
}

/// In de chat: het blad zodra de melding getikt is.
struct OpgeruimdHaak: ViewModifier {
  @ObservedObject private var opener = OpgeruimdOpener.gedeeld
  func body(content: Content) -> some View {
    content.sheet(item: $opener.open) { k in OpgeruimdBlad(id: k.id).presentationDetents([.medium, .large]) }
  }
}
