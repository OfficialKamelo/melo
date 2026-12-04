// Instellingen › Privacy › Download je gegevens (28 nov 2026, Muse-functies stap 13). Pas na jouw keuze van een plek wordt
// er ontsleuteld en geschreven, en alleen daar (Gegevensexport.swift).
import SwiftUI
import AppKit

struct GegevensDownloadRij: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject var geheugen: Geheugen
  @State private var melding: String?
  var body: some View {
    InstRij(titel: L("Download je gegevens", "Download your data"),
            uitleg: melding ?? L("Over jou, gesprekken, taken, doelen en artefacten in één zip. Niet versleuteld: kies zelf waar.", "About you, chats, tasks, goals and artifacts in one zip. Not encrypted: you choose where.")) {
      Button(L("Download…", "Download…")) { download() }
    }
  }
  func download() {
    let p = NSSavePanel()
    p.nameFieldStringValue = "Melo-" + Gegevensexport.datum(Date()) + ".zip"
    p.allowedContentTypes = [.zip]
    guard p.runModal() == .OK, let doel = p.url else { return }
    let b = Gegevensexport.bestanden(
      jouwNaam: geheugen.profiel.naam, overJou: geheugen.profiel.overJou, feiten: geheugen.profiel.feiten.map(\.tekst),
      gesprekken: melo.gesprekken.map { .init(titel: $0.titel, datum: $0.bijgewerkt, berichten: $0.msgs.map { ($0.me, $0.text) }) },
      taken: TakenLijst.gedeeld.taken.map { (titel: $0.titel, wanneer: Taken.wanneer($0)) },
      doelen: DoelenLijst.gedeeld.doelen,
      artefacten: melo.artefacten.map { .init(titel: $0.titel, tekst: $0.tekst, datum: $0.datum) },
      beslissingen: GoedkeuringLog.gedeeld.items)
    do {
      try Bestanden.zip(b).write(to: doel, options: .atomic)
      melding = L("Bewaard in \(doel.lastPathComponent).", "Saved as \(doel.lastPathComponent).")
    } catch { melding = L("Dat lukte niet.", "That didn't work.") }
  }
}
