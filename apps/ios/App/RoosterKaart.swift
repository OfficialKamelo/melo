// De kaart "Schoolrooster koppelen" (30 nov 2026, Rooster.swift). Kies je systeem, volg drie stappen, plak de link, Voeg toe.
// Melo opent de link als webcal://; de Mac of de iPhone vraagt dan zelf of je wilt abonneren. Melo maakt of wist zelf geen
// agenda's: Zet terug zegt waar je het abonnement weghaalt. Zelfde bestand op de Mac en de iPhone.
import SwiftUI

struct RoosterKaart: View {
  /// De link als je die al in de chat plakte.
  var link: URL? = nil
  @State private var bron: Rooster.Bron = .magister
  @State private var tekst = ""
  @State private var toegevoegd = false
  @State private var terugUitleg = false
  @Environment(\.openURL) private var open
  @Environment(\.accessibilityReduceMotion) private var rustig

  private let inkt = MeloKleur.paar(0x1D1D1F, 0xF5F5F7)
  private let opInkt = MeloKleur.paar(0xFFFFFF, 0x1D1D1F)
  private let grijs = MeloKleur.paar(0x6E6E73, 0xA1A1A6)
  private let vlak = MeloKleur.paar(0xF5F5F7, 0x1C1C1E)
  private let lijn = MeloKleur.paar(0xE5E5EA, 0x38383A)

  private var gevonden: URL? { Rooster.link(in: tekst) ?? link }

  var body: some View {
    VStack(alignment: .leading, spacing: Spacing.m16) {
      Text(L("Schoolrooster koppelen", "Link your school timetable")).font(.system(size: 17, weight: .semibold)).foregroundStyle(inkt)
      if toegevoegd { klaar } else { stappen }
    }
    .padding(Spacing.m16)
    .frame(maxWidth: 560, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(vlak))
    .animation(rustig ? nil : Beweging.uit(0.25), value: toegevoegd)
    .onAppear { if let link, let b = Optional(Rooster.bron(link)), b != .anders { bron = b } }
  }

  @ViewBuilder private var stappen: some View {
    if link == nil {
      HStack(spacing: Spacing.s8) {
        ForEach(Rooster.Bron.allCases, id: \.self) { b in
          Button { withAnimation(Beweging.uit(0.25)) { bron = b } } label: {
            Text(b == .anders ? L("Iets anders", "Something else") : b.rawValue).font(.system(size: 14, weight: .semibold))
              .foregroundStyle(bron == b ? opInkt : inkt).padding(.horizontal, Spacing.m16).frame(height: 32)
              .background(Capsule().fill(bron == b ? inkt : MeloKleur.paar(0xEDEDF0, 0x2C2C2E)))
          }
          .buttonStyle(.plain)
        }
      }
      VStack(alignment: .leading, spacing: Spacing.s8) {
        ForEach(Array(Rooster.stappen(bron).enumerated()), id: \.offset) { i, s in
          HStack(alignment: .top, spacing: Spacing.s8) {
            Text("\(i + 1)").font(.system(size: 12, weight: .bold).monospacedDigit()).foregroundStyle(opInkt)
              .frame(width: 20, height: 20).background(Circle().fill(inkt))
            Text(s).font(.system(size: 15)).foregroundStyle(inkt).fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      Text(L("Niet elke school zet dit aan. Zie je het niet, vraag het dan aan je mentor.", "Not every school turns this on. Can't find it? Ask your mentor."))
        .font(.system(size: 13)).foregroundStyle(grijs)
      TextField(L("Plak de link hier", "Paste the link here"), text: $tekst).textFieldStyle(.plain).font(.system(size: 15))
        .padding(.horizontal, Spacing.m16).frame(height: 44)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(MeloKleur.paar(0xFFFFFF, 0x111113)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(lijn))
      if !tekst.isEmpty, Rooster.link(in: tekst) == nil {
        Text(L("Dit is geen agenda-link. Hij begint met webcal:// of https://.", "This isn't a calendar link. It starts with webcal:// or https://."))
          .font(.system(size: 13)).foregroundStyle(MeloKleur.paar(0xD70015, 0xFF6961))
      }
    } else {
      Text(L("Ik zag een agenda-link van \(Rooster.bron(link!) == .anders ? L("je school", "your school") : Rooster.bron(link!).rawValue). Voeg hem toe aan Agenda, dan weet ik wat je hebt.",
             "I saw a calendar link from \(Rooster.bron(link!) == .anders ? L("your school", "your school") : Rooster.bron(link!).rawValue). Add it to Calendar, and I'll know what you have."))
        .font(.system(size: 15)).foregroundStyle(inkt).fixedSize(horizontal: false, vertical: true)
    }
    Button {
      guard let u = gevonden, let w = Rooster.webcal(u) else { return }
      open(w)
      withAnimation(Beweging.uit(0.25)) { toegevoegd = true }
    } label: {
      Text(L("Voeg toe aan Agenda", "Add to Calendar")).font(.system(size: 15, weight: .semibold)).foregroundStyle(opInkt)
        .frame(maxWidth: .infinity).frame(height: 44).background(Capsule().fill(inkt.opacity(gevonden == nil ? 0.3 : 1)))
    }
    .buttonStyle(.plain).disabled(gevonden == nil)
    Text(L("De link is geheim: ik stuur hem nergens heen, ook niet naar de AI.", "The link is secret: I don't send it anywhere, not even to the AI."))
      .font(.system(size: 12)).foregroundStyle(grijs)
  }

  private var klaar: some View {
    VStack(alignment: .leading, spacing: Spacing.s8) {
      Text(L("Tik in Agenda op Abonneer. Daarna staat je rooster in je agenda en weet ik wat je hebt. Vraag maar: wat heb ik morgen?",
             "Tap Subscribe in Calendar. Then your timetable is in your calendar and I know what you have. Just ask: what do I have tomorrow?"))
        .font(.system(size: 15)).foregroundStyle(inkt).fixedSize(horizontal: false, vertical: true)
        .transition(Beweging.komt(.opacity.combined(with: .offset(y: rustig ? 0 : 6))))
      if terugUitleg {
        Text(Rooster.terugUitleg).font(.system(size: 14)).foregroundStyle(grijs).fixedSize(horizontal: false, vertical: true).transition(.opacity)
      } else {
        Button { withAnimation(Beweging.uit(0.25)) { terugUitleg = true } } label: {
          Text(L("Zet terug", "Undo")).font(.system(size: 14, weight: .semibold)).foregroundStyle(inkt)
            .padding(.horizontal, Spacing.m16).frame(height: 32).background(Capsule().fill(MeloKleur.paar(0xEDEDF0, 0x2C2C2E)))
        }
        .buttonStyle(.plain)
      }
    }
  }
}
