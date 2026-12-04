// Melo stelt voor: een rustige lijst op het startscherm (StartScherm in StartWidgets.swift) en kaartjes op de eerste start
// (15 nov 2026, mockup https://claude.ai/artifact/JU5w1CaiZQKyjTjtveFUEZ; 13:47 de maker: kaarten "heeeel vol" -> lijst).
// De regels staan in TaakIdeeen.swift; hier wat de app ziet en het scherm. Een tik start nooit iets vanzelf: een taak opent
// IdeeBlad (Wanneer, Waar, Zet aan, Eerst één keer proberen), een vraag gaat naar het gesprek, regen vraagt eerst om meldingen.
// Wegdoen: lang drukken, "Niet voor mij". Ruimte: alleen Ruimte.* (4/8/16/32/48).
import SwiftUI
import EventKit

@MainActor final class MeloSteltLader: ObservableObject {
  static let gedeeld = MeloSteltLader()
  @Published private(set) var ideeen: [TaakIdee] = []

  func laad(max: Int = 3, nu: Date = Date()) async {
    var s = TaakIdeeen.Stand(nu: nu)
    s.agenda = ToestelConnector.agenda.stand == .aan
    s.regenAan = ProactiefInstelling.regenAan
    if s.agenda {
      let k = Calendar.current
      let morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu))!
      let eind = k.date(byAdding: .day, value: 1, to: morgen)!
      s.afsprakenMorgen = Proactief.afspraken(van: morgen, tot: eind).map {
        .init(titel: $0.title ?? "", begin: $0.startDate, eind: $0.endDate, heleDag: $0.isAllDay)
      }
    }
    // Gevoelige feiten (OverJouBron.swift) gaan alleen mee als de vraag erover gaat: hier dus nooit.
    s.feiten = Geheugen.gedeeld.profiel.feiten.filter { $0.gevoelig == nil }.map { ($0.tekst, $0.datum) }
    s.pakketten = Pakketten.gedeeld.lijst.map { $0.naam ?? $0.vervoerder.naam }
    var lopend = Set(TakenLijst.gedeeld.taken.compactMap(\.keuze))
    if UserDefaults.standard.bool(forKey: ProactiefInstelling.dagstart) { lopend.insert("dag") }
    s.lopend = lopend
    s.weg = TaakIdeeen.weg
    let nieuw = TaakIdeeen.kies(s, max: max)
    if nieuw != ideeen { withAnimation(Beweging.groei) { ideeen = nieuw } }
  }

  func wegDoen(_ i: TaakIdee) {
    TaakIdeeen.weg.insert(i.id)
    withAnimation(Beweging.groei) { ideeen.removeAll { $0.id == i.id } }
  }

  /// De taak die bij een idee hoort, met de vaste tijden uit NieuweAutomatisering.keuzes.
  static func taak(_ keuze: String, eenmalig: Bool = false) -> Taak? {
    var t: Taak
    switch keuze {
    case "dag":
      t = Taak(doel: "", titel: L("Je dag", "Your day", "Dein Tag"), soort: .overzicht, herhaling: .dagelijks, uur: 7, minuut: 30, weekdag: 1)
    case "morgen":
      t = Taak(doel: "", titel: L("Klaar voor morgen", "Ready for tomorrow", "Bereit für morgen"), soort: .overzicht, herhaling: .dagelijks, uur: 21, minuut: 0, weekdag: 1)
      t.vanaf = 1
    case "week":
      t = Taak(doel: "", titel: L("Je week vooruit", "Your week ahead", "Deine Woche voraus"), soort: .terugblik, herhaling: .wekelijks, uur: 19, minuut: 0, weekdag: 1)
      t.vanaf = 1; t.dagen = 7
    case "sport":
      t = Taak(doel: "", titel: L("Sporten inplannen", "Scheduling workouts", "Sport einplanen"), soort: .inplannen, herhaling: .wekelijks, uur: 18, minuut: 0, weekdag: 1)
      t.activiteit = L("Sporten", "Workout", "Sport"); t.aantal = 2; t.minuten = 60; t.vanaf = 1; t.dagen = 7
    case "eten":
      t = Taak(doel: "", titel: L("Recept voor vanavond", "Recipe for tonight", "Rezept für heute Abend"), soort: .vraag, herhaling: .dagelijks, uur: 16, minuut: 30, weekdag: 1)
      t.vraag = L("Geef me één recept voor vanavond, met de ingrediënten en de stappen", "Give me one recipe for tonight, with the ingredients and the steps", "Gib mir ein Rezept für heute Abend, mit den Zutaten und den Schritten")
    default: return nil
    }
    if eenmalig { t.herhaling = .eenmalig; t.vanaf = keuze == "morgen" || keuze == "week" || keuze == "sport" ? 1 : 0 }
    t.keuze = keuze
    t.doel = t.vraag.isEmpty ? t.titel + " · " + Taken.wanneer(t) : t.vraag
    t.volgende = Taken.volgende(t, na: Date())
    return t
  }
}

/// Het blok "Melo stelt voor". `vraag` stuurt een vraag naar het gesprek. `raster`: de eerste start (kaartjes, twee kolommen).
struct MeloStelt: View {
  let vraag: (String) -> Void
  var max = 3
  var raster = false
  @ObservedObject private var lader = MeloSteltLader.gedeeld
  @State private var blad: TaakIdee?

  var body: some View {
    let lijst = Array(lader.ideeen.prefix(max))
    Group {
      if !lijst.isEmpty {
        if raster {
          LazyVGrid(columns: [GridItem(.flexible(), spacing: Ruimte.groep), GridItem(.flexible(), spacing: Ruimte.groep)], spacing: Ruimte.groep) {
            ForEach(lijst) { i in IdeeTegelKaart(idee: i) { kies(i) } }
          }
        } else {
          VStack(alignment: .leading, spacing: Ruimte.bij) {
            HStack(spacing: Ruimte.tegen) {
              MeloOrb(stand: .rust, grootte: 14)
              Text(L("Melo stelt voor", "Melo suggests", "Melo schlägt vor"))
                .font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, Ruimte.tegen)
            VStack(spacing: 0) {
              ForEach(Array(lijst.enumerated()), id: \.element.id) { n, i in
                if n > 0 { Divider().padding(.leading, Ruimte.groep + 32 + Ruimte.groep) }
                IdeeRij(idee: i) { kies(i) }
                  .contextMenu {
                    Button(L("Niet voor mij", "Not for me", "Nichts für mich"), systemImage: "hand.thumbsdown") { lader.wegDoen(i) }
                  }
                  .accessibilityAction(named: L("Niet voor mij", "Not for me", "Nichts für mich")) { lader.wegDoen(i) }
              }
            }
            .background(StartKleur.kaart, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(StartKleur.lijn, lineWidth: 0.5))
          }
        }
      }
    }
    .task { await lader.laad(max: max) }
    .sheet(item: $blad) { i in
      IdeeBlad(idee: i) { blad = nil; Task { await lader.laad(max: max) } }
        .presentationDetents([.height(440)]).presentationDragIndicator(.visible)
    }
  }

  private func kies(_ i: TaakIdee) {
    switch i.actie {
    case .taak: blad = i
    case .vraag(let v): vraag(v)
    case .regen:
      Task {
        UserDefaults.standard.set(true, forKey: ProactiefInstelling.regen)
        await RegenWacht.zetAan()
        await lader.laad(max: max)
      }
    }
  }
}

private struct BronTegel: View {
  let bron: TaakIdee.Bron
  var grootte: CGFloat = 32
  var body: some View {
    Image(systemName: Self.icoon(bron)).font(.system(size: grootte * 0.5, weight: .semibold)).foregroundStyle(.white)
      .frame(width: grootte, height: grootte)
      .background(Color(hex: Self.kleur(bron)), in: RoundedRectangle(cornerRadius: grootte * 0.28, style: .continuous))
      .accessibilityHidden(true)
  }
  static func icoon(_ b: TaakIdee.Bron) -> String {
    switch b { case .agenda: "calendar"; case .herinneringen: "checklist"; case .weer: "cloud.rain.fill"; case .pakketten: "shippingbox.fill"; case .overJou: "person.fill" }
  }
  static func kleur(_ b: TaakIdee.Bron) -> UInt32 {
    switch b { case .agenda: 0xF04438; case .herinneringen: 0xFF9500; case .weer: 0x3B9BF5; case .pakketten: 0xFF9500; case .overJou: 0x13B3A5 }
  }
}

private struct StelRegel: View {
  let idee: TaakIdee
  var body: some View {
    HStack(spacing: Ruimte.tegen) {
      if idee.herhaalt { Image(systemName: "repeat").font(.system(size: meeschalend(15), weight: .semibold)) }
      Text(idee.regel).lineLimit(1)
    }
    .font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
  }
}

/// Eén rij op het startscherm: tegel, korte titel, één regel.
private struct IdeeRij: View {
  let idee: TaakIdee
  let kies: () -> Void
  var body: some View {
    Button(action: kies) {
      HStack(spacing: Ruimte.groep) {
        BronTegel(bron: idee.bron)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(idee.titel).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
          StelRegel(idee: idee)
        }
        Spacer(minLength: 0)
      }
      .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.bij)
      .frame(minHeight: 60)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }
}

/// Eerste start: kaartjes in twee kolommen (mockup "eerste start": "dit is top").
private struct IdeeTegelKaart: View {
  let idee: TaakIdee
  let kies: () -> Void
  var body: some View {
    Button(action: kies) {
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        BronTegel(bron: idee.bron, grootte: 20)
        Text(idee.titel).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.primary)
          .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 0)
        StelRegel(idee: idee)
      }
      .padding(Ruimte.groep)
      .frame(maxWidth: .infinity, minHeight: 140, alignment: .topLeading)
      .background(StartKleur.kaart, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
      .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    .buttonStyle(.plain)
  }
}

/// Na een tik op een taak: kort en rustig (de maker 13:47 "maak dit design ook beter"). Wanneer opent NieuweAutomatisering om
/// het te wijzigen; Zet aan zet de taak met de vaste tijd aan; Eerst één keer proberen doet hem nu één keer.
private struct IdeeBlad: View {
  let idee: TaakIdee
  let klaar: () -> Void
  @State private var wijzig = false
  @State private var bezig = false

  private var keuze: String { if case .taak(let k) = idee.actie { k } else { "" } }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: Ruimte.groep) {
        BronTegel(bron: idee.bron, grootte: 44)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(idee.titel).font(.system(size: meeschalend(20), weight: .bold)).tracking(-0.3)
          if !idee.wat.isEmpty { Text(idee.wat).font(.system(size: meeschalend(15))).foregroundStyle(.secondary) }
        }
      }
      .padding(.top, Ruimte.sectie)

      VStack(spacing: 0) {
        Button { wijzig = true } label: {
          HStack(spacing: Ruimte.bij) {
            Text(L("Wanneer", "When", "Wann")).foregroundStyle(.primary)
            Spacer()
            Text(MeloSteltLader.taak(keuze).map(Taken.wanneer) ?? "").foregroundStyle(.secondary)
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(.tertiary)
          }
          .font(.system(size: meeschalend(17))).padding(.horizontal, Ruimte.groep).frame(minHeight: 52).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        Divider().padding(.leading, Ruimte.groep)
        HStack(spacing: Ruimte.bij) {
          Text(L("Waar", "Where", "Wo"))
          Spacer()
          Text(L("Melding", "Notification", "Mitteilung")).foregroundStyle(.secondary)
        }
        .font(.system(size: meeschalend(17))).padding(.horizontal, Ruimte.groep).frame(minHeight: 52)
      }
      .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
      .padding(.top, Ruimte.sectie)

      Spacer(minLength: Ruimte.los)

      VStack(spacing: Ruimte.bij) {
        Button { zetAan(eenmalig: false) } label: {
          Text(L("Zet aan", "Turn on", "Einschalten")).font(.system(size: meeschalend(17), weight: .semibold))
            .frame(maxWidth: .infinity).frame(height: 52)
        }
        .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
        Button { zetAan(eenmalig: true) } label: {
          Text(L("Eerst één keer proberen", "Try it once first", "Erst einmal ausprobieren")).font(.system(size: meeschalend(17), weight: .medium))
            .frame(maxWidth: .infinity).frame(height: 44)
        }
        .buttonStyle(.plain).foregroundStyle(Color.accentColor)
      }
      .disabled(bezig)
    }
    .padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.groep)
    .background(Color(.systemGroupedBackground))
    .sheet(isPresented: $wijzig) {
      NieuweAutomatisering(begin: keuze) { wijzig = false; klaar() }
        .presentationDetents([.large]).presentationDragIndicator(.visible)
    }
  }

  private func zetAan(eenmalig: Bool) {
    guard let t = MeloSteltLader.taak(keuze, eenmalig: eenmalig) else { return }
    bezig = true
    Task { await TakenLijst.gedeeld.voegToe(t); klaar() }
  }
}
