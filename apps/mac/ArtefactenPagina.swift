// Artefacten op de Mac (28 okt 2026): in de zijbalk onder Nieuwe chat, zoals in Claude. De lijst komt uit je gesprekken
// (Artefacten.swift), niets wordt apart bewaard.
// 6 nov: ingedeeld zoals de pagina Artefacten van Claude (met een screenshot: "en artefacten moet er zo uitzien"),
// in het thema van Melo: grote kop, tabs met rechts zoeken, sorteren en raster/lijst, "Maak iets nieuws" met vijf tegels in
// kameleontinten, daaronder een raster van kaarten met een voorbeeld van de tekst. Klik op een kaart: de tekst met Kopieer,
// Deel en Open gesprek.
import SwiftUI
import AppKit

extension Melo {
  var artefacten: [Artefact] {
    Artefacten.uit(gesprekken.map { c in Artefacten.Bron(id: c.id, datum: c.bijgewerkt, titel: c.titel, regels: c.msgs.map { ($0.me, $0.text) }) })
  }
}

struct ArtefactenPagina: View {
  @EnvironmentObject var melo: Melo
  @State private var gekozen: String?
  @State private var tab: Artefact.Soort?
  /// De tab Media (28 nov, MediaPagina.swift): de plaatjes die Melo maakte.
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

  private func zichtbaar(_ alles: [Artefact]) -> [Artefact] {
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
    let alles = melo.artefacten
    if let id = gekozen, let a = alles.first(where: { $0.id == id }) {
      ArtefactTekst(artefact: a, terug: { withAnimation(Beweging.snel) { gekozen = nil } }) { melo.keuze = .gesprek(a.gesprek) }
    } else {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Text(L("Artefacten", "Artifacts", "Artefakte")).font(.system(size: 30, weight: .semibold)).padding(.bottom, 32)
          balk.padding(.bottom, 32)
          Text(L("Maak iets nieuws", "Make something new", "Etwas Neues machen")).font(.system(size: 13)).foregroundStyle(.secondary)
            .padding(.bottom, Ruimte.groep)
          tegels.padding(.bottom, Ruimte.sectie)
          let lijst = zichtbaar(alles)
          if media {
            MediaRaster()
          } else if alles.isEmpty {
            Text(L("Nog niets gemaakt. Vraag Melo een brief, een lijstje of een opzet; die komen hier, alleen op deze Mac.",
                   "Nothing made yet. Ask Melo for a letter, a list or an outline; they show up here, only on this Mac.",
                   "Noch nichts gemacht. Bitte Melo um einen Brief, eine Liste oder einen Entwurf; das erscheint hier, nur auf diesem Mac."))
              .font(.system(size: 13)).foregroundStyle(.secondary)
          } else if lijst.isEmpty {
            Text(L("Niets gevonden.", "Nothing found.", "Nichts gefunden.")).font(.system(size: 13)).foregroundStyle(.secondary)
          } else if alsLijst {
            VStack(spacing: Ruimte.tegen) {
              ForEach(lijst) { a in ArtefactRegel(a: a) { open(a) } }
            }
            .padding(.horizontal, -10)
          } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: Ruimte.groep)], spacing: Ruimte.groep) {
              ForEach(lijst) { a in ArtefactKaart(a: a) { open(a) } }
            }
          }
        }
        .padding(.horizontal, Ruimte.los).padding(.top, 32).padding(.bottom, Ruimte.los)
        .frame(maxWidth: 1040, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
      .scrollIndicators(.never)
    }
  }

  private func open(_ a: Artefact) { withAnimation(Beweging.snel) { gekozen = a.id } }

  // MARK: tabs en knoppen

  private var balk: some View {
    HStack(spacing: Ruimte.tegen) {
      tabKnop(L("Alles", "All", "Alles"), nil)
      ForEach(Artefact.Soort.allCases, id: \.self) { s in tabKnop(s.meervoud, s) }
      Button { withAnimation(Beweging.snel) { media = true } } label: {
        Text(L("Media", "Media", "Medien")).font(.system(size: 14, weight: media ? .medium : .regular))
          .foregroundStyle(media ? Color.primary : Color.secondary)
          .padding(.horizontal, 12).frame(height: 30)
          .background(media ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      Spacer(minLength: Ruimte.groep)
      if zoekt {
        TextField(L("Zoek", "Search", "Suchen"), text: $zoek).textFieldStyle(.plain).font(.system(size: 13)).focused($zoekFocus)
          .padding(.horizontal, 10).frame(width: 180, height: 28)
          .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
          .onExitCommand { withAnimation(Beweging.snel) { zoekt = false; zoek = "" } }
          .transition(Beweging.komt(.opacity.combined(with: .move(edge: .trailing))))
      }
      icoonKnop("magnifyingglass", L("Zoek", "Search", "Suchen")) {
        withAnimation(Beweging.snel) { zoekt.toggle() }
        if zoekt { zoekFocus = true } else { zoek = "" }
      }
      Menu {
        Picker(L("Volgorde", "Sort", "Reihenfolge"), selection: $volgorde) {
          ForEach(Volgorde.allCases, id: \.self) { Text($0.naam).tag($0) }
        }
        .pickerStyle(.inline)
      } label: {
        Image(systemName: "line.3.horizontal.decrease").font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary).frame(width: 30, height: 30)
      }
      .menuStyle(.button).buttonStyle(.borderless).menuIndicator(.hidden).fixedSize().help(L("Volgorde", "Sort", "Reihenfolge"))
      icoonKnop(alsLijst ? "square.grid.2x2" : "list.bullet", alsLijst ? L("Als raster", "As grid", "Als Raster") : L("Als lijst", "As list", "Als Liste")) {
        withAnimation(Beweging.snel) { alsLijst.toggle() }
      }
    }
  }

  private func tabKnop(_ t: String, _ s: Artefact.Soort?) -> some View {
    let aan = tab == s && !media
    return Button { withAnimation(Beweging.snel) { tab = s; media = false } } label: {
      Text(t).font(.system(size: 14, weight: aan ? .medium : .regular))
        .foregroundStyle(aan ? Color.primary : Color.secondary)
        .padding(.horizontal, 12).frame(height: 30)
        .background(aan ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  private func icoonKnop(_ icoon: String, _ hulp: String, doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      Image(systemName: icoon).font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary).frame(width: 30, height: 30).contentShape(Rectangle())
    }
    .buttonStyle(.plain).help(hulp).accessibilityLabel(hulp)
  }

  // MARK: Maak iets nieuws

  /// Vijf dingen die Melo maakt en die hier terugkomen (Artefacten.soort herkent ze). Een klik opent een nieuwe chat met het
  /// begin van de vraag in het invoerveld; jij maakt hem af.
  struct Nieuw: Identifiable {
    let id: String, icoon: String, naam: String, begin: String, kleur: Color
  }
  /// Kameleontinten op één lichtheid (OKLCH L 0,52, C 0,12), zodat ze naast elkaar rustig blijven (2 nov: "kijk naar
  /// color theory").
  static var nieuw: [Nieuw] { [
    .init(id: "brief", icoon: "envelope", naam: L("Brief", "Letter", "Brief"), begin: L("Schrijf een brief aan ", "Write a letter to ", "Schreib einen Brief an "), kleur: Color(hex: 0x346AAC)),
    .init(id: "appje", icoon: "bubble.left", naam: L("Appje", "Message", "Nachricht"), begin: L("Schrijf een appje aan ", "Write a message to ", "Schreib eine Nachricht an "), kleur: Color(hex: 0x007E78)),
    .init(id: "lijst", icoon: "checklist", naam: L("Lijstje", "List", "Liste"), begin: L("Maak een lijst voor ", "Make a list for ", "Mach eine Liste für "), kleur: Color(hex: 0x3F7932)),
    .init(id: "stappen", icoon: "list.number", naam: L("Stappenplan", "Step plan", "Schrittplan"), begin: L("Maak een stappenplan voor ", "Make a step-by-step plan for ", "Mach einen Schrittplan für "), kleur: Color(hex: 0x945A00)),
    .init(id: "dia", icoon: "rectangle.on.rectangle", naam: L("Presentatie", "Presentation", "Präsentation"), begin: L("Maak een presentatie over ", "Make a presentation about ", "Mach eine Präsentation über "), kleur: Color(hex: 0xA04760)),
  ] }

  private var tegels: some View {
    ScrollView(.horizontal) {
      HStack(alignment: .top, spacing: Ruimte.groep) {
        ForEach(Self.nieuw) { n in
          NieuwTegel(n: n) {
            melo.nieuw()
            melo.huidig?.concept = n.begin
          }
        }
      }
      .padding(.vertical, Ruimte.bij).padding(.horizontal, Ruimte.tegen)
    }
    .scrollIndicators(.never)
    .padding(.horizontal, -2)
  }
}

extension Artefact.Soort {
  /// Voor de tabs: Teksten, Lijsten, Opzetten.
  var meervoud: String {
    switch self {
    case .tekst: L("Teksten", "Texts", "Texte")
    case .lijst: L("Lijsten", "Lists", "Listen")
    case .opzet: L("Opzetten", "Outlines", "Entwürfe")
    }
  }
}

/// Een tegel van Maak iets nieuws: een gekleurd vlak met een groot wit icoon, de naam eronder.
private struct NieuwTegel: View {
  let n: ArtefactenPagina.Nieuw
  let doe: () -> Void
  @State private var boven = false
  var body: some View {
    Button(action: doe) {
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        ZStack {
          RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(LinearGradient(colors: [n.kleur.opacity(0.85), n.kleur], startPoint: .topLeading, endPoint: .bottomTrailing))
          Image(systemName: n.icoon).font(.system(size: 34, weight: .regular)).foregroundStyle(.white.opacity(0.92))
        }
        .frame(width: 148, height: 96)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(boven ? 0.16 : 0.06), radius: boven ? 12 : 6, y: 3)
        .scaleEffect(boven ? 1.02 : 1)
        Text(n.naam).font(.system(size: 13, weight: .medium)).padding(.leading, Ruimte.tegen)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .onHover { h in withAnimation(Beweging.snel) { boven = h } }
    .help(L("Begin een nieuwe chat: ", "Start a new chat: ", "Neuen Chat beginnen: ") + n.begin.trimmingCharacters(in: .whitespaces) + "…")
  }
}

/// Een kaart in het raster: boven een voorbeeld van de tekst als blaadje, onder het icoon, de titel en wanneer.
private struct ArtefactKaart: View {
  let a: Artefact
  let doe: () -> Void
  @State private var boven = false
  var body: some View {
    Button(action: doe) {
      VStack(spacing: 0) {
        ZStack(alignment: .top) {
          Color.primary.opacity(0.035)
          Text(Self.voorbeeld(a.tekst)).font(.system(size: 8.5)).lineSpacing(1.5).foregroundStyle(.primary.opacity(0.75))
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(nsColor: .textBackgroundColor), in: UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8, style: .continuous))
            .overlay(UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
            .padding(.horizontal, 28).padding(.top, 22)
            .offset(y: boven ? -3 : 0)
        }
        .frame(height: 130).clipped()
        HStack(spacing: Ruimte.groep) {
          Image(systemName: a.soort.icoon).font(.system(size: 14, weight: .medium)).foregroundStyle(Color.meloBlauw)
            .frame(width: 34, height: 34).background(Color.meloBlauw.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(a.titel).font(.system(size: 14, weight: .medium)).lineLimit(1)
            Text(a.soort.naam + " · " + a.datum.formatted(.relative(presentation: .named))).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
          }
          Spacer(minLength: 0)
        }
        .padding(Ruimte.groep)
        .background(Color(nsColor: .textBackgroundColor))
      }
      .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(boven ? 0.14 : 0.08)))
      .shadow(color: .black.opacity(boven ? 0.08 : 0.04), radius: boven ? 14 : 10, y: 3)
      .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
    .buttonStyle(.plain)
    .onHover { h in withAnimation(Beweging.snel) { boven = h } }
  }

  /// Het begin van de tekst, zonder ** en lege regels, met de eerste regel vet.
  static func voorbeeld(_ t: String) -> AttributedString {
    let regels = t.replacingOccurrences(of: "**", with: "").split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.prefix(12)
    var uit = AttributedString()
    for (i, r) in regels.enumerated() {
      var s = AttributedString(r + "\n")
      if i == 0 { s.font = .system(size: 10, weight: .semibold) }
      uit += s
    }
    return uit
  }
}

/// Een regel in de lijstweergave.
private struct ArtefactRegel: View {
  let a: Artefact
  let doe: () -> Void
  @State private var boven = false
  var body: some View {
    Button(action: doe) {
      HStack(spacing: Ruimte.groep) {
        Image(systemName: a.soort.icoon).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.meloBlauw)
          .frame(width: 28, height: 28).background(Color.meloBlauw.opacity(0.12), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        Text(a.titel).font(.system(size: 13, weight: .medium)).lineLimit(1)
        Spacer(minLength: Ruimte.groep)
        Text(a.soort.naam).font(.system(size: 12)).foregroundStyle(.secondary)
        Text(a.datum.formatted(.relative(presentation: .named))).font(.system(size: 12)).foregroundStyle(.secondary).frame(width: 120, alignment: .trailing)
      }
      .padding(.horizontal, 10).padding(.vertical, 8)
      .background(boven ? Color.primary.opacity(0.04) : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain).onHover { boven = $0 }
  }
}

/// Eén artefact: terug, de tekst, en onderaan Kopieer, Deel en Open gesprek.
private struct ArtefactTekst: View {
  let artefact: Artefact
  let terug: () -> Void
  let open: () -> Void
  @State private var gekopieerd = false
  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: Ruimte.groep) {
          Button(action: terug) { Label(L("Artefacten", "Artifacts", "Artefakte"), systemImage: "chevron.left").font(.system(size: 13)) }
            .buttonStyle(.borderless).foregroundStyle(Color.meloBlauw)
          Text(artefact.titel).font(.system(size: 22, weight: .semibold))
          Text((try? AttributedString(markdown: artefact.tekst, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(artefact.tekst))
            .font(.system(size: 14)).lineSpacing(3).textSelection(.enabled)
        }
        .frame(maxWidth: 680, alignment: .leading).frame(maxWidth: .infinity).padding(.horizontal, 32).padding(.top, Ruimte.groep).padding(.bottom, 32)
      }
      Divider()
      HStack(spacing: Ruimte.bij) {
        Spacer()
        Button { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(kaal, forType: .string); gekopieerd = true } label: {
          Label(gekopieerd ? L("Gekopieerd", "Copied") : L("Kopieer", "Copy"), systemImage: gekopieerd ? "checkmark" : "doc.on.doc")
        }
        ShareLink(item: kaal) { Label(L("Deel", "Share"), systemImage: "square.and.arrow.up") }
        Button(L("Open gesprek", "Open chat"), action: open).buttonStyle(.borderedProminent)
      }
      .controlSize(.large).padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    }
    .id(artefact.id)
  }
  /// Om te plakken in Mail of WhatsApp: zonder de ** van vet.
  private var kaal: String { artefact.tekst.replacingOccurrences(of: "**", with: "") }
}
