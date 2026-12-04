// Welke toets je vasthoudt om te dicteren, en wanneer dat begint, stopt of niet telt (9 nov 2026, "dicteer overal",
// Dicteren.swift). Los bestand zonder AppKit, zodat toets-dicteren.sh het zonder de app kan toetsen.
// - Fn (🌐) is de standaard, zoals Granola en Wispr Flow. Rechter ⌥ en rechter ⌘ zijn er voor toetsenborden zonder Fn, of als
//   macOS zelf iets met Fn doet. We kijken naar de toets zelf (keycode) én de vlag van precies die toets (links of rechts),
//   zodat linker ⌥ of linker ⌘ nooit dicteren start.
// - Korter dan 0,3 s vastgehouden: een gewone tik, niets doen. Een andere toets erbij (Fn+F5, Fn+pijl, rechter ⌥+e, ⌘C):
//   dan wilde je een toetscombinatie, dus stil afbreken.
import CoreGraphics

enum DicteerToets: String, CaseIterable, Sendable {
  case fn, rechterOption, rechterCommand, uit

  static let instelling = "dicteerToets"
  /// Fn tenzij je iets anders kiest (9 nov: "zet de shortcut key op fn key"). Bij de eerste start vraagt macOS om de
  /// rechten (Dicteren.swift).
  static let standaard = DicteerToets.fn

  /// kVK_Function, kVK_RightOption, kVK_RightCommand (Carbon, HIToolbox/Events.h).
  var keycode: Int64? {
    switch self {
    case .fn: 63
    case .rechterOption: 61
    case .rechterCommand: 54
    case .uit: nil
    }
  }

  /// De vlag van precies deze toets: Fn heeft er één, rechter ⌥/⌘ hebben een eigen bit (NX_DEVICERALTKEYMASK 0x40,
  /// NX_DEVICERCMDKEYMASK 0x10), los van de algemene ⌥/⌘.
  func ingedrukt(_ vlaggen: UInt64) -> Bool {
    switch self {
    case .fn: vlaggen & CGEventFlags.maskSecondaryFn.rawValue != 0
    case .rechterOption: vlaggen & 0x40 != 0
    case .rechterCommand: vlaggen & 0x10 != 0
    case .uit: false
    }
  }

  /// Andere modifiers die al vastgehouden worden: dan begin je een toetscombinatie, geen dictaat.
  func anderen(_ vlaggen: UInt64) -> Bool {
    var andere: UInt64 = CGEventFlags.maskShift.rawValue | CGEventFlags.maskControl.rawValue
    if self != .rechterOption { andere |= CGEventFlags.maskAlternate.rawValue }
    if self != .rechterCommand { andere |= CGEventFlags.maskCommand.rawValue }
    if self != .fn { andere |= CGEventFlags.maskSecondaryFn.rawValue }
    // Linker ⌥ naast rechter ⌥ (of linker ⌘ naast rechter ⌘): de algemene vlag staat, maar het linker bit ook.
    if self == .rechterOption { andere |= 0x20 }   // NX_DEVICELALTKEYMASK
    if self == .rechterCommand { andere |= 0x08 }  // NX_DEVICELCMDKEYMASK
    return vlaggen & andere != 0
  }
}

/// Twee dictaten kort na elkaar (10 nov). Puur, zodat het te toetsen is (toets-dicteren).
enum DicteerRegels {
  /// Mag een nieuw dictaat beginnen? Ook tijdens "Netjes maken…" van het vorige: anders ging wat je zei verloren.
  static func magBeginnen(opneemt: Bool) -> Bool { !opneemt }
  /// Mag het vorige dictaat het balkje bijwerken of verbergen (klaar, fout)? Niet zolang er al opnieuw wordt opgenomen: dan
  /// verdween "Luistert" midden in je zin.
  static func magBijwerken(opneemt: Bool, nieuweOpname: Bool) -> Bool { nieuweOpname || !opneemt }
}

/// Houdt bij of de toets vastgehouden wordt. Puur: tijden en toetsen gaan erin, een stap komt eruit.
struct DicteerHouder: Sendable {
  enum Stap: Equatable, Sendable { case begin, stop, afbreken }

  var toets: DicteerToets
  /// Minder dan dit vastgehouden: een tik, geen dictaat.
  static let minimaal: Double = 0.3
  private(set) var vast = false
  private(set) var sinds: Double = 0

  init(toets: DicteerToets) { self.toets = toets }

  /// Een modifier ging neer of op (CGEventType.flagsChanged).
  mutating func modifier(keycode: Int64, vlaggen: UInt64, tijd: Double) -> Stap? {
    guard let eigen = toets.keycode else { return nil }
    if keycode == eigen {
      let neer = toets.ingedrukt(vlaggen)
      if neer, !vast {
        guard !toets.anderen(vlaggen) else { return nil }
        vast = true; sinds = tijd
        return .begin
      }
      if !neer, vast {
        vast = false
        return tijd - sinds < Self.minimaal ? .afbreken : .stop
      }
      return nil
    }
    // Een andere modifier erbij terwijl je vasthoudt: een toetscombinatie. Loslaten van een andere telt niet.
    if vast, toets.anderen(vlaggen) { vast = false; return .afbreken }
    return nil
  }

  /// Een gewone toets ging neer (CGEventType.keyDown): tijdens vasthouden is dat een combinatie, dus afbreken.
  mutating func toetsNeer() -> Stap? {
    guard vast else { return nil }
    vast = false
    return .afbreken
  }

  /// Van buiten gestopt (te lang, rechten weg, andere toets gekozen).
  mutating func laatLos() { vast = false }
}

/// Wat er gebeurt met wat je dicteert (9 nov: "ik wil dat de chat automatisch in melo staat en dat er automatisch iets
/// mee gebeurt als ik bijvoorbeeld zeg dat ik om 22:00 naar mijn vriendin moet"). Standaard een vraag aan Melo: een nieuwe
/// chat in het hoofdvenster, meteen verstuurd, met dezelfde tools en kaarten als typen. "Typ waar je bent" plakt de tekst in
/// de app vooraan, zoals Wispr Flow.
enum DicteerDoel: String, CaseIterable, Sendable {
  case melo, typ

  static let instelling = "dicteerDoel"
  static let standaard = DicteerDoel.melo

  /// Wat in UserDefaults staat, of de standaard.
  static func lees(_ waarde: String?) -> DicteerDoel { waarde.flatMap(DicteerDoel.init(rawValue:)) ?? standaard }
}

