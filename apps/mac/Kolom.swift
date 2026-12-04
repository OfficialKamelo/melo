// Het hoofdvenster zoals de Codex-app, in de stijl van Melo (5 nov 2026: "de app moet er meer zo uitzien op de mac maar
// dan in melo theme", mockup goedgekeurd met "Bouwen, in 1.1"). Hier: de smalle iconenkolom helemaal links, het kameleontje
// op het startscherm, het balkje boven de invoer, de AI-kiezer en de ronde praatknop. Alleen wat Melo echt heeft.
import SwiftUI

/// Helemaal links: de vier plekken van Melo, Verbindingen, en onderaan update, privacy en je profiel.
struct Kolom: View {
  @EnvironmentObject var melo: Melo
  @AppStorage("instOnderdeel") var instOnderdeel: InstOnderdeel = .algemeen
  static let breedte: CGFloat = 52
  var body: some View {
    VStack(spacing: Ruimte.bij) {
      // De rij van de verkeerslichtjes: alleen om het venster te slepen.
      Color.clear.frame(height: 44)
        .contentShape(Rectangle()).gesture(WindowDragGesture()).allowsWindowActivationEvents(true)
      KolomKnop(icoon: "bubble.left", hulp: L("Gesprekken", "Chats"), gekozen: gesprekken) {
        if !gesprekken { melo.nieuw() }
      }
      .functieTip(.menu, pijl: .leading)
      KolomKnop(icoon: "checklist", hulp: L("Taken", "Tasks"), gekozen: melo.keuze == .taken) { melo.keuze = .taken }
        .functieTip(.taken, pijl: .leading)
      KolomKnop(icoon: "square.on.square", hulp: L("Artefacten", "Artifacts"), gekozen: melo.keuze == .artefacten) { melo.keuze = .artefacten }
        .functieTip(.artefacten, pijl: .leading)
      // Over jou staat alleen nog in Instellingen (17 nov: "over jou alleen in settings").
      KolomKnop(icoon: "eurosign.circle", hulp: L("Geld", "Money"), gekozen: melo.keuze == .geld) { melo.keuze = .geld }
      if Webklusjes.aan {
        KolomKnop(icoon: "lock", hulp: L("Kluis", "Vault"), gekozen: melo.keuze == .kluis) { melo.keuze = .kluis }
      }
      Divider().frame(width: 22).padding(.vertical, 4)
      KolomKnop(icoon: "point.3.connected.trianglepath.dotted", hulp: L("Koppelingen", "Connections", "Verbindungen"),
                gekozen: melo.keuze == .connectors) { melo.keuze = .connectors }
        .functieTip(.connectors, pijl: .leading)
      Spacer(minLength: 0)
#if canImport(Sparkle)
      UpdateKnop()
#endif
      Button { open(.privacy) } label: {
        Image(systemName: "lock.fill").font(.system(size: 9, weight: .semibold))
          .frame(width: 22, height: 22).overlay(Circle().strokeBorder(Color.secondary.opacity(0.7), lineWidth: 1.3))
          .frame(width: 34, height: 34).contentShape(Rectangle())
      }
      .buttonStyle(.plain).foregroundStyle(.secondary)
      .help(L("Privacy: wat deze Mac verlaat", "Privacy: what leaves this Mac"))
      ProfielKnop(geheugen: melo.geheugen).functieTip(.instellingen, pijl: .leading).padding(.bottom, Ruimte.bij)
    }
    .frame(width: Self.breedte)
    .frame(maxHeight: .infinity)
    .background(Color.primary.opacity(0.055))
  }
  var gesprekken: Bool {
    switch melo.keuze { case .gesprek?, nil: true; default: false }
  }
  func open(_ o: InstOnderdeel) { instOnderdeel = o; melo.keuze = .instellingen }
}

struct KolomKnop: View {
  let icoon: String, hulp: String
  let gekozen: Bool
  let doe: () -> Void
  @State private var boven = false
  var body: some View {
    Button(action: doe) {
      Image(systemName: icoon).font(.system(size: 15))
        .frame(width: 34, height: 34)
        .background(gekozen ? Color.primary.opacity(0.09) : boven ? Color.primary.opacity(0.045) : .clear,
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain).foregroundStyle(gekozen ? Color.primary : Color.secondary)
    .onHover { boven = $0 }
    .help(hulp).accessibilityLabel(hulp)
    .accessibilityAddTraits(gekozen ? .isSelected : [])
  }
}

#if canImport(Sparkle)
/// Een blauwe pijl in de kolom, alleen als er een nieuwe versie klaarstaat (was de rij onder in de zijbalk).
struct UpdateKnop: View {
  @ObservedObject private var updates = Updates.gedeeld
  var body: some View {
    if let v = updates.klaar {
      Button { updates.installeer() } label: {
        Image(systemName: "arrow.down").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
          .frame(width: 26, height: 26).background(Color(hex: 0x1A8CFF), in: Circle())
          .frame(width: 34, height: 34).contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .help(L("Nieuwe versie klaar (\(v)). Klik om opnieuw te starten.", "New version ready (\(v)). Click to restart."))
      .transition(.opacity)
    }
  }
}
#endif

/// Het kameleontje van het app-icoon, als teken in één kleur (startscherm). Uit hetzelfde pad als Melo.icon/Assets/kameleon.svg.
struct KameleonTeken: View {
  var grootte: CGFloat = 52
  static let beeld: NSImage? = {
    let svg = ##"<svg xmlns="http://www.w3.org/2000/svg" viewBox="146 155 731 680" width="731" height="680"><g transform="translate(146.8 155.5) scale(5.6086)"><path transform="translate(-35.29 -36.75) scale(0.19469) translate(0 1024) scale(.1 -.1)" fill="#000" fill-rule="evenodd" d="M6313 7694 c-70 -26 -126 -84 -178 -186 -142 -276 -218 -293 -685 -152 -1562 470 -3188 -605 -3414 -2258 -163 -1187 218 -2103 1043 -2514 1165 -579 2347 337 1884 1461 -25 61 -67 170 -94 243 -67 185 -102 243 -229 377 -274 288 -170 479 253 463 203 -8 269 -43 522 -274 260 -238 317 -293 445 -430 285 -304 426 -361 516 -208 93 158 18 335 -174 414 -247 103 -361 236 -323 378 33 122 83 132 711 142 782 13 980 51 1280 247 496 325 401 1004 -210 1491 -52 42 -194 173 -315 291 -423 415 -797 601 -1032 515z m-2514 -2709 c230 -118 251 -394 46 -579 -313 -283 -388 -441 -332 -703 102 -477 828 -555 828 -89 0 215 -213 286 -337 113 -95 -132 -167 -143 -204 -31 -76 231 185 458 448 390 743 -190 352 -1281 -425 -1186 -687 84 -1063 743 -816 1433 149 419 571 767 792 652z M7030 6440 a300 300 0 1 0 600 0 a300 300 0 1 0 -600 0z"/></g></svg>"##
    let b = NSImage(data: Data(svg.utf8))
    b?.isTemplate = true
    return b
  }()
  var body: some View {
    Group {
      if let b = Self.beeld { Image(nsImage: b).resizable().renderingMode(.template).scaledToFit() }
      else { Image(systemName: "bubble.left").resizable().scaledToFit() }
    }
    .frame(width: grootte, height: grootte)
    .foregroundStyle(Color.primary.opacity(0.22))
    .accessibilityHidden(true)
  }
}

/// Het balkje boven de invoer (zoals Codex: map, "Deze computer", tandwiel): in welke map deze chat staat, dat alles op deze
/// Mac gebeurt, en Instellingen.
/// De map van deze chat als knopje onderin de balk (28 nov, in plaats van de kopbalk ContextBalk): een mapje, met de naam erbij
/// als de chat in een map staat.
struct MapKnop: View {
  @ObservedObject var chat: Chat
  @EnvironmentObject var melo: Melo
  var body: some View {
    let naam = chat.map.flatMap { id in melo.mappen.first { $0.id == id }?.naam }
    Menu {
      Button(L("Geen map", "No folder")) { melo.verplaats(chat.id, naar: nil) }
      if !melo.mappen.isEmpty { Divider() }
      ForEach(melo.mappen) { m in Button(m.naam) { melo.verplaats(chat.id, naar: m.id) } }
      Divider()
      Button(L("Nieuwe map…", "New folder…")) { melo.hernoemMap = melo.nieuweMap().id }
    } label: {
      HStack(spacing: 4) {
        Image(systemName: naam == nil ? "folder" : "folder.fill")
        if let naam { Text(naam).lineLimit(1) }
      }
      .font(.system(size: 12.5)).foregroundStyle(.secondary).contentShape(Rectangle())
    }
    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    .help(L("In welke map deze chat staat", "Which folder this chat is in"))
  }
}

struct ContextBalk: View {
  @ObservedObject var chat: Chat
  @EnvironmentObject var melo: Melo
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      Menu {
        Button(L("Geen map", "No folder")) { melo.verplaats(chat.id, naar: nil) }
        if !melo.mappen.isEmpty { Divider() }
        ForEach(melo.mappen) { m in Button(m.naam) { melo.verplaats(chat.id, naar: m.id) } }
        Divider()
        Button(L("Nieuwe map…", "New folder…")) { melo.hernoemMap = melo.nieuweMap().id }
      } label: {
        Label(mapNaam ?? L("Geen map", "No folder"), systemImage: "folder")
      }
      .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
      .help(L("In welke map deze chat staat", "Which folder this chat is in"))
      // "Op deze Mac" stond hier; 5 nov: "dit kan ook weg".
      Spacer(minLength: 0)
      Button { melo.keuze = .instellingen } label: { Image(systemName: "gearshape") }
        .buttonStyle(.plain).help(L("Instellingen (⌘,)", "Settings (⌘,)"))
    }
    .font(.system(size: 12.5)).foregroundStyle(.secondary)
    .labelStyle(BalkLabel())
    .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.bij).padding(.bottom, Ruimte.groep)
    .background(Color.primary.opacity(0.035), in: UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16, style: .continuous))
    .overlay(UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16, style: .continuous).strokeBorder(Color.primary.opacity(0.07)))
  }
  var mapNaam: String? { chat.map.flatMap { id in melo.mappen.first { $0.id == id }?.naam } }
}

/// Icoon grijs, tekst in de gewone kleur (zoals het balkje van Codex).
struct BalkLabel: LabelStyle {
  func makeBody(configuration c: Configuration) -> some View {
    HStack(spacing: Ruimte.tegen) { c.icon.foregroundStyle(.secondary); c.title.foregroundStyle(.primary) }
  }
}

/// "Vraagt eerst" in de invoer: geen keuze (Melo doet nooit iets zonder jouw ja), alleen uitleg.
struct VraagtEerst: View {
  var body: some View {
    Image(systemName: "checkmark.shield").font(.system(size: 13)).foregroundStyle(.secondary)
      .accessibilityLabel(L("Vraagt eerst", "Asks first"))
      .help(L("Melo doet niets zonder jouw ja: een afspraak, herinnering of bericht gaat pas weg als jij het goedkeurt.",
              "Melo does nothing without your yes: an event, reminder or message only goes out after you approve it."))
  }
}

/// Welke AI Melo gebruikt, in de invoer (zoals de modelkiezer van Codex). Dezelfde instelling als Instellingen › AI, in gewone
/// woorden (10 nov): Automatisch, Alledaagse dingen, Moeilijk redeneren, Wiskunde (Specialisten.swift). Een specialist
/// kiezen die nog niet op deze Mac staat, opent Instellingen › AI (ophalen is gigabytes en hoort niet achter een klik in een menu).
struct AIKeuzeMenu: View {
  @EnvironmentObject var melo: Melo
  @AppStorage("meloAI") private var keuze = "automatisch"
#if canImport(MLXLLM)
  @ObservedObject private var gemma = Gemma.gedeeld
  @ObservedObject private var phi = Gemma.wiskunde
  @ObservedObject private var kiezer = Kiezer.gedeeld
#endif
  var body: some View {
#if canImport(MLXLLM)
    Menu {
      ForEach(MeloAI.allCases, id: \.self) { ai in
        Button { kies(ai) } label: { vink(huidig == ai, SpecialistenKeuze.naam(ai) + (staat(ai) ? "" : L(" (ophalen…)", " (download…)"))) }
      }
    } label: { etiket }
    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    .help(L("Welke AI Melo gebruikt. Automatisch kiest per vraag. Alles draait op deze Mac.", "Which AI Melo uses. Automatic picks per question. Everything runs on this Mac."))
#else
    etiket.help(L("De AI van Apple, op deze Mac.", "Apple’s AI, on this Mac."))
#endif
  }
#if canImport(MLXLLM)
  private var huidig: MeloAI { MeloAI(rawValue: keuze) ?? .automatisch }
  /// Staat de specialist voor deze keuze op deze Mac?
  private func staat(_ ai: MeloAI) -> Bool {
    switch ai { case .gemma: return gemma.opgehaald; case .wiskunde: return phi.opgehaald; default: return true }
  }
  private func kies(_ ai: MeloAI) {
    if staat(ai) { keuze = ai.rawValue; if ai != .apple, gemma.opgehaald { gemma.laad() } }
    else { UserDefaults.standard.set(InstOnderdeel.ai.rawValue, forKey: "instOnderdeel"); melo.keuze = .instellingen }
  }
  var naam: String {
    let n = SpecialistenKeuze.naam(huidig)
    // Bij Automatisch: wie de laatste vraag deed, zodat je ziet wat er gebeurde.
    if huidig == .automatisch, let r = kiezer.laatste { return n + " · " + r.naam }
    return n
  }
#else
  var naam: String { "Apple Intelligence" }
#endif
  var etiket: some View {
    HStack(spacing: Ruimte.tegen) {
      Image(systemName: "bolt.fill").font(.system(size: 10))
      // Geen modelnaam meer (15 nov: minimale tekst, en geen claim over het model die per bouw anders is). De keuze staat in
      // het menu erachter (met MLX) en in Instellingen › AI.
      Text(L("op deze Mac", "on this Mac")).foregroundStyle(.secondary)
#if canImport(MLXLLM)
      Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary)
#endif
    }
    .font(.system(size: 12.5))
    .contentShape(Rectangle())
  }
  @ViewBuilder func vink(_ aan: Bool, _ t: String) -> some View {
    if aan { Label(t, systemImage: "checkmark") } else { Text(t) }
  }
}

/// De ronde blauwe knop rechts in de invoer. Leeg veld: praten met Melo (zoals de spraakknop van Codex; Spraak.swift). Met tekst
/// of een bijlage: versturen. Terwijl Melo antwoordt: stoppen.
struct RondeKnop: View {
  @Binding var tekst: String
  let leeg: Bool
  let bezig: Bool
  let actief: Bool
  let kanPraten: Bool
  let stuur: () -> Void
  let stop: () -> Void
  let naSpraak: () -> Void
  @ObservedObject private var spraak = Spraak.gedeeld
  var praat: Bool { spraak.luistert || spraak.laadt || (leeg && !bezig) }
  var body: some View {
    Button {
      if praat {
        if spraak.luistert { spraak.stop() } else { Task { await spraak.begin { t in tekst = t; naSpraak() } } }
      } else if bezig { stop() } else { stuur() }
    } label: {
      Image(systemName: icoon)
        .font(.system(size: 13, weight: .bold))
        .symbolEffect(.variableColor.iterative, isActive: spraak.luistert && !Beweging.rustig)
        .foregroundStyle(Color(nsColor: .windowBackgroundColor))
        .frame(width: 32, height: 32)
        // 29 nov (canvas v106): een ronde zwarte knop, alleen het golfje of de pijl.
        .background(aan ? Color(hex: 0x1D1D1F) : Color(hex: 0x1D1D1F).opacity(0.3), in: Circle())
        .contentShape(Circle())
    }
    .buttonStyle(.plain).disabled(!aan)
    .onChange(of: spraak.tekst) { _, t in if spraak.luistert, PraatGesprek.gedeeld.stand == .uit { tekst = t } }
    .alert(spraak.fout ?? "", isPresented: Binding(get: { spraak.fout != nil }, set: { if !$0 { spraak.fout = nil } })) { Button("OK") {} }
    .help(hulp).accessibilityLabel(hulp)
    .animation(Beweging.snel, value: praat)
  }
  var aan: Bool { praat ? (kanPraten || spraak.luistert) : actief }
  var icoon: String {
    if spraak.laadt { return "arrow.down" }
    if praat { return "waveform" }
    return bezig ? "stop.fill" : "arrow.up"
  }
  var hulp: String {
    if spraak.luistert { return L("Klik om te versturen", "Click to send") }
    if praat { return spraak.fout ?? L("Praat met Melo.", "Talk to Melo.") }
    return bezig ? L("Stop", "Stop") : L("Versturen (↩)", "Send (↩)")
  }
}
