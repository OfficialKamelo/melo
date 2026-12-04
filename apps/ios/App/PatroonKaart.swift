// De voorstelkaart van Patronen (18 nov 2026, fase 1; regels in Gedeeld/Patronen.swift). Op het lege startscherm, boven de
// suggesties, alleen als er nu een routine is. Rustig: geen melding, geen geluid, één kaart. "Vraag het" stuurt de vraag meteen;
// het kruisje is "niet nu" (twee keer van de laatste drie: 14 dagen stil voor die routine). De uitleg zegt waarom.
import SwiftUI

struct PatroonKaart: View {
  /// De vraag versturen, zoals een suggestie (Chat.stuur).
  let stuur: (String) -> Void
  @ObservedObject private var patronen = Patronen.gedeeld
  @Environment(\.scenePhase) private var fase

  var body: some View {
    Group {
      if let v = patronen.voorstel {
        HStack(alignment: .top, spacing: Ruimte.groep) {
          Image(systemName: "clock.arrow.circlepath").font(.system(size: meeschalend(18), weight: .medium)).foregroundStyle(MeloGezicht.blauw)
            .padding(.top, 2)
          VStack(alignment: .leading, spacing: Ruimte.tegen + 2) {
            Text(v.vraag).font(.system(size: meeschalend(16), weight: .semibold)).fixedSize(horizontal: false, vertical: true)
            Text(v.uitleg).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button {
              patronen.aangenomen(v)
              stuur(v.vraag)
            } label: {
              Text(L("Vraag het", "Ask it", "Frag es")).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.white)
                .padding(.horizontal, Ruimte.groep).frame(height: 36).background(MeloGezicht.blauw, in: .capsule)
            }
            .buttonStyle(.plain)
            .padding(.top, Ruimte.tegen)
            .accessibilityIdentifier("patroonVraag")
          }
          Spacer(minLength: 0)
          Button { withAnimation(Beweging.snel) { patronen.weggeklikt(v) } } label: {
            Image(systemName: "xmark").font(.system(size: meeschalend(13), weight: .semibold)).foregroundStyle(.secondary)
              .frame(width: 30, height: 30).contentShape(.rect)
          }
          .buttonStyle(.plain)
          .accessibilityLabel(L("Niet nu", "Not now", "Nicht jetzt"))
        }
        .padding(Ruimte.groep)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 20))
        .transition(Beweging.komt(.opacity.combined(with: .move(edge: .top))))
        .accessibilityElement(children: .contain)
      }
    }
    .onAppear { patronen.ververs() }
    .onChange(of: fase) { if fase == .active { patronen.ververs() } }
  }
}
