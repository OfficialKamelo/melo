// Het menu op de iPhone (2 nov 2026: "dit is hoe die sidebar eruit moet zien", screenshot van ChatGPT, "maar dan
// voor melo"). Achter ☰ schuift de chat naar rechts en ligt het menu eronder: bovenaan Melo en zoeken, dan de onderdelen
// met een icoon (Connectors op de plek van Plug-ins), een lijn, je laatste gesprekken en "Alles bekijken…", onderaan de
// blauwe knop Chat en Instellingen. Alles bekijken, zoeken en Mappen openen de volledige lijst (Gesprekken.swift).
// De iPad houdt de zijbalk (Zijbalk.swift).
import SwiftUI
import TipKit

struct MeloMenu: View {
  @ObservedObject private var bewaard = Bewaard.gedeeld
  /// Het gesprek dat open is (vet); nil bij een leeg gesprek.
  let huidig: UUID?
  /// Iets wacht op je bij Taken (de stip van de bel).
  var stip = false
  /// Het menu is open (☰): pas dan de Over jou-tip, anders kwam hij onder de chat te staan.
  var zichtbaar = false
  /// Je naam, voor de rij onderaan (29 nov, canvas v109).
  var naam = ""
  let open: (BewaardGesprek) -> Void
  let nieuw: () -> Void
  let alles: () -> Void
  let artefacten: () -> Void
  let connectors: () -> Void
  let taken: () -> Void
  let overJou: () -> Void
  let instellingen: () -> Void
  /// Groeien (15 nov, App/Groei.swift): zoeken, Mappen en Alles bekijken openen dezelfde lijst; zo weet de chat uit welke
  /// knop hij groeit.
  var van: ((String) -> Void)? = nil
  /// Net verwijderd: de toast met Zet terug (5 s).
  @State private var verwijderd: (UUID, String)?

  // 29 nov (canvas v109, bord 9 · Menu): bovenaan zoeken, dan Chat, Goedkeuren, Gepland, Geheugen en Koppelingen, daarna je
  // threads als één regel per stuk, en onderaan je profiel met het tandwiel. Zwart en wit, geen blauw.
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Button { van?("gesprekken"); alles() } label: {
        HStack(spacing: 8) {
          Image(systemName: "magnifyingglass").font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.secondary)
          Text(L("Zoek", "Search", "Suchen")).font(.system(size: meeschalend(17))).foregroundStyle(.secondary)
          Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).frame(height: 44)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(.secondarySystemFill)))
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .groeiBron("gesprekken", hoek: 12)
      .accessibilityLabel(L("Zoek in gesprekken", "Search chats", "Gespräche durchsuchen"))
      .padding(.horizontal, 4).padding(.bottom, 16)

      ScrollView {
        VStack(alignment: .leading, spacing: 2) {
          MenuRij(icoon: "bubble.left", titel: "Chat", aan: huidig == nil, doe: nieuw)
            .accessibilityLabel(L("Nieuwe chat", "New chat", "Neuer Chat"))
          MenuRij(icoon: "checkmark.circle", titel: L("Goedkeuren", "Approve", "Freigeben"), teller: stip, doe: taken)
            .groeiBron("taken", hoek: 12)
            .functieTip(.taken, aan: zichtbaar)
#if MELO_ZOEKEN
          // 3 dec ("hier gwn de news tab zetten onder goedkeuren"): Je nieuws in het menu, zoals Instellingen › Je nieuws.
          MenuRij(icoon: "newspaper", titel: L("Nieuws", "News", "Nachrichten"), doe: { NieuwsOpener.gedeeld.open = true })
            .accessibilityIdentifier("menuNieuws")
#endif
          MenuRij(icoon: "clock", titel: L("Gepland", "Scheduled", "Geplant"), doe: taken)
          // Canvas v166: Chat, Goedkeuren, Nieuws (3 dec), Gepland en Threads; Koppelingen en Geheugen staan in Instellingen.

          let recent = Array(bewaard.lijst.filter { !$0.regels.isEmpty }.sorted { $0.datum > $1.datum }.prefix(8))
          if !recent.isEmpty {
            Text(L("Je chats", "Your chats", "Deine Chats")).font(.system(size: meeschalend(13))).foregroundStyle(.secondary)
              .padding(.horizontal, Spacing.m16).padding(.top, Spacing.xl32).padding(.bottom, Spacing.s8)
            // 2 dec ("doe daar die afbeeldingen weg en zet gwn de threads onder elkaar"): een gewone lijst, titel en wanneer.
            VStack(alignment: .leading, spacing: 2) {
              ForEach(recent) { g in
                Button { open(g) } label: {
                  HStack(alignment: .firstTextBaseline, spacing: Spacing.s8) {
                    Text(g.titel).font(.system(size: meeschalend(17), weight: g.id == huidig ? .semibold : .regular)).lineLimit(1)
                    Spacer(minLength: Spacing.s8)
                    Text(Self.wanneer(g.datum)).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).fixedSize()
                  }
                  .padding(.horizontal, Spacing.m16).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                  .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(g.id == huidig ? Color.primary.opacity(0.06) : .clear))
                  .foregroundStyle(.primary).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                // 29 nov: verwijderen met lang drukken; het gaat 30 dagen naar Archief, met Zet terug.
                .contextMenu {
                  Button(role: .destructive) { weg(g) } label: { Label(L("Verwijder", "Delete", "Löschen"), systemImage: "trash") }
                }
              }
            }
            .padding(.horizontal, Spacing.xs4)
            if bewaard.lijst.count > recent.count {
              Button { van?("gesprekken.alle"); alles() } label: {
                Text(L("Alles bekijken…", "View all…", "Alle anzeigen…")).font(.system(size: meeschalend(17)))
                  .foregroundStyle(.secondary).padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .groeiBron("gesprekken.alle", hoek: 12)
            }
          }
        }
        .padding(.bottom, 16)
      }
      .scrollIndicators(.never)

      Divider()
      // Canvas v182: je profiel onderaan, foto + naam + tandwiel (1 dec).
      StrakProfielRij(naam: naam, open: instellingen)
        .groeiBron("instellingen", hoek: 12)
    }
    .padding(.horizontal, 12)
    .overlay(alignment: .bottom) {
      if let v = verwijderd {
        HStack(spacing: 12) {
          Text(L("\(v.1) staat in Archief", "\(v.1) is in Archive", "\(v.1) ist im Archiv")).font(.system(size: meeschalend(15))).lineLimit(1)
          Spacer(minLength: 0)
          Button(L("Zet terug", "Undo", "Zurück")) { withAnimation(Beweging.uit(0.25)) { bewaard.zetTerug(v.0); verwijderd = nil } }
            .font(.system(size: meeschalend(15), weight: .semibold))
        }
        .foregroundStyle(.white).padding(.horizontal, 16).frame(height: 48)
        .background(Capsule().fill(Color.black.opacity(0.88)))
        .padding(.horizontal, 12).padding(.bottom, 72)
        .transition(Beweging.komt(.opacity.combined(with: .offset(y: 8))))
      }
    }
  }

  private func weg(_ g: BewaardGesprek) {
    withAnimation(Beweging.uit(0.25)) { bewaard.archiveer(g.id); verwijderd = (g.id, g.titel) }
    let id = g.id
    Task { try? await Task.sleep(for: .seconds(5)); withAnimation(Beweging.uit(0.25)) { if verwijderd?.0 == id { verwijderd = nil } } }
  }

  /// "08:15" vandaag, "Gisteren", anders de dag kort ("di") of de datum.
  static func wanneer(_ d: Date, nu: Date = Date()) -> String {
    let k = Calendar.current
    if k.isDateInToday(d) { return d.formatted(date: .omitted, time: .shortened) }
    if k.isDateInYesterday(d) { return L("Gisteren", "Yesterday", "Gestern") }
    let f = DateFormatter(); f.locale = MeloTaal.nu.locale
    f.setLocalizedDateFormatFromTemplate((k.dateComponents([.day], from: d, to: nu).day ?? 99) < 7 ? "EEE" : "dMMM")
    return f.string(from: d)
  }
}

/// Eén onderdeel: icoon en naam, groot genoeg voor een duim, zonder kaart (zoals ChatGPT).
private struct MenuRij: View {
  let icoon: String, titel: String
  var aan = false
  /// Er wacht iets op je ja: een zwart bolletje rechts.
  var teller = false
  let doe: () -> Void
  var body: some View {
    Button(action: doe) {
      HStack(spacing: 14) {
        Image(systemName: icoon).font(.system(size: meeschalend(19), weight: .regular)).frame(width: 26)
        Text(titel).font(.system(size: meeschalend(17), weight: aan ? .semibold : .regular))
        Spacer(minLength: 0)
        if teller { Circle().fill(Color.primary).frame(width: 10, height: 10) }
      }
      .foregroundStyle(.primary).padding(.horizontal, 16).frame(height: 48)
      .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(aan ? Color(.secondarySystemFill) : .clear))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityValue(teller ? L("Er wacht iets op je", "Something is waiting", "Etwas wartet auf dich") : "")
  }
}

/// Een rond knopje met een dunne rand (zoeken bovenaan, Instellingen onderaan).
private struct RondKnop: View {
  let icoon: String, naam: String
  var groot = false
  let doe: () -> Void
  var body: some View {
    Button(action: doe) {
      Image(systemName: icoon).font(.system(size: meeschalend(groot ? 21 : 19), weight: .medium)).foregroundStyle(.primary)
        .frame(width: groot ? 56 : 50, height: groot ? 56 : 50)
        .background(Circle().fill(Color(.systemBackground)))
        .overlay(Circle().strokeBorder(Color.primary.opacity(0.1)))
        .shadow(color: .black.opacity(0.06), radius: 4, y: 1)
        .contentShape(Circle())
    }
    .buttonStyle(.plain).accessibilityLabel(naam)
  }
}
