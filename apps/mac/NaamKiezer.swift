// Instellingen › Algemeen › Naam (28 nov 2026, Muse-functies stap 8): Melo, drie voorstellen of je eigen naam.
import SwiftUI

struct NaamKiezer: View {
  @ObservedObject private var stand = MuseStand.gedeeld
  @State private var eigen = ""
  @State private var fout = false
  var body: some View {
    let nu = AssistentNaam.weergave(stand.w.naam)
    Picker(L("Naam van je assistent", "Your assistant's name"), selection: Binding(get: {
      ([AssistentNaam.standaard] + AssistentNaam.voorstellen).contains(nu) ? nu : "eigen"
    }, set: { v in if v != "eigen" { stand.werk { $0.naam = v == AssistentNaam.standaard ? "" : v } } })) {
      ForEach([AssistentNaam.standaard] + AssistentNaam.voorstellen, id: \.self) { Text($0).tag($0) }
      Text(L("Eigen naam", "Your own name")).tag("eigen")
    }
    HStack(spacing: Ruimte.bij) {
      TextField(L("Eigen naam", "Your own name"), text: $eigen).textFieldStyle(.roundedBorder).frame(maxWidth: 200).onSubmit(bewaar)
      Button(L("Bewaar", "Save"), action: bewaar)
      if fout { Text(L("Alleen letters, hooguit 20.", "Letters only, at most 20.")).font(.system(size: 13)).foregroundStyle(.red) }
    }
    .onAppear { if !([AssistentNaam.standaard] + AssistentNaam.voorstellen).contains(nu) { eigen = nu } }
  }
  func bewaar() {
    guard let n = AssistentNaam.schoon(eigen) else { fout = true; return }
    fout = false
    stand.werk { $0.naam = n == AssistentNaam.standaard ? "" : n }
  }
}
