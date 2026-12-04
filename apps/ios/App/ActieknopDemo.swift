// Kleine animatie in de eerste start (Welkom.swift, stap Actieknop; 31 okt: "laat met een kleine video zien wat die
// actieknop doet", "dus video met dat je de vraag gwn snel kan stellen"). De bovenkant van een iPhone: de Actieknop gaat in
// (zonder Actieknop: twee tikken op de achterkant), het venster van Vraag Melo zakt in beeld, de vraag wordt getypt en Melo
// antwoordt meteen. Drie voorbeelden achter elkaar, steeds opnieuw. Geen videobestand: zo volgt het de taal en de donkere
// modus. Met Beweging beperken staat het eerste voorbeeld stil, al beantwoord.
import SwiftUI

struct ActieknopDemo: View {
  private struct Voorbeeld { let vraag: String; let antwoord: String; let icoon: String }
  private let voorbeelden = [
    Voorbeeld(vraag: L("Zet om 7:00 mijn wekker", "Set my alarm for 7:00", "Stell meinen Wecker auf 7:00"),
              antwoord: L("Je wekker staat op morgen om 7:00.", "Your alarm is set for tomorrow at 7:00.", "Dein Wecker ist auf morgen um 7:00 gestellt."), icoon: "alarm.fill"),
    Voorbeeld(vraag: L("Tandarts morgen om 10:00", "Dentist tomorrow at 10:00", "Zahnarzt morgen um 10:00"),
              antwoord: L("Staat in Agenda: Tandarts, morgen om 10:00.", "Added to Calendar: Dentist, tomorrow at 10:00.", "Im Kalender: Zahnarzt, morgen um 10:00."), icoon: "calendar"),
    Voorbeeld(vraag: L("Hoeveel is 15% van € 84?", "What's 15% of €84?", "Wie viel sind 15 % von 84 €?"),
              antwoord: L("15% van € 84 is € 12,60.", "15% of €84 is €12.60.", "15 % von 84 € sind 12,60 €."), icoon: "equal.circle.fill"),
  ]

  @State private var nummer = 0
  @State private var ingedrukt = false
  @State private var venster = false
  @State private var getypt = 0
  @State private var beantwoord = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging

  private var v: Voorbeeld { voorbeelden[nummer] }
  private let blauw = Color(hex: 0x1A8CFF)

  var body: some View {
    telefoon
    .frame(width: 250, height: 196, alignment: .top)
    // Alleen de bovenkant van de iPhone, onderaan zacht weg.
    .mask(LinearGradient(stops: [.init(color: .black, location: 0.78), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
    .task { await speel() }
    .accessibilityElement()
    .accessibilityLabel(AchterkantUitleg.actieknop
      ? L("Voorbeeld: houd de Actieknop ingedrukt, typ je vraag en Melo antwoordt meteen.", "Example: press and hold the Action button, type your question and Melo answers right away.", "Beispiel: Aktionstaste gedrückt halten, Frage tippen, Melo antwortet sofort.")
      : L("Voorbeeld: tik twee keer op de achterkant, typ je vraag en Melo antwoordt meteen.", "Example: double-tap the back, type your question and Melo answers right away.", "Beispiel: zweimal auf die Rückseite tippen, Frage tippen, Melo antwortet sofort."))
  }

  // MARK: de iPhone

  private var telefoon: some View {
    ZStack(alignment: .top) {
      RoundedRectangle(cornerRadius: 44, style: .continuous)
        .fill(LinearGradient(colors: [blauw.opacity(0.22), Color(hex: 0x4FC3E8).opacity(0.14)], startPoint: .top, endPoint: .bottom))
        .overlay(RoundedRectangle(cornerRadius: 44, style: .continuous).strokeBorder(Color.primary.opacity(0.85), lineWidth: 7))
        .frame(width: 214, height: 300)
        .zIndex(-1)
      // Het venster van Melo, binnen het scherm (31 okt: "hij moet wel de melding niet buiten de telefoon laten gaan").
      if venster { kaart.padding(.top, 40).padding(.horizontal, 14).transition(Beweging.komt(.move(edge: .top).combined(with: .opacity))) }
      if !AchterkantUitleg.actieknop {
        // Zonder Actieknop: twee tikken op de achterkant, als twee kringen midden op het scherm.
        Circle().strokeBorder(blauw, lineWidth: 2.5).frame(width: 46, height: 46)
          .scaleEffect(ingedrukt ? 1.5 : 0.6).opacity(ingedrukt ? 0 : (venster ? 0 : 0.9))
          .padding(.top, 120)
      }
      // Het eiland boven het venster: het venster zakt erachter langs in beeld.
      Capsule().fill(Color.primary.opacity(0.9)).frame(width: 62, height: 18).padding(.top, 14)
    }
    .frame(width: 214, height: 300)
    .clipShape(RoundedRectangle(cornerRadius: 44, style: .continuous))
    // De Actieknop, links op de rand, boven de volumeknoppen.
    .overlay(alignment: .topLeading) {
      if AchterkantUitleg.actieknop {
        ZStack {
          Circle().fill(blauw.opacity(0.25)).frame(width: 34, height: 34).scaleEffect(ingedrukt ? 1.2 : 0.4).opacity(ingedrukt ? 1 : 0)
          Capsule().fill(ingedrukt ? blauw : Color.primary.opacity(0.85)).frame(width: 5, height: 24)
            .offset(x: ingedrukt ? 2.5 : 0)
        }
        .offset(x: -16, y: 78)
      }
    }
    .overlay(alignment: .topLeading) {
      VStack(spacing: 10) {
        Capsule().fill(Color.primary.opacity(0.85)).frame(width: 5, height: 34)
        Capsule().fill(Color.primary.opacity(0.85)).frame(width: 5, height: 34)
      }
      .offset(x: -1.5, y: 116)
    }
  }

  // MARK: het venster van Vraag Melo

  private var kaart: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 6) {
        MeloLogo(grootte: 16)
        Text(verbatim: "Melo").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
      }
      if beantwoord {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Image(systemName: v.icoon).font(.system(size: 12, weight: .semibold)).foregroundStyle(blauw)
          Text(verbatim: v.antwoord).font(.system(size: 13, weight: .medium)).fixedSize(horizontal: false, vertical: true)
        }
        .transition(.opacity)
        HStack(spacing: 6) {
          knopje(L("Nog een vraag", "Ask another", "Noch eine Frage"))
          knopje(L("Klaar", "Done", "Fertig"))
        }
        .transition(.opacity)
      } else {
        HStack(spacing: 0) {
          Text(verbatim: String(v.vraag.prefix(getypt))).font(.system(size: 13))
          Rectangle().fill(blauw).frame(width: 1.5, height: 15).opacity(venster ? 1 : 0)
          Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(Color.primary.opacity(0.07), in: Capsule())
      }
    }
    .padding(12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
  }

  private func knopje(_ t: String) -> some View {
    Text(verbatim: t).font(.system(size: 10.5, weight: .semibold)).lineLimit(1)
      .padding(.horizontal, 9).padding(.vertical, 5)
      .background(Color.primary.opacity(0.08), in: Capsule())
  }

  // MARK: de tijdlijn

  private func speel() async {
    if minderBeweging { getypt = v.vraag.count; venster = true; beantwoord = true; return }
    func wacht(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
    while !Task.isCancelled {
      await wacht(0.6)
      // Indrukken (of twee tikken op de achterkant).
      withAnimation(Beweging.snel) { ingedrukt = true }
      if !AchterkantUitleg.actieknop {
        await wacht(0.25); ingedrukt = false; await wacht(0.05)
        withAnimation(Beweging.snel) { ingedrukt = true }
      }
      await wacht(0.35)
      withAnimation(Beweging.groei) { venster = true }
      withAnimation(Beweging.snel) { ingedrukt = false }
      await wacht(0.45)
      // Typen: snel, zoals je echt typt.
      for i in 1...v.vraag.count { getypt = i; await wacht(0.045) }
      await wacht(0.45)
      withAnimation(Beweging.snel) { beantwoord = true }
      await wacht(2.6)
      withAnimation(Beweging.groei) { venster = false }
      await wacht(0.35)
      beantwoord = false; getypt = 0
      nummer = (nummer + 1) % voorbeelden.count
    }
  }
}
