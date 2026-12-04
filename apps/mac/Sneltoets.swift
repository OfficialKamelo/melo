// Eén toets van je vraag af (22 okt 2026, top 5 uit "Wat Melo nog mist"): een sneltoets die overal werkt en het kleine
// vraagvenster opent (VraagVenster.swift). Met RegisterEventHotKey van Carbon: dat heeft geen toegankelijkheidsrechten nodig en
// ziet alleen deze ene toetscombinatie, geen andere toetsen. Standaard ⌃⌥M (naloop 22 okt): met ⌃ erin typt hij geen teken
// (⌥Spatie typt in elke app een harde spatie en is de toets van ChatGPT, Raycast en Alfred), macOS gebruikt hem niet, en M is
// van Melo. Alleen met VoiceOver aan is ⌃⌥M van VoiceOver (naar de menubalk); kies dan een andere. ⌥Spatie blijft een keuze.
// Nooit ⌃Spatie (wisselt de invoerbron), ⌘Spatie (Spotlight), ⌥⌘Spatie (Finder-zoekvenster) of ⌃⌥Spatie (volgende invoerbron).
import SwiftUI
import Carbon.HIToolbox

/// Een toetscombinatie: de toets (Carbon key code) en de modifiers (Carbon: cmdKey, optionKey, controlKey, shiftKey).
struct Toetscombinatie: Equatable, Sendable {
  var toets: UInt32
  var modifiers: UInt32

  /// De vaste keuzes in Instellingen. De eerste is de standaard.
  static let keuzes = ["control+option+m", "control+command+m", "option+space"]
  static let standaard = keuzes[0]

  static let namen: [String: UInt32] = {
    var n: [String: UInt32] = ["space": UInt32(kVK_Space), "spatie": UInt32(kVK_Space), "return": UInt32(kVK_Return), "enter": UInt32(kVK_Return)]
    let letters: [(String, Int)] = [("a", kVK_ANSI_A), ("b", kVK_ANSI_B), ("c", kVK_ANSI_C), ("d", kVK_ANSI_D), ("e", kVK_ANSI_E), ("f", kVK_ANSI_F),
      ("g", kVK_ANSI_G), ("h", kVK_ANSI_H), ("i", kVK_ANSI_I), ("j", kVK_ANSI_J), ("k", kVK_ANSI_K), ("l", kVK_ANSI_L), ("m", kVK_ANSI_M),
      ("n", kVK_ANSI_N), ("o", kVK_ANSI_O), ("p", kVK_ANSI_P), ("q", kVK_ANSI_Q), ("r", kVK_ANSI_R), ("s", kVK_ANSI_S), ("t", kVK_ANSI_T),
      ("u", kVK_ANSI_U), ("v", kVK_ANSI_V), ("w", kVK_ANSI_W), ("x", kVK_ANSI_X), ("y", kVK_ANSI_Y), ("z", kVK_ANSI_Z)]
    for (l, k) in letters { n[l] = UInt32(k) }
    return n
  }()
  static let modNamen: [String: UInt32] = [
    "⌘": UInt32(cmdKey), "cmd": UInt32(cmdKey), "command": UInt32(cmdKey), "⌥": UInt32(optionKey), "option": UInt32(optionKey), "opt": UInt32(optionKey),
    "alt": UInt32(optionKey), "⌃": UInt32(controlKey), "control": UInt32(controlKey), "ctrl": UInt32(controlKey), "⇧": UInt32(shiftKey), "shift": UInt32(shiftKey),
  ]
  /// Wat macOS zelf al gebruikt (of wat botst met typen): die nemen we nooit.
  static let bezetDoorMac: [Toetscombinatie] = [
    .init(toets: UInt32(kVK_Space), modifiers: UInt32(controlKey)),                       // vorige invoerbron
    .init(toets: UInt32(kVK_Space), modifiers: UInt32(controlKey | optionKey)),           // volgende invoerbron
    .init(toets: UInt32(kVK_Space), modifiers: UInt32(cmdKey)),                           // Spotlight
    .init(toets: UInt32(kVK_Space), modifiers: UInt32(cmdKey | optionKey)),               // Finder-zoekvenster
    .init(toets: UInt32(kVK_Space), modifiers: UInt32(cmdKey | controlKey)),              // emoji en symbolen
  ]

  /// "option+space", "⌥Spatie", "⌃⌥M", "Shift + Alt + Space": nil als het geen geldige of een verboden combinatie is.
  /// Minstens één modifier, en ⇧ alleen telt niet (dan typ je gewoon een hoofdletter).
  static func lees(_ s: String) -> Toetscombinatie? {
    var rest = s.lowercased().trimmingCharacters(in: .whitespaces)
    var mods: UInt32 = 0
    // Eerst de tekens ⌘⌥⌃⇧ vooraan, dan woorden met + of spaties ertussen.
    while let c = rest.first, let m = modNamen[String(c)] { mods |= m; rest.removeFirst(); rest = rest.trimmingCharacters(in: .whitespaces) }
    var delen = rest.split { $0 == "+" || $0 == "-" || $0 == " " }.map(String.init)
    guard let laatste = delen.popLast(), let toets = namen[laatste] else { return nil }
    for d in delen { guard let m = modNamen[d] else { return nil }; mods |= m }
    guard mods != 0, mods != UInt32(shiftKey) else { return nil }
    let c = Toetscombinatie(toets: toets, modifiers: mods)
    return bezetDoorMac.contains(c) ? nil : c
  }

  /// Zoals in een menu: ⌃⌥⇧⌘ in de volgorde van Apple, dan de toets ("⌥Spatie", "⌃⌥M").
  var beschrijving: String {
    var t = ""
    if modifiers & UInt32(controlKey) != 0 { t += "⌃" }
    if modifiers & UInt32(optionKey) != 0 { t += "⌥" }
    if modifiers & UInt32(shiftKey) != 0 { t += "⇧" }
    if modifiers & UInt32(cmdKey) != 0 { t += "⌘" }
    if toets == UInt32(kVK_Space) { return t + L("Spatie", "Space") }
    if toets == UInt32(kVK_Return) { return t + "↩" }
    return t + (Self.namen.first { $0.value == toets && $0.key.count == 1 }?.key.uppercased() ?? "?")
  }
}

/// De sneltoets zelf. Eén tegelijk; een nieuwe keuze vervangt de oude.
@MainActor final class Sneltoets: ObservableObject {
  static let shared = Sneltoets()
  static let instelling = "sneltoets"
  /// Wat er gebeurt als je hem indrukt (VraagVenster.wissel).
  var actie: () -> Void = {}
  /// macOS weigerde de combinatie: dan werkt hij niet, en Instellingen zegt dat. Let op: gebruikt een andere app (ChatGPT,
  /// Raycast) dezelfde combinatie, dan meldt macOS dat níét (getest 22 okt: twee programma's kregen allebei "gelukt").
  /// Daarom zijn er drie keuzes in Instellingen.
  @Published private(set) var bezet = false
  @Published private(set) var actief: Toetscombinatie?
  private var ref: EventHotKeyRef?
  private var luisteraar: EventHandlerRef?

  /// Zet de sneltoets uit de instellingen ("uit" = geen).
  func start() {
    let keuze = UserDefaults.standard.string(forKey: Self.instelling) ?? Toetscombinatie.standaard
    zet(keuze == "uit" ? nil : Toetscombinatie.lees(keuze))
  }

  @discardableResult func zet(_ c: Toetscombinatie?) -> OSStatus {
    if let ref { UnregisterEventHotKey(ref); self.ref = nil }
    actief = nil; bezet = false
    guard let c else { return noErr }
    installeerLuisteraar()
    var nieuw: EventHotKeyRef?
    let id = EventHotKeyID(signature: OSType(0x4D454C4F), id: 1)  // 'MELO'
    let s = RegisterEventHotKey(c.toets, c.modifiers, id, GetApplicationEventTarget(), 0, &nieuw)
    if s == noErr { ref = nieuw; actief = c } else { bezet = true }
    return s
  }

  func ingedrukt() { actie() }

  /// Carbon roept dit aan op de hoofdthread. ID 1 is de sneltoets, ID 2 de tijdelijke Esc van het Vraag Melo-vak.
  private func installeerLuisteraar() {
    guard luisteraar == nil else { return }
    var soort = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(GetApplicationEventTarget(), { _, gebeurtenis, _ in
      var id = EventHotKeyID()
      GetEventParameter(gebeurtenis, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                        MemoryLayout<EventHotKeyID>.size, nil, &id)
      MainActor.assumeIsolated { if id.id == 2 { Sneltoets.shared.escActie?() } else { Sneltoets.shared.ingedrukt() } }
      return noErr
    }, 1, &soort, nil, &luisteraar)
  }

  /// Esc voor het Vraag Melo-vak onderaan, dat geen toetsen pakt (je typt verder in je app). Alleen zolang het vak open staat
  /// en Melo niet bezig is; dan gaat Esc niet ook naar de app eronder. Daarna weer weg (VraagVenster.escBijwerken).
  var escActie: (() -> Void)?
  private var escRef: EventHotKeyRef?
  func esc(_ aan: Bool) {
    if aan, escRef == nil {
      installeerLuisteraar()
      var nieuw: EventHotKeyRef?
      if RegisterEventHotKey(UInt32(kVK_Escape), 0, EventHotKeyID(signature: OSType(0x4D454C4F), id: 2), GetApplicationEventTarget(), 0, &nieuw) == noErr { escRef = nieuw }
    } else if !aan, let r = escRef {
      UnregisterEventHotKey(r); escRef = nil
    }
  }
  var escAan: Bool { escRef != nil }
}

/// Instellingen → Algemeen: welke sneltoets het vraagvenster opent.
struct SneltoetsKeuze: View {
  @AppStorage(Sneltoets.instelling) var keuze = Toetscombinatie.standaard
  @ObservedObject var sneltoets = Sneltoets.shared
  var body: some View {
    // Als rij in Instellingen (26 okt): links naam en uitleg, rechts de keuze.
    InstRij(titel: L("Vraag Melo overal", "Ask Melo anywhere"),
            regel: sneltoets.bezet ? L("Deze toets lukte niet. Kies een andere.", "This shortcut didn’t work. Pick another one.")
                                   : L("Opent een klein vraagvenster, in elke app. Doet een andere app iets met deze toets, kies dan een andere.", "Opens a small question window, in any app. If another app uses this shortcut, pick another one.")) {
      Picker(L("Vraag Melo overal", "Ask Melo anywhere"), selection: $keuze) {
        ForEach(Toetscombinatie.keuzes, id: \.self) { k in Text(Toetscombinatie.lees(k)?.beschrijving ?? k).tag(k) }
        Text(L("Uit", "Off")).tag("uit")
      }
      .labelsHidden().fixedSize()
    }
    .onChange(of: keuze) { sneltoets.start() }
  }
}
