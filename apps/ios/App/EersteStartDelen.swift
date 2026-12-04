// Delen van de eerste start (23 nov 2026, borden "Hoi" en "Jij kiest"): het wolkje, de ring en de lijst met schakelaars. Los van
// MeloToegang en het model, zodat ze zonder toegang te tekenen zijn (toets-borden.sh). Ruimte alleen 4/8/16/32/48.
import SwiftUI

/// Een wit wolkje met een puntje naar de orb.
struct Wolkje: View {
  let tekst: String
  var body: some View {
    Text(tekst).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color(red: 0.114, green: 0.114, blue: 0.122))
      .multilineTextAlignment(.center)
      .padding(.horizontal, 16).padding(.vertical, 8)
      .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
      .overlay(alignment: .bottom) {
        RoundedRectangle(cornerRadius: 2).fill(.white).frame(width: 12, height: 12).rotationEffect(.degrees(45)).offset(y: 4)
      }
      .compositingGroup()
  }
}

/// Een dunne ring om de orb: hier kun je tikken.
struct TikRing: ViewModifier {
  func body(content: Content) -> some View {
    content
      .overlay { Circle().strokeBorder(.white.opacity(0.45), lineWidth: 2).padding(-16) }
      .padding(16)
      .contentShape(Circle())
  }
}

struct KiesRij: Identifiable {
  let toegang: Toegang
  let symbool: String
  let naam: String
  let reden: String
  var id: Toegang { toegang }

  static var alle: [KiesRij] {
    [KiesRij(toegang: .agenda, symbool: "calendar", naam: L("Agenda", "Calendar", "Kalender"), reden: L("Zodat ik zie wanneer je vrij bent.", "So I can see when you’re free.", "Damit ich sehe, wann du frei bist.")),
     KiesRij(toegang: .taken, symbool: "list.bullet", naam: L("Herinneringen", "Reminders", "Erinnerungen"), reden: L("Zodat ik lijstjes voor je maak.", "So I can make lists for you.", "Damit ich Listen für dich mache.")),
     KiesRij(toegang: .meldingen, symbool: "bell", naam: L("Meldingen", "Notifications", "Mitteilungen"), reden: L("Alleen als het echt nodig is.", "Only when it really matters.", "Nur wenn es wirklich nötig ist.")),
     KiesRij(toegang: .camera, symbool: "doc.viewfinder", naam: L("Brieven scannen", "Scan letters", "Briefe scannen"), reden: L("Zodat ik je post kan lezen.", "So I can read your mail.", "Damit ich deine Post lesen kann."))]
  }
}

struct KiesLijst: View {
  let aan: (Toegang) -> Bool
  /// Waar Apple nu om vraagt.
  var bezig: Toegang? = nil
  let zet: (Toegang, Bool) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 32) {
      VStack(alignment: .leading, spacing: 4) {
        Text(L("Waar zal ik je mee helpen?", "What shall I help you with?", "Wobei soll ich dir helfen?")).font(.system(size: 28, weight: .bold)).foregroundStyle(MeloKleur.tekst)
          .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
        Text(L("Jij kiest. Het kan later ook.", "You choose. Later is fine too.", "Du entscheidest. Später geht auch.")).font(.system(size: 17)).foregroundStyle(MeloKleur.grijs)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, 16)
      VStack(spacing: 0) {
        ForEach(Array(KiesRij.alle.enumerated()), id: \.element.id) { n, r in
          if n > 0 { MeloKleur.lijn.frame(height: 1).padding(.leading, 72) }
          rij(r)
        }
      }
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.vlak))
    }
  }

  private func rij(_ r: KiesRij) -> some View {
    HStack(spacing: 16) {
      Image(systemName: r.symbool).font(.system(size: 19, weight: .medium)).foregroundStyle(MeloKleur.tekst)
        .frame(width: 40, height: 40).background(MeloKleur.knop, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        Text(r.naam).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
        Text(r.reden).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
      Toggle("", isOn: Binding(get: { aan(r.toegang) || bezig == r.toegang }, set: { zet(r.toegang, $0) }))
#if TOETS
        .toggleStyle(GetekendeSchakelaar())   // ImageRenderer tekent de echte schakelaar niet
#else
        .toggleStyle(.switch).labelsHidden().tint(MeloKleur.groen)
#endif
        .accessibilityLabel(r.naam).accessibilityHint(r.reden).accessibilityIdentifier("kies.\(r.toegang.rawValue)")
    }
    .padding(16).frame(minHeight: 72)
  }
}

#if TOETS
private struct GetekendeSchakelaar: ToggleStyle {
  func makeBody(configuration c: Configuration) -> some View {
    Capsule().fill(c.isOn ? MeloKleur.groen : MeloKleur.uitKnop).frame(width: 51, height: 31)
      .overlay(alignment: c.isOn ? .trailing : .leading) { Circle().fill(.white).frame(width: 27, height: 27).padding(2) }
  }
}
#endif
