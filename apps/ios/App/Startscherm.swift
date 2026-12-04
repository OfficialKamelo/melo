// Het lege gesprek op de iPhone (26 okt 2026, zoals Melo voor Mac: werkmappen/melo-mac-yourai, Startscherm.swift; de maker wees
// op ElevenLabs: lichte start met één vraag, een ronde invoerbalk met een bol, recente gesprekken, suggesties, en rechtsboven
// een bel en je profiel). Elk onderdeel start iets: een tik op een kaart vult de invoer en verstuurt niets.
import SwiftUI
import TipKit

/// Een glanzende bol in het blauwe verloop van Kamelo, vooraan in de ronde invoer. Draait langzaam terwijl Melo denkt;
/// stil bij "minder beweging".
struct MeloBol: View {
  var grootte: CGFloat = 30
  var bezig = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  var body: some View {
    TimelineView(.animation(paused: !bezig || minderBeweging)) { t in
      let hoek = bezig && !minderBeweging ? t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6 * 360 : 210
      ZStack {
        Circle().fill(AngularGradient(colors: [Color(hex: 0x1559D6), Color(hex: 0x1A8CFF), Color(hex: 0x4FC3E8), Color(hex: 0x13B3A5), Color(hex: 0x1A8CFF), Color(hex: 0x1559D6)], center: .center, angle: .degrees(hoek)))
          .blur(radius: grootte * 0.12)
        Circle().fill(RadialGradient(colors: [.white.opacity(0.7), .white.opacity(0)], center: UnitPoint(x: 0.32, y: 0.26), startRadius: 0, endRadius: grootte * 0.36))
        Circle().fill(RadialGradient(colors: [.clear, Color(hex: 0x1559D6).opacity(0.35)], center: .center, startRadius: grootte * 0.28, endRadius: grootte * 0.56))
      }
      .frame(width: grootte, height: grootte).clipShape(Circle())
      .shadow(color: Color(hex: 0x1A8CFF).opacity(0.25), radius: 3, y: 1)
    }
    .accessibilityHidden(true)
  }
}

/// In een leeg gesprek: één vraag, groot en rustig, in het midden (29 okt, zoals ChatGPT).
struct Begroeting: View {
  let naam: String
  var body: some View {
    Text(Self.vraag(naam)).font(.system(size: meeschalend(28), weight: .medium)).tracking(-0.4)
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity)
      .accessibilityAddTraits(.isHeader)
  }
  static func vraag(_ naam: String) -> String {
    let voornaam = naam.split(separator: " ").first.map(String.init) ?? ""
    // Simpel voor iedereen (20 nov, mockup "Beginscherm"): korte vraag, zoals de onboarding.
    return voornaam.isEmpty ? L("Wat zal ik doen?", "What shall I do?", "Was soll ich tun?")
                            : L("Wat zal ik doen, \(voornaam)?", "What shall I do, \(voornaam)?", "Was soll ich tun, \(voornaam)?")
  }
}

/// Een gekleurd tegeltje met een icoon, de kleur vast per map of gesprek (KameloKleur).
struct Tegel: View {
  let id: UUID
  let icoon: String
  var grootte: CGFloat = 36
  var body: some View {
    let kleur = KameloKleur.voor(id)
    Image(systemName: icoon).font(.system(size: grootte * 0.4)).foregroundStyle(kleur)
      .frame(width: grootte, height: grootte)
      .background(kleur.opacity(0.13), in: RoundedRectangle(cornerRadius: grootte * 0.27, style: .continuous))
      .accessibilityHidden(true)
  }
}

/// Vier knopjes met wat Melo echt kan (29 okt, zoals ChatGPT: kort, één regel, geen kaarten). `kies` vult de invoer en
/// verstuurt niets; `bestand` opent de bestandskiezer (brief of rekening). Op de iPhone een rij die je opzij schuift, boven
/// de balk; op de iPad naast elkaar onder de balk.
struct Suggesties: View {
  let kies: (String) -> Void
  /// Meteen versturen (Plan mijn week, 31 okt: eerst moest je nog op versturen tikken).
  var stuur: ((String) -> Void)? = nil
  let bestand: () -> Void
  var schuif = false
  var body: some View {
    // Simpel voor iedereen (20 nov: "een vrouwtje van 80 en een kind van 5 moeten het snappen"): drie grote knoppen
    // onder elkaar, alles in beeld. Eerst schoof een rij opzij en was de derde knop maar half te zien.
    VStack(spacing: Ruimte.bij) { knopjes }
      .frame(maxWidth: schuif ? .infinity : 480)
      .padding(.horizontal, schuif ? Ruimte.groep : 0)
      .frame(maxWidth: .infinity)
  }

  @ViewBuilder private var knopjes: some View {
    // 23 nov (bord "Startscherm"): mail, week en brief; wit met een dunne rand en een zwart icoon.
    StartKnop(icoon: "envelope", titel: MailActies.ruimOpTitel) { if let stuur { stuur(MailActies.ruimOpTitel) } else { kies(MailActies.ruimOpTitel) } }.binnenkomen(2)
    StartKnop(icoon: "calendar", titel: Plannen.weekTitel) { if let stuur { stuur(Plannen.weekTitel) } else { kies(Plannen.weekTitel) } }.binnenkomen(3)
    StartKnop(icoon: "doc.text", titel: L("Lees een brief", "Read a letter", "Lies einen Brief")) {
      kies(L("Wat moet ik met deze brief, en vóór wanneer?", "What do I need to do with this letter, and by when?", "Was muss ich mit diesem Brief tun, und bis wann?")); bestand()
    }.binnenkomen(4)
  }
}

/// Het startscherm komt rustig binnen (28 okt: "zorg dat die suggesties etc ook mooier inladen"): elk onderdeel
/// schuift 10 pt omhoog en wordt zichtbaar, 40 ms na het vorige. Bij "minder beweging": alleen zichtbaar worden.
private struct Binnenkomen: ViewModifier {
  let stap: Int
  @State private var er = false
  @Environment(\.accessibilityReduceMotion) private var minderBeweging
  func body(content: Content) -> some View {
    content
      .opacity(er ? 1 : 0)
      .offset(y: er || minderBeweging ? 0 : 10)
      .onAppear {
        withAnimation(Beweging.groei.delay(Double(stap) * 0.04)) { er = true }
      }
  }
}

extension View {
  func binnenkomen(_ stap: Int) -> some View { modifier(Binnenkomen(stap: stap)) }
  /// iPad (29 okt): de inhoud niet breder dan prettig leest, in het midden. Op de iPhone is het scherm smaller, dan verandert er niets.
  func leesbreed(_ breed: CGFloat = 720) -> some View { frame(maxWidth: breed).frame(maxWidth: .infinity) }
}

// MARK: bovenin: de bel en je profiel

/// De bel rechtsboven: een blauwe stip als er iets op je wacht (een taak die op jouw ja wacht) of als Melo iets deed sinds
/// je laatst keek. Een tik toont een kort menu; alles staat in Taken.
struct Bel: View {
  @ObservedObject var taken = TakenLijst.gedeeld
  /// Wanneer je Taken laatst opende (Chat zet het).
  @AppStorage("belGezien") private var gezien = Date.distantPast.timeIntervalSinceReferenceDate
  let open: (UUID?) -> Void

  private var wacht: [Taak] { taken.taken.filter { $0.stand == .wachtOpJou } }
  /// Taken die Melo deed sinds je laatst keek, nieuwste eerst. De eerste logregel ("Taak aangenomen") deed je zelf.
  private var gedaan: [(taak: Taak, tijd: Date)] {
    taken.taken.compactMap { t in t.log.dropFirst().last(where: { $0.soort == .gedaan }).map { (t, $0.tijd) } }
      .filter { $0.tijd.timeIntervalSinceReferenceDate > gezien }.sorted { $0.tijd > $1.tijd }
  }
  var stip: Bool { Self.stip(taken.taken, gezien: Date(timeIntervalSinceReferenceDate: gezien)) }

  /// Of de stip aan moet: iets wacht op jou, of Melo deed iets na `gezien`.
  nonisolated static func stip(_ t: [Taak], gezien: Date) -> Bool {
    t.contains { $0.stand == .wachtOpJou } || t.contains { $0.log.dropFirst().contains { $0.soort == .gedaan && $0.tijd > gezien } }
  }

  var body: some View {
    Menu {
      if !wacht.isEmpty {
        Section(L("Wacht op jou", "Waiting for you", "Wartet auf dich")) {
          ForEach(wacht) { t in Button { open(t.id) } label: { Label(t.titel, systemImage: "hand.raised") } }
        }
      }
      if !gedaan.isEmpty {
        Section(L("Wat Melo deed", "What Melo did", "Was Melo getan hat")) {
          ForEach(gedaan.prefix(3), id: \.taak.id) { g in Button { open(g.taak.id) } label: { Label(g.taak.titel, systemImage: "checkmark.circle") } }
        }
      }
      if wacht.isEmpty && gedaan.isEmpty {
        Text(L("Er wacht niets op je", "Nothing is waiting for you", "Nichts wartet auf dich"))
      }
      Button { open(nil) } label: { Label(L("Alle taken", "All tasks", "Alle Aufgaben"), systemImage: "checklist") }
    } label: {
      // Zoals op de Mac (Meldingen.swift, BelKnop): een wit vakje met een dunne rand, de stip rechtsboven.
      Image(systemName: "bell").font(.system(size: meeschalend(16), weight: .regular)).foregroundStyle(.primary)
        .frame(width: 34, height: 34)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
        .overlay(alignment: .topTrailing) {
          if stip { Circle().fill(Color(hex: 0x1A8CFF)).frame(width: 9, height: 9).overlay(Circle().strokeBorder(Color(.systemBackground), lineWidth: 1.5)).offset(x: 2, y: -2) }
        }
        .frame(width: 40, height: 40)
    }
    .tint(.primary)   // zwart zoals de andere knoppen, niet het blauw van iOS
    .accessibilityLabel(stip ? L("Meldingen, er wacht iets op je", "Notifications, something is waiting", "Mitteilungen, etwas wartet auf dich") : L("Meldingen", "Notifications", "Mitteilungen"))
    .accessibilityIdentifier("bel")
  }
}

/// Je profiel rechtsboven: een rondje met je initiaal en een ring (het hele kameleonverloop met Plus, anders dun grijs).
/// Een tik: Instellingen en (Over jou staat alleen in Instellingen, 11 nov) (als Plus te koop is) Upgrade. Kopen gaat alleen via de App Store (PlusScherm).
struct ProfielKnop: View {
  @ObservedObject var geheugen = Geheugen.gedeeld
  @ObservedObject var plus = Plus.gedeeld
  let overJou: () -> Void, instellingen: () -> Void, upgrade: () -> Void

  var body: some View {
    Menu {
      Button(action: instellingen) { Label(L("Instellingen", "Settings", "Einstellungen"), systemImage: "gearshape") }
      if Plus.teKoop && !plus.actief {
        Button(action: upgrade) { Label("Upgrade", systemImage: "sparkles") }
      }
    } label: {
      ProfielRondje(naam: geheugen.profiel.naam, pro: plus.actief)
    }
    .tint(.primary)
    .accessibilityLabel(L("Profiel", "Profile", "Profil")).accessibilityIdentifier("profiel")
  }
}

/// Zoals op de Mac (Meldingen.swift, ProfielKnop): je initiaal wit op het blauwe verloop van Kamelo; de ring eromheen.
struct ProfielRondje: View {
  let naam: String
  let pro: Bool
  var grootte: CGFloat = 30
  var body: some View {
    let letter = naam.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() }
    ZStack {
      Circle().fill(LinearGradient(colors: Array(KameloKleur.blauw.prefix(3)), startPoint: .bottomLeading, endPoint: .topTrailing))
        .frame(width: grootte, height: grootte)
      if let letter { Text(letter).font(.system(size: grootte * 0.45, weight: .semibold)).foregroundStyle(.white) }
      else { Image(systemName: "person.fill").font(.system(size: grootte * 0.42)).foregroundStyle(.white) }
      Circle().strokeBorder(pro ? AnyShapeStyle(KameloKleur.ring) : AnyShapeStyle(Color.primary.opacity(0.15)), lineWidth: pro ? 2.5 : 1)
        .frame(width: grootte + 7, height: grootte + 7)
    }
    .frame(width: 40, height: 40)
  }
}
