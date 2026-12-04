// Mail zoeken op betekenis (18 nov 2026): MailZoeken (Gedeeld) krijgt EmbeddingGemma van de app. Nu via de herkenner
// (Hulpmodel.herkenner, dezelfde 300M die al geladen is); straks via ModelBeheer.inbed, die dit op één rij met de rest zet.
// Is EmbeddingGemma er niet (laadt nog, geheugendruk), dan nil: MailZoeken zoekt dan alleen op woorden.
import Foundation
import MLXEmbedders

@MainActor enum MailZoekenKoppeling {
  static func zetAan() {
    MailZoeken.inbedder = { teksten, vraag in
      guard let c = await MainActor.run(body: { () -> EmbedderModelContainer? in
        let h = Hulpmodel.herkenner
        return h.staat == .klaar ? h.inbedder : nil
      }) else { return nil }
      let voor = vraag ? "task: search result | query: " : "title: none | text: "
      let v = await Herkenner.inbed(teksten.map { voor + $0 }, c)
      return v.count == teksten.count ? v : nil
    }
  }
}
