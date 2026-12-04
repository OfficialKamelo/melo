// Artefacten op de iPhone (28 okt 2026): bovenaan Gesprekken, zoals in de zijbalk van Claude. Wat erin staat komt uit je
// bewaarde gesprekken (Gedeeld/Artefacten.swift); een tik toont de hele tekst met Kopieer, Deel en Open gesprek.
// 6 nov: ingedeeld zoals Melo voor Mac (ArtefactenPagina.swift, branch gepland), in de vorm van de iPhone.
import SwiftUI
import UIKit

extension Artefacten {
  @MainActor static var opDezeIPhone: [Artefact] {
    uit(Bewaard.gedeeld.lijst.map { g in Bron(id: g.id, datum: g.datum, titel: g.titel, regels: g.regels.map { ($0.ik, $0.tekst) }) })
  }
}

/// De rij bovenaan Gesprekken.
struct ArtefactenRij: View {
  let aantal: Int
  var body: some View {
    // 18 nov (build 58: icoon links afgesneden): de rij groeit uit (groeiBron, App/Groei.swift) en die knipt op de
    // rand van de rij. Een Label in een List zet zijn icoon deels buiten die rand. Daarom een eigen HStack met een vaste
    // plek voor het icoon, helemaal binnen de rij.
    HStack(spacing: 12) {
      Image(systemName: "square.on.square").font(.system(size: meeschalend(17))).foregroundStyle(Color.primary)
        .frame(width: 28, alignment: .center)
      Text(L("Artefacten", "Artifacts", "Artefakte")).font(.system(size: meeschalend(16), weight: .medium))
      Spacer(minLength: 0)
      Text("\(aantal)").font(.system(size: meeschalend(14))).foregroundStyle(Color(.tertiaryLabel)).monospacedDigit()
    }
    .padding(.vertical, 4)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("artefacten")
  }
}

/// Artefacten zoals op de Mac (6 nov: "artefacten op mac zijn beter, die moeten ook op telefoon"; de Mac volgt de
/// pagina Artefacten van Claude): grote kop met zoeken, volgorde en raster/lijst, tabs Alles/Teksten/Lijsten/Opzetten,
/// "Maak iets nieuws" met vijf tegels (een nieuwe chat met het begin van de vraag), daaronder kaarten met een voorbeeld van de
/// tekst. In de vorm van de iPhone (ChatGPT): ronde knoppen, grijze pillen, twee kaarten naast elkaar.
struct ArtefactenScherm: View {
  let open: (UUID) -> Void
  /// Groeien (15 nov, App/Groei.swift): wat je aantikt groeit uit tot het scherm dat opengaat.
  @Namespace private var groei
  @State private var tab: Artefact.Soort?
  /// De tab Media (28 nov, App/MediaRaster.swift): de plaatjes die Melo maakte.
  @State private var media = false
  @State private var zoekt = false
  @State private var zoek = ""
  @State private var volgorde: Volgorde = .nieuwste
  @AppStorage("artefactenAlsLijst") private var alsLijst = false
  @FocusState private var zoekFocus: Bool

  enum Volgorde: CaseIterable {
    case nieuwste, oudste, naam
    var naam: String {
      switch self {
      case .nieuwste: L("Nieuwste eerst", "Newest first", "Neueste zuerst")
      case .oudste: L("Oudste eerst", "Oldest first", "Älteste zuerst")
      case .naam: L("Op naam", "By name", "Nach Name")
      }
    }
  }

  /// Zelfde filter en volgorde als de Mac (ArtefactenPagina.zichtbaar).
  static func zichtbaar(_ alles: [Artefact], tab: Artefact.Soort?, zoek: String, volgorde: Volgorde) -> [Artefact] {
    let f = alles.filter { a in
      (tab == nil || a.soort == tab)
        && (zoek.isEmpty || a.titel.localizedCaseInsensitiveContains(zoek) || a.tekst.localizedCaseInsensitiveContains(zoek))
    }
    switch volgorde {
    case .nieuwste: return f
    case .oudste: return f.reversed()
    case .naam: return f.sorted { $0.titel.localizedStandardCompare($1.titel) == .orderedAscending }
    }
  }

  var body: some View {
    let alles = Artefacten.opDezeIPhone
    let lijst = Self.zichtbaar(alles, tab: tab, zoek: zoek, volgorde: volgorde)
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .center, spacing: Ruimte.bij) {
          Text(L("Artefacten", "Artifacts", "Artefakte")).font(.system(size: meeschalend(30), weight: .semibold))
          Spacer(minLength: Ruimte.bij)
          RondeKnop(icoon: "magnifyingglass", naam: L("Zoek", "Search", "Suchen"), aan: zoekt) {
            withAnimation(Beweging.snel) { zoekt.toggle() }
            if zoekt { zoekFocus = true } else { zoek = "" }
          }
          Menu {
            Picker(L("Volgorde", "Sort", "Reihenfolge"), selection: $volgorde) {
              ForEach(Volgorde.allCases, id: \.self) { Text($0.naam).tag($0) }
            }
          } label: { RondeKnop.vorm(icoon: "line.3.horizontal.decrease", aan: volgorde != .nieuwste) }
          .accessibilityLabel(L("Volgorde", "Sort", "Reihenfolge"))
          RondeKnop(icoon: alsLijst ? "square.grid.2x2" : "list.bullet",
                    naam: alsLijst ? L("Als raster", "As grid", "Als Raster") : L("Als lijst", "As list", "Als Liste")) {
            withAnimation(Beweging.snel) { alsLijst.toggle() }
          }
        }
        .padding(.bottom, Ruimte.groep)

        if zoekt {
          HStack(spacing: Ruimte.bij) {
            Image(systemName: "magnifyingglass").foregroundStyle(.tertiary)
            TextField(L("Zoek in artefacten", "Search artifacts", "Artefakte durchsuchen"), text: $zoek).focused($zoekFocus).submitLabel(.search)
            if !zoek.isEmpty {
              Button { zoek = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain).foregroundStyle(.tertiary)
                .accessibilityLabel(L("Wis", "Clear", "Löschen"))
            }
          }
          .font(.system(size: meeschalend(17)))
          .padding(.horizontal, 14).frame(height: 44)
          .background(Capsule().fill(Color(.tertiarySystemFill)))
          .padding(.bottom, Ruimte.groep)
          .transition(Beweging.komt(.opacity.combined(with: .move(edge: .top))))
        }

        ScrollView(.horizontal) {
          HStack(spacing: Ruimte.bij) {
            tabKnop(L("Alles", "All", "Alles"), nil)
            ForEach(Artefact.Soort.allCases, id: \.self) { s in tabKnop(s.meervoud, s) }
            Button { withAnimation(Beweging.snel) { media = true } } label: {
              Text(L("Media", "Media", "Medien")).font(.system(size: meeschalend(15), weight: media ? .semibold : .regular))
                .foregroundStyle(media ? Color(.systemBackground) : Color.primary)
                .padding(.horizontal, 16).frame(height: 36)
                .background(Capsule().fill(media ? Color.primary : Color(.tertiarySystemFill)))
            }
            .buttonStyle(.plain)
          }
        }
        .scrollIndicators(.never)
        .padding(.bottom, Ruimte.sectie)

        Text(L("Maak iets nieuws", "Make something new", "Etwas Neues machen")).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.secondary)
          .padding(.bottom, Ruimte.groep)
        ScrollView(.horizontal) {
          HStack(alignment: .top, spacing: Ruimte.groep) {
            ForEach(ArtefactenScherm.nieuw) { n in
              NieuwTegel(n: n) { NotificationCenter.default.post(name: .meloBegin, object: n.begin) }
            }
          }
          .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.bij)
        }
        .scrollIndicators(.never)
        .padding(.horizontal, -20)
        .padding(.bottom, Ruimte.sectie)

        if media {
          MediaRaster()
        } else if alles.isEmpty {
          Text(L("Nog niets gemaakt. Vraag Melo een brief, een lijstje of een opzet; die komen hier, alleen op deze iPhone.",
                 "Nothing made yet. Ask Melo for a letter, a list or an outline; they show up here, only on this iPhone.",
                 "Noch nichts gemacht. Bitte Melo um einen Brief, eine Liste oder einen Entwurf; das erscheint hier, nur auf diesem iPhone."))
            .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        } else if lijst.isEmpty {
          Text(L("Niets gevonden.", "Nothing found.", "Nichts gefunden.")).font(.system(size: meeschalend(15))).foregroundStyle(.secondary)
        } else if alsLijst {
          VStack(spacing: 0) {
            ForEach(lijst) { a in
              NavigationLink { ArtefactDetail(artefact: a, open: open).groeitUit(a.id, in: groei) } label: { ArtefactRegel(a: a) }.buttonStyle(.plain)
                .groeiBron(a.id, in: groei, hoek: 12)
              if a.id != lijst.last?.id { Divider().padding(.leading, 40 + Ruimte.groep) }   // waar de tekst begint: het icoon (40) plus de ruimte
            }
          }
        } else {
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Ruimte.groep)], spacing: Ruimte.groep) {
            ForEach(lijst) { a in
              NavigationLink { ArtefactDetail(artefact: a, open: open).groeitUit(a.id, in: groei) } label: { ArtefactKaart(a: a) }.buttonStyle(.plain)
                .groeiBron(a.id, in: groei)
            }
          }
        }
      }
      .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.tegen).padding(.bottom, Ruimte.sectie)
      .leesbreed()
    }
    .scrollIndicators(.never)
    .scrollDismissesKeyboard(.interactively)
    .navigationTitle("")
    .navigationBarTitleDisplayMode(.inline)
    .accessibilityIdentifier("artefactenScherm")
  }

  private func tabKnop(_ t: String, _ s: Artefact.Soort?) -> some View {
    let aan = tab == s && !media
    return Button { withAnimation(Beweging.snel) { tab = s; media = false } } label: {
      Text(t).font(.system(size: meeschalend(15), weight: aan ? .semibold : .regular))
        .foregroundStyle(aan ? Color(.systemBackground) : Color.primary)
        .padding(.horizontal, 16).frame(height: 36)
        .background(Capsule().fill(aan ? Color.primary : Color(.tertiarySystemFill)))
    }
    .buttonStyle(.plain)
  }

  // MARK: Maak iets nieuws

  /// Vijf dingen die Melo maakt en die hier terugkomen (Artefacten.soort herkent ze). Een tik opent een nieuwe chat met het
  /// begin van de vraag in het invoerveld; jij maakt hem af. Zelfde vijf als op de Mac.
  struct Nieuw: Identifiable {
    let id: String, icoon: String, naam: String, begin: String, kleur: Color
  }
  /// Kameleontinten op één lichtheid (OKLCH L 0,52, C 0,12), zoals op de Mac.
  static var nieuw: [Nieuw] { [
    .init(id: "brief", icoon: "envelope", naam: L("Brief", "Letter", "Brief"), begin: L("Schrijf een brief aan ", "Write a letter to ", "Schreib einen Brief an "), kleur: Color(hex: 0x346AAC)),
    .init(id: "appje", icoon: "bubble.left", naam: L("Appje", "Message", "Nachricht"), begin: L("Schrijf een appje aan ", "Write a message to ", "Schreib eine Nachricht an "), kleur: Color(hex: 0x007E78)),
    .init(id: "lijst", icoon: "checklist", naam: L("Lijstje", "List", "Liste"), begin: L("Maak een lijst voor ", "Make a list for ", "Mach eine Liste für "), kleur: Color(hex: 0x3F7932)),
    .init(id: "stappen", icoon: "list.number", naam: L("Stappenplan", "Step plan", "Schrittplan"), begin: L("Maak een stappenplan voor ", "Make a step-by-step plan for ", "Mach einen Schrittplan für "), kleur: Color(hex: 0x945A00)),
    .init(id: "dia", icoon: "rectangle.on.rectangle", naam: L("Presentatie", "Presentation", "Präsentation"), begin: L("Maak een presentatie over ", "Make a presentation about ", "Mach eine Präsentation über "), kleur: Color(hex: 0xA04760)),
  ] }
}

extension Notification.Name {
  /// Maak iets nieuws in Artefacten: een nieuwe chat met dit begin in het invoerveld (Chat.swift).
  static let meloBegin = Notification.Name("meloBegin")
}

extension Artefact.Soort {
  /// Voor de tabs: Teksten, Lijsten, Opzetten.
  var meervoud: String {
    switch self {
    case .tekst: L("Teksten", "Texts", "Texte")
    case .lijst: L("Lijsten", "Lists", "Listen")
    case .opzet: L("Opzetten", "Outlines", "Entwürfe")
    case .oefenen: L("Oefenen", "Practice", "Üben")
    }
  }
}

/// Een ronde knop zoals in het menu (Menu.swift): wit rondje, haarlijn, zachte schaduw. `aan`: zwart vlak, wit teken.
private struct RondeKnop: View {
  let icoon: String, naam: String
  var aan = false
  let doe: () -> Void
  var body: some View {
    Button(action: doe) { Self.vorm(icoon: icoon, aan: aan) }.buttonStyle(.plain).accessibilityLabel(naam)
  }
  static func vorm(icoon: String, aan: Bool) -> some View {
    Image(systemName: icoon).font(.system(size: meeschalend(16), weight: .medium))
      .foregroundStyle(aan ? Color(.systemBackground) : Color.primary)
      .frame(width: 42, height: 42)
      .background(Circle().fill(aan ? Color.primary : Color(.systemBackground)))
      .overlay(Circle().strokeBorder(Color.primary.opacity(aan ? 0 : 0.1)))
      .shadow(color: .black.opacity(0.06), radius: 4, y: 1)
      .contentShape(Circle())
  }
}

/// Een tegel van Maak iets nieuws: een gekleurd vlak met een groot wit icoon, de naam eronder.
private struct NieuwTegel: View {
  let n: ArtefactenScherm.Nieuw
  let doe: () -> Void
  var body: some View {
    Button(action: doe) {
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        ZStack {
          RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(LinearGradient(colors: [n.kleur.opacity(0.85), n.kleur], startPoint: .topLeading, endPoint: .bottomTrailing))
          Image(systemName: n.icoon).font(.system(size: meeschalend(30), weight: .regular)).foregroundStyle(.white.opacity(0.92))
        }
        .frame(width: 118, height: 84)
        .shadow(color: .black.opacity(0.06), radius: 6, y: 3)
        Text(n.naam).font(.system(size: meeschalend(15), weight: .medium)).padding(.leading, Ruimte.tegen)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(n.naam)
    .accessibilityHint(L("Begin een nieuwe chat: ", "Start a new chat: ", "Neuen Chat beginnen: ") + n.begin.trimmingCharacters(in: .whitespaces) + "…")
    .accessibilityIdentifier("nieuw-" + n.id)
  }
}

/// Een kaart in het raster: boven een voorbeeld van de tekst als blaadje, onder het icoon, de titel en wanneer.
private struct ArtefactKaart: View {
  let a: Artefact
  var body: some View {
    VStack(spacing: 0) {
      ZStack(alignment: .top) {
        Color(.secondarySystemBackground)
        Text(Self.voorbeeld(a.tekst)).font(.system(size: meeschalend(7.5))).lineSpacing(1.2).foregroundStyle(.primary.opacity(0.75))
          .frame(maxWidth: .infinity, alignment: .topLeading)
          .padding(10)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
          .background(Color(.systemBackground), in: UnevenRoundedRectangle(topLeadingRadius: 7, topTrailingRadius: 7, style: .continuous))
          .overlay(UnevenRoundedRectangle(topLeadingRadius: 7, topTrailingRadius: 7, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
          .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.groep)
      }
      .frame(height: 110).clipped()
      HStack(spacing: Ruimte.bij) {
        Image(systemName: a.soort.icoon).font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(MeloGezicht.blauw)
          .frame(width: 30, height: 30).background(MeloGezicht.blauw.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(a.titel).font(.system(size: meeschalend(14), weight: .medium)).lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading)
          Text(a.soort.naam + " · " + GesprekkenScherm.tijd(a.datum)).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).lineLimit(1)
        }
        Spacer(minLength: 0)
      }
      .padding(Ruimte.groep)
      .background(Color(.systemBackground))
    }
    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
    .shadow(color: .black.opacity(0.04), radius: 10, y: 3)
    .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    .accessibilityElement(children: .combine)
  }

  /// Het begin van de tekst, zonder ** en lege regels, met de eerste regel vet (zoals de Mac).
  static func voorbeeld(_ t: String) -> AttributedString {
    let regels = t.replacingOccurrences(of: "**", with: "").split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.prefix(12)
    var uit = AttributedString()
    for (i, r) in regels.enumerated() {
      var s = AttributedString(r + "\n")
      if i == 0 { s.font = .system(size: 9, weight: .semibold) }
      uit += s
    }
    return uit
  }
}

/// Een regel in de lijstweergave.
private struct ArtefactRegel: View {
  let a: Artefact
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      Image(systemName: a.soort.icoon).font(.system(size: meeschalend(14), weight: .medium)).foregroundStyle(MeloGezicht.blauw)
        .frame(width: 40, height: 40).background(MeloGezicht.blauw.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(a.titel).font(.system(size: meeschalend(16), weight: .medium)).lineLimit(1)
        Text(a.soort.naam + " · " + GesprekkenScherm.tijd(a.datum)).font(.system(size: meeschalend(15))).foregroundStyle(.secondary).lineLimit(1)
      }
      Spacer(minLength: Ruimte.bij)
      Image(systemName: "chevron.right").font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.tertiary)
    }
    .padding(.vertical, Ruimte.bij)
    .contentShape(Rectangle())
  }
}

struct ArtefactDetail: View {
  let artefact: Artefact
  let open: (UUID) -> Void
  @State private var gekopieerd = false
  /// Dezelfde tekst als bestand (Bestanden.swift), gemaakt als je het artefact opent: Deel biedt ze aan naast de tekst.
  @State private var bestanden: [Bestanden.Gemaakt] = []
  private var soorten: [Bestanden.Soort] {
    switch artefact.soort {
    case .opzet: [.presentatie, .diaPdf, .pdf, .word]
    case .lijst: [.pdf, .word, .excel, .tekst]
    case .tekst: [.pdf, .word, .tekst]
    case .oefenen: []
    }
  }
  var body: some View {
    // Een oefentoets of flitskaarten: meteen de pagina, met Deel als .html (InteractiefKaart.swift).
    if artefact.soort == .oefenen, let d = Interactief.uitBericht(artefact.tekst) {
      // Dezelfde toets of kaarten als in het gesprek (InteractiefKaart.swift), om meteen te oefenen.
      // Geen titel bovenaan: de kop staat al boven de toets.
      ScrollView { InteractiefKaart(ding: d).padding(Ruimte.groep) }
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
    } else { tekstDetail }
  }

  private var tekstDetail: some View {
    ScrollView {
      Group {
        if TekstMetTabel.heeft(artefact.tekst) { TekstMetTabel(tekst: artefact.tekst) }
        else { Text(Self.opgemaakt(artefact.tekst)).font(.system(size: meeschalend(17))) }
      }
      .textSelection(.enabled)
      .frame(maxWidth: .infinity, alignment: .leading).padding(Ruimte.groep)
    }
    .navigationTitle(artefact.titel)
    .navigationBarTitleDisplayMode(.inline)
    .task(id: artefact.id) { bestanden = soorten.compactMap { try? Bestanden.maak($0, tekst: artefact.tekst, titel: artefact.titel) } }
    .safeAreaInset(edge: .bottom) {
      HStack(spacing: Ruimte.bij) {
        Button { UIPasteboard.general.string = Self.kaal(artefact.tekst); gekopieerd = true } label: {
          Label(gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Kopieer", "Copy", "Kopieren"), systemImage: gekopieerd ? "checkmark" : "doc.on.doc")
            .frame(maxWidth: .infinity).frame(height: 44).background(Color.primary.opacity(0.06), in: Capsule())
        }
        Menu {
          ShareLink(item: Self.kaal(artefact.tekst)) { Label(L("Als tekst", "As text", "Als Text"), systemImage: "text.alignleft") }
          ForEach(bestanden, id: \.url) { f in
            ShareLink(item: f.url) { Label(Self.deelAls(f.soort), systemImage: f.soort.icoon) }
          }
        } label: {
          Label(L("Deel", "Share", "Teilen"), systemImage: "square.and.arrow.up")
            .frame(maxWidth: .infinity).frame(height: 44).background(Color.primary.opacity(0.06), in: Capsule())
        }
        .accessibilityIdentifier("artefactDeel")
        Button { open(artefact.gesprek) } label: {
          Text(L("Open gesprek", "Open chat", "Chat öffnen")).fontWeight(.semibold).foregroundStyle(Color(uiColor: .systemBackground))
            .frame(maxWidth: .infinity).frame(height: 44).background(Capsule().fill(Color(uiColor: .label)))
        }
      }
      .buttonStyle(.plain).font(.system(size: meeschalend(15))).tint(.primary)
      .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.bij).background(.bar)
    }
  }

  /// **vet** zoals in het gesprek; de rest blijft zoals Melo het schreef.
  static func opgemaakt(_ t: String) -> AttributedString {
    (try? AttributedString(markdown: t, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(t)
  }
  static func deelAls(_ s: Bestanden.Soort) -> String {
    switch s {
    case .pdf: L("Bewaar als pdf", "Save as PDF", "Als PDF sichern")
    case .presentatie: L("Deel als PowerPoint", "Share as PowerPoint", "Als PowerPoint teilen")
    case .diaPdf: L("Deel als dia's (pdf)", "Share as slides (PDF)", "Als Folien teilen (PDF)")
    case .word: L("Deel als Word-bestand", "Share as Word file", "Als Word-Datei teilen")
    case .excel: L("Deel als Excel-bestand", "Share as Excel file", "Als Excel-Datei teilen")
    case .csv: L("Deel als csv", "Share as CSV", "Als CSV teilen")
    case .tekst: L("Deel als tekstbestand", "Share as text file", "Als Textdatei teilen")
    case .markdown: L("Deel als markdown", "Share as Markdown", "Als Markdown teilen")
    }
  }
  /// Om te plakken in Mail of WhatsApp: zonder de ** van vet.
  static func kaal(_ t: String) -> String { t.replacingOccurrences(of: "**", with: "") }
}
