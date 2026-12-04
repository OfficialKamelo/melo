// Opdrachten als koppeling (13 nov 2026: "Eén koppeling die honderden apps opent (AH, Tikkie, slimme lampen)").
// - Mijn opdrachten: iOS geeft geen lijst van je opdrachten, dus jij zet de namen hier. Dan start Melo ze ook zonder het
//   woord opdracht ("Ochtendroutine", "start AH-lijst met melk en eieren"), en de takenmotor kan er één kiezen (Doe het).
// - Terug uit Opdrachten: wat een opdracht teruggeeft, toont Melo hier (OpdrachtUitslagBlad). Alleen informatie; Melo doet
//   er niets mee tot jij iets vraagt (OpdrachtTerug, Gedeeld/Koppelingen.swift).
import SwiftUI
import UIKit

struct MijnOpdrachtenSectie: View {
  @State private var namen: [String] = AppleOpdracht.bekend
  @State private var nieuw = ""
  var body: some View {
    Section {
      ForEach(namen, id: \.self) { n in
        Text(n).font(.system(size: meeschalend(15)))
      }
      .onDelete { r in
        for i in r { AppleOpdracht.vergeet(namen[i]) }
        namen = AppleOpdracht.bekend
      }
      HStack {
        TextField(L("Naam van een opdracht", "Name of a shortcut", "Name eines Kurzbefehls"), text: $nieuw)
          .textInputAutocapitalization(.sentences).autocorrectionDisabled().submitLabel(.done)
          .onSubmit(voegToe)
          .accessibilityIdentifier("opdrachten.nieuw")
        Button(action: voegToe) { Image(systemName: "plus.circle.fill").font(.system(size: meeschalend(22))) }
          .disabled(nieuw.trimmingCharacters(in: .whitespaces).isEmpty)
          .accessibilityLabel(L("Voeg toe", "Add", "Hinzufügen"))
      }
    } header: {
      Text(L("Mijn opdrachten", "My shortcuts", "Meine Kurzbefehle"))
    } footer: {
      Text(L("Schrijf de naam precies zoals in Opdrachten. Dan kun je zeggen: “Ochtendroutine” of “Start AH-lijst met melk en eieren”. Wat de opdracht teruggeeft, zie je daarna in Melo.",
             "Write the name exactly as in Shortcuts. Then you can say: “Morning routine” or “Run Shopping list with milk and eggs”. What the shortcut returns shows up in Melo afterwards.",
             "Schreib den Namen genau wie in Kurzbefehle. Dann kannst du sagen: „Morgenroutine“ oder „Starte Einkaufsliste mit Milch und Eiern“. Was der Kurzbefehl zurückgibt, siehst du danach in Melo."))
    }
  }
  private func voegToe() {
    AppleOpdracht.onthoud(nieuw)
    nieuw = ""
    namen = AppleOpdracht.bekend
  }
}

/// Wat een opdracht teruggaf. Kopieer, of zet het in het veld om er iets over te vragen (jij tikt op versturen).
struct OpdrachtUitslagBlad: View {
  let uitslag: OpdrachtTerug.Uitslag
  let vraagErover: (String) -> Void
  @Environment(\.dismiss) private var weg
  var kop: String {
    uitslag.gelukt ? L("„\(uitslag.naam)” is klaar", "“\(uitslag.naam)” is done", "„\(uitslag.naam)“ ist fertig")
                   : L("„\(uitslag.naam)” is niet gelukt", "“\(uitslag.naam)” didn’t finish", "„\(uitslag.naam)“ hat nicht geklappt")
  }
  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          Label(kop, systemImage: uitslag.gelukt ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            .font(.system(size: meeschalend(17), weight: .semibold))
            .foregroundStyle(uitslag.gelukt ? Color.primary : Color.orange)
          if uitslag.tekst.isEmpty {
            Text(uitslag.gelukt ? L("De opdracht gaf geen tekst terug.", "The shortcut didn’t return any text.", "Der Kurzbefehl hat keinen Text zurückgegeben.")
                                : L("Open hem in Opdrachten om te zien waarom.", "Open it in Shortcuts to see why.", "Öffne ihn in Kurzbefehle, um zu sehen, warum."))
              .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
          } else {
            Text(uitslag.tekst).font(.system(size: meeschalend(15))).textSelection(.enabled)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(20)
      }
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { weg() } }
        if !uitslag.tekst.isEmpty {
          ToolbarItemGroup(placement: .bottomBar) {
            Button { UIPasteboard.general.string = uitslag.tekst } label: { Label(L("Kopieer", "Copy", "Kopieren"), systemImage: "doc.on.doc") }
            Spacer()
            Button {
              weg()
              vraagErover(L("Wat betekent dit? (uit mijn opdracht \(uitslag.naam))\n\n\(uitslag.tekst)", "What does this mean? (from my shortcut \(uitslag.naam))\n\n\(uitslag.tekst)", "Was bedeutet das? (aus meinem Kurzbefehl \(uitslag.naam))\n\n\(uitslag.tekst)"))
            } label: { Label(L("Vraag Melo erover", "Ask Melo about it", "Frag Melo dazu"), systemImage: "bubble.left") }
          }
        }
      }
    }
    .presentationDetents([.medium, .large])
  }
}
