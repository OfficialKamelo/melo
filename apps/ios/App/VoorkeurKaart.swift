// De kaart onder "Zal ik dit voortaan zo doen?" (29 nov 2026, Laya-idee: leren van correcties). Nee of Ja, in de stijl van
// de koppelkaart; na Ja krimpt hij tot de bon "Onthouden als regel" met Zet terug (Bon.swift). De regel zelf: Gedeeld/Voorkeuren.swift.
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
          Button { stand = .nee } label: {
            Text(L("Nee", "No", "Nein")).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.primary)
              .frame(maxWidth: .infinity).frame(height: 48)
              .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.07)))
          }
          .buttonStyle(.plain).accessibilityIdentifier("voorkeurNee")
          Button { stand = Voorkeuren.gedeeld.neem(voorstel).map { .regel($0.id) } ?? .mislukt } label: {
            Text(L("Ja", "Yes", "Ja")).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(.background)
              .frame(maxWidth: .infinity).frame(height: 48)
              .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary))
          }
          .buttonStyle(.plain).accessibilityIdentifier("voorkeurJa")
        }
      case .nee:
        Text(L("Goed, ik onthoud niets.", "OK, I won't remember that.", "Gut, ich merke mir nichts.")).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      case .regel(let id):
        BonRegel(titel: L("Onthouden als regel", "Saved as a rule", "Als Regel gemerkt"), regel: voorstel.soort.zin,
                 knop: L("Zet terug", "Undo", "Rückgängig")) {
          Voorkeuren.gedeeld.zetTerug(id); stand = .terug
        }
      case .terug:
        BonRegel(titel: L("Onthouden als regel", "Saved as a rule", "Als Regel gemerkt"), regel: voorstel.soort.zin, knop: "",
                 stand: .terug(L("Teruggezet", "Undone", "Rückgängig gemacht"))) {}
      case .mislukt:
        Text(L("Die regel kan ik niet onthouden.", "I can't keep that rule.", "Diese Regel kann ich mir nicht merken.")).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
      }
    }
    .frame(maxWidth: 360, alignment: .leading)
  }
}
