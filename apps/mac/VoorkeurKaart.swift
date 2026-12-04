// De kaart onder "Zal ik dit voortaan zo doen?" (29 nov 2026, Laya-idee: leren van correcties). Nee of Ja; na Ja krimpt hij
// tot de bon "Onthouden als regel" met Zet terug, zoals bij Gedaan (Bon.swift). De regel zelf: Voorkeuren.swift.
import SwiftUI

struct VoorkeurKaart: View {
  let voorstel: VoorkeurVoorstel
  @State private var stand: Stand = .vraag
  enum Stand: Equatable { case vraag, nee, regel(UUID), terug, mislukt }

  var body: some View {
    Group {
      switch stand {
      case .vraag:
        HStack(spacing: Ruimte.bij) {
          MuseKnop(titel: L("Nee", "No", "Nein")) { stand = .nee }
          MuseKnop(titel: L("Ja", "Yes", "Ja"), hoofd: true) {
            stand = Voorkeuren.gedeeld.neem(voorstel).map { .regel($0.id) } ?? .mislukt
          }
        }
      case .nee:
        Text(L("Goed, ik onthoud niets.", "OK, I won't remember that.", "Gut, ich merke mir nichts.")).font(.system(size: 13)).foregroundStyle(.secondary)
      case .regel(let id):
        BonRegel(titel: L("Onthouden als regel", "Saved as a rule", "Als Regel gemerkt"), regel: voorstel.soort.zin,
                 knop: L("Zet terug", "Undo", "Rückgängig")) {
          Voorkeuren.gedeeld.zetTerug(id); stand = .terug
        }
      case .terug:
        BonRegel(titel: L("Onthouden als regel", "Saved as a rule", "Als Regel gemerkt"), regel: voorstel.soort.zin, knop: "",
                 stand: .terug(L("Teruggezet", "Undone", "Rückgängig gemacht"))) {}
      case .mislukt:
        Text(L("Die regel kan ik niet onthouden.", "I can't keep that rule.", "Diese Regel kann ich mir nicht merken.")).font(.system(size: 13)).foregroundStyle(.secondary)
      }
    }
    .frame(maxWidth: 560, alignment: .leading)
  }
}
