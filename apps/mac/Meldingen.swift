// Links onder in de zijbalk (26 okt 2026, zoals ElevenLabs rechtsboven; "dit is ook goed om toe te voegen"): een bel met een
// blauwe stip als er iets op je wacht, en een rond profiel met je initiaal. De bel toont alleen wat er op deze Mac al is:
// taken die op jou wachten, voorstellen van Melo (kamelo.eu-versie) en wat Melo deed. Er gaat niets naar buiten.
import SwiftUI

/// De bel: stip als er iets op je wacht of als Melo iets deed sinds je laatst keek; klik opent de lijst.
struct BelKnop: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject private var taken = TakenLijst.gedeeld
#if MELO_WHATSAPP
  @ObservedObject private var voorstellen = Voorstellen.gedeeld
#endif
  /// Wanneer je de lijst het laatst opende (seconden sinds 1970).
  @AppStorage("belGezien") private var gezien: Double = 0
#if canImport(Sparkle)
  @ObservedObject private var updates = Updates.gedeeld
#endif
  @State private var open = false
  /// Zonder rand, als icoon in de kop van de zijbalk (5 nov, zoals Codex).
  var kaal = false
  var wachtend: [Taak] { taken.taken.filter { $0.stand == .wachtOpJou } }
#if MELO_WHATSAPP
  var openVoorstellen: [Voorstel] { voorstellen.lijst.filter(\.open) }
  var gedaan: [GedaanDoor] { Array(voorstellen.logboek.suffix(5).reversed()) }
#endif
  var stip: Bool {
#if canImport(Sparkle)
    if updates.klaar != nil { return true }
#endif
#if MELO_WHATSAPP
    if !openVoorstellen.isEmpty || voorstellen.logboek.contains(where: { $0.datum.timeIntervalSince1970 > gezien }) { return true }
#endif
    return !wachtend.isEmpty
  }
  var body: some View {
    Button { open.toggle(); gezien = Date().timeIntervalSince1970 } label: {
      Image(systemName: "bell").font(.system(size: 14))
        .frame(width: kaal ? 28 : 32, height: kaal ? 26 : 32)
        .background(kaal ? Color.clear : Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(kaal ? Color.clear : Color.primary.opacity(0.12)))
        .overlay(alignment: .topTrailing) {
          if stip { Circle().fill(Color(hex: 0x1A8CFF)).frame(width: 7, height: 7).offset(x: kaal ? -5 : 2, y: kaal ? 3 : -2) }
        }
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain).foregroundStyle(kaal ? Color.secondary : Color.primary)
    .help(L("Meldingen", "Notifications"))
    .popover(isPresented: $open, arrowEdge: kaal ? .bottom : .trailing) { lijst.frame(width: 340) }
#if DEBUG && MELO_WHATSAPP
    // -botsingBeeld (TakenProef): de bel open met de botsing, met -belVerwijder ook de vraag; voor de schermafbeeldingen.
    .task {
      guard CommandLine.arguments.contains("-botsingBeeld") else { return }
      for _ in 0..<50 where !openVoorstellen.contains(where: { $0.soort == .botsing }) { try? await Task.sleep(for: .milliseconds(200)) }
      try? await Task.sleep(for: .seconds(1)); open = true
      // Alleen het voorstel van de proef zelf (TakenProef.beeldID), nooit "de eerste botsing" uit de lijst.
      guard CommandLine.arguments.contains("-belVerwijder"), let id = TakenProef.beeldID else { return }
      try? await Task.sleep(for: .seconds(1.5)); open = false
      await voorstellen.vraagEnVerwijder(id, melding: false)
    }
#endif
  }

  @ViewBuilder var lijst: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(L("Meldingen", "Notifications")).font(.system(size: 15, weight: .semibold)).padding(.bottom, 8)
#if canImport(Sparkle)
      if let v = updates.klaar {
        HStack(spacing: 10) {
          Image(systemName: "arrow.down.circle.fill").foregroundStyle(Color(hex: 0x1A8CFF)).frame(width: 18)
          VStack(alignment: .leading, spacing: 2) {
            Text(L("Nieuwe versie van Melo", "New version of Melo")).font(.system(size: 13))
            Text(v).font(.system(size: 12)).foregroundStyle(.secondary)
          }
          Spacer(minLength: 8)
          Button(L("Opnieuw starten", "Restart")) { updates.installeer() }.buttonStyle(RandKnop())
        }
        .padding(.vertical, 10)
        Divider()
      }
#endif
#if MELO_WHATSAPP
      ForEach(openVoorstellen) { v in
        VStack(alignment: .leading, spacing: 8) {
          Text(v.tekst).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true)
          HStack(spacing: 8) {
            Button(L("Niet doen", "Don’t")) { Task { _ = await voorstellen.reageer("melo:nee:\(v.id)", vanKnop: true) } }.buttonStyle(RandKnop())
            // 10 nov: bij een botsing ook verwijderen, niet alleen verzetten. Eerst de vraag (Voorstellen.vraagEnVerwijder).
            if v.soort == .botsing {
              Button(L("Verwijder", "Delete"), role: .destructive) {
                open = false
                Task { await voorstellen.vraagEnVerwijder(v.id, melding: false) }
              }.buttonStyle(RandKnop())
            }
            Button(L("Ja", "Yes")) { Task { _ = await voorstellen.reageer("melo:ja:\(v.id)", vanKnop: true) } }.buttonStyle(RandKnop())
          }
        }
        .padding(.vertical, 10)
        Divider()
      }
#endif
      ForEach(wachtend) { t in
        Button { melo.keuze = .taken; open = false } label: {
          HStack(spacing: 10) {
            Image(systemName: "checklist").foregroundStyle(Color(hex: 0xF2814F)).frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
              Text(t.titel).font(.system(size: 13)).lineLimit(2)
              Text(L("Wacht op jou", "Waiting for you")).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
          }
          .padding(.vertical, 10).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        Divider()
      }
#if MELO_WHATSAPP
      if !gedaan.isEmpty {
        Text(L("Wat Melo deed", "What Melo did")).font(.system(size: 12)).foregroundStyle(.secondary).padding(.top, 12).padding(.bottom, 4)
        ForEach(gedaan) { g in
          HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(g.tekst).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(g.datum, format: .relative(presentation: .named)).font(.system(size: 11)).foregroundStyle(.tertiary)
          }
          .padding(.vertical, 5)
        }
      }
      if openVoorstellen.isEmpty && wachtend.isEmpty && gedaan.isEmpty && !updateKlaar { leeg }
#else
      if wachtend.isEmpty && !updateKlaar { leeg }
#endif
    }
    .padding(16)

  }
  var updateKlaar: Bool {
#if canImport(Sparkle)
    updates.klaar != nil
#else
    false
#endif
  }
  var leeg: some View {
    Text(L("Niets nieuws. Als er iets op je wacht, zie je het hier.", "Nothing new. When something needs you, it shows up here."))
      .font(.system(size: 13)).foregroundStyle(.secondary).padding(.vertical, 6)
  }
}

/// Rond profiel met je initiaal (uit Over jou) in het blauwe verloop. De ring: vol kameleonverloop met Melo Pro, anders dun
/// grijs. Klik: Over jou, Instellingen, Upgrade.
struct ProfielKnop: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject var geheugen: Geheugen
#if MELO_WHATSAPP
  @ObservedObject private var wa = WhatsAppMac.gedeeld
  var pro: Bool { wa.pro }
#else
  var pro: Bool { false }
#endif
  var initiaal: String { geheugen.profiel.naam.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "" }
  var body: some View {
    // Eén klik: meteen naar Instellingen (5 nov: "als ik hierop klik … dan moet ie gwn meteen naar instellingen gaan").
    // Over jou en Upgrade staan daar ook, en Over jou heeft een eigen knop in de kolom.
    Button { melo.keuze = .instellingen } label: {
      ZStack {
        Circle().fill(LinearGradient(colors: [Color(hex: 0x1559D6), Color(hex: 0x1A8CFF), Color(hex: 0x4FC3E8)], startPoint: .bottomLeading, endPoint: .topTrailing))
          .frame(width: 26, height: 26)
        if initiaal.isEmpty { Image(systemName: "person.fill").font(.system(size: 12)).foregroundStyle(.white) }
        else { Text(initiaal).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white) }
        Circle().strokeBorder(pro ? AnyShapeStyle(AngularGradient(colors: KameloKleur.kameleon + [KameloKleur.kameleon[0]], center: .center))
                                  : AnyShapeStyle(Color.primary.opacity(0.15)), lineWidth: pro ? 2 : 1)
          .frame(width: 32, height: 32)
      }
      .frame(width: 34, height: 34).contentShape(Circle())
    }
    .buttonStyle(.plain).fixedSize()
    .help(L("Instellingen", "Settings")).accessibilityLabel(L("Instellingen", "Settings"))
  }
}
