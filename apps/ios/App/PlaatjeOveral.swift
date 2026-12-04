// Plaatjes overal in Melo (6 nov 2026: "plaatjes moeten wel voor alles werken"): niet alleen in de chat, ook via Siri,
// Opdrachten, de actieknop en Deel met Melo. Het maken zelf blijft in App/Plaatjes.swift (Image Playground, of het eigen
// beeldmodel); dit bestand brengt de vraag daarheen.
//
// Image Playground werkt alleen met Melo vooraan (ImageCreator.Error.backgroundCreationForbidden). Daarom:
// - "Maak een plaatje met Melo" (MaakPlaatjeIntent) en "Vraag Melo: maak een plaatje van …" (Intenties.swift) halen Melo even
//   naar voren. De chat maakt het plaatje, zoals bij een gewone vraag (je ziet het gebeuren), en de intent krijgt het terug:
//   in Opdrachten als bestand (PNG), in het venster van Siri als kaart.
// - Deel met Melo (Delen/DeelViewController.swift) opent Melo met melo://plaatje. Zo'n link kan elke site of app openen
//   (beveiligingsaudit 5 nov), dus: alleen een plaatje, nooit de chat of het model met tekst uit de link, nooit de stijl foto
//   (het eigen beeldmodel heeft geen eigen filter; Image Playground wel), en hooguit 300 tekens.
import AppIntents
import SwiftUI
import UIKit

/// Een plaatje dat de chat voor een ander maakt (een intent of een link). De chat pakt `verzoek` op (Chat.swift) en meldt
/// de uitkomst met `klaar`. Is de chat er niet binnen 2 seconden (welkomscherm), dan maakt dit het plaatje zelf.
@MainActor final class PlaatjeOpener: ObservableObject {
  static let gedeeld = PlaatjeOpener()
  struct Verzoek: Equatable { let id = UUID(); let vraag: PlaatjeVraag; let tekst: String }
  @Published var verzoek: Verzoek?
  /// Verzoeken die al gemaakt worden. Niet `verzoek = nil` in onReceive: @Published meldt vóór het opslaan, dus dat nil werd
  /// overschreven en het plaatje kwam twee keer (iPhone 15 Pro, 6 nov).
  private var genomen: Set<UUID> = []
  private var wachters: [UUID: (Result<Plaatjes.Gemaakt, Plaatjes.Fout>) -> Void] = [:]

  /// Zet het verzoek klaar voor de chat en wacht op het plaatje.
  func maak(_ v: PlaatjeVraag, tekst: String) async -> Result<Plaatjes.Gemaakt, Plaatjes.Fout> {
    await withCheckedContinuation { c in
      let r = Verzoek(vraag: v, tekst: tekst)
      wachters[r.id] = { c.resume(returning: $0) }
      verzoek = r
      Task { @MainActor in
        try? await Task.sleep(for: .seconds(2))
        guard neem(r.id) else { return }
        Plaatjes.proef("geen chat: zelf maken")
        klaar(r.id, await Plaatjes.maak(v))
      }
    }
  }

  /// Wie het verzoek maakt (de chat, of na 2 seconden dit zelf): true voor de eerste, daarna false.
  func neem(_ id: UUID) -> Bool {
    guard genomen.insert(id).inserted else { return false }
    Task { @MainActor in if verzoek?.id == id { verzoek = nil } }
    return true
  }

  /// Alleen klaarzetten, niet wachten (melo://plaatje uit Deel met Melo).
  func zet(_ v: PlaatjeVraag, tekst: String) { verzoek = Verzoek(vraag: v, tekst: tekst) }

  /// De chat is klaar met verzoek `id`.
  func klaar(_ id: UUID, _ uit: Result<Plaatjes.Gemaakt, Plaatjes.Fout>) { wachters.removeValue(forKey: id)?(uit) }

  /// melo://plaatje?wat=…[&prompt=…]: `wat` is wat er in de chat staat ("je tekst" of het onderwerp), `prompt` de Engelse
  /// beschrijving die het deelvenster schreef. Nooit foto, hooguit 300 tekens.
  static func vraag(uit url: URL) -> PlaatjeVraag? {
    guard url.scheme == "melo", url.host == "plaatje" else { return nil }
    let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
    func waarde(_ n: String) -> String? {
      q.first { $0.name == n }?.value.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300)) }.flatMap { $0.isEmpty ? nil : $0 }
    }
    guard let wat = waarde("wat") else { return nil }
    let stijl: PlaatjeVraag.Stijl = switch waarde("stijl") { case "schets": .schets; case "animatie": .animatie; default: .illustratie }
    return PlaatjeVraag(onderwerp: wat, stijl: stijl, prompt: waarde("prompt"))
  }

  /// De vraag zoals hij in de chat komt.
  static func tekst(_ v: PlaatjeVraag) -> String {
    L("Maak een plaatje van \(v.onderwerp)", "Make a picture of \(v.onderwerp)", "Mach ein Bild von \(v.onderwerp)")
  }

  static let naarVoren = L("Melo opent even: plaatjes maakt je iPhone alleen met de app vooraan.",
                           "Melo opens for a moment: your iPhone only makes pictures with the app in front.",
                           "Melo öffnet sich kurz: Dein iPhone macht Bilder nur mit der App im Vordergrund.")
  static let nietVoren = L("Plaatjes maak ik alleen met de app Melo open. Open Melo en vraag het daar.",
                           "I can only make pictures with the Melo app open. Open Melo and ask there.",
                           "Bilder mache ich nur mit geöffneter Melo-App. Öffne Melo und frag dort.")

  /// Wacht tot Melo echt vooraan staat (na continueInForeground), hooguit 3 seconden.
  static func wachtTotVoren() async -> Bool {
    for _ in 0..<30 {
      if UIApplication.shared.applicationState == .active { return true }
      try? await Task.sleep(for: .milliseconds(100))
    }
    return UIApplication.shared.applicationState == .active
  }
}

/// De fout die Opdrachten en Siri tonen: de zin van Plaatjes (waarom het niet lukte), zonder "Er is een fout opgetreden".
struct PlaatjeFout: Error, CustomLocalizedStringResourceConvertible {
  let zin: String
  var localizedStringResource: LocalizedStringResource { "\(zin)" }
}

enum PlaatjeStijl: String, AppEnum {
  case animatie, illustratie, schets, foto
  static let typeDisplayRepresentation: TypeDisplayRepresentation = "Style"
  static let caseDisplayRepresentations: [PlaatjeStijl: DisplayRepresentation] = [
    .animatie: "Animation", .illustratie: "Illustration", .schets: "Sketch", .foto: "Photo",
  ]
  var stijl: PlaatjeVraag.Stijl { PlaatjeVraag.Stijl(rawValue: rawValue) ?? .animatie }
}

/// "Maak een plaatje met Melo": voor Siri, de actieknop en Opdrachten. Geeft het plaatje terug als PNG, zodat een opdracht
/// het kan bewaren in Foto's, delen of als achtergrond zetten.
struct MaakPlaatjeIntent: AppIntent {
  static let title: LocalizedStringResource = "Make a picture with Melo"
  // Geen "iPhone" of "Apple" in Siri-teksten: Apple weigert de bouw dan (ITMS-90626, build 39 op 7 nov, eerder 4 en 5).
  static let description = IntentDescription("Melo makes a picture on your phone. Nothing goes to a server. Melo opens for a moment, because pictures are only made with the app in front.")
  /// Begint op de achtergrond (dan zegt iOS niets), en komt naar voren zodra het plaatje gemaakt wordt.
  static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

  @Parameter(title: "Picture of") var onderwerp: String?
  @Parameter(title: "Style") var stijl: PlaatjeStijl?

  static var parameterSummary: some ParameterSummary { Summary("Make a picture of \(\.$onderwerp) in \(\.$stijl)") }

  @MainActor func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> & ProvidesDialog & ShowsSnippetView {
    var wat = (onderwerp ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    if wat.isEmpty {
      wat = try await $onderwerp.requestValue(IntentDialog(stringLiteral: L("Waar wil je een plaatje van?", "What do you want a picture of?", "Wovon möchtest du ein Bild?")))
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    guard !wat.isEmpty else { throw PlaatjeFout(zin: L("Zeg waar je een plaatje van wilt.", "Say what you want a picture of.", "Sag, wovon du ein Bild willst.")) }
    if MeloRegels.zorgNodig(wat) { throw PlaatjeFout(zin: MeloRegels.zorg) }
    // "maak een schets van een kat" werkt ook als onderwerp: dan de stijl en het onderwerp uit de zin.
    var v = PlaatjeVraag.herken(wat) ?? PlaatjeVraag(onderwerp: wat, stijl: .animatie)
    if let stijl { v.stijl = stijl.stijl }
    if UIApplication.shared.applicationState != .active {
      try await continueInForeground(IntentDialog(stringLiteral: PlaatjeOpener.naarVoren), alwaysConfirm: false)
    }
    guard await PlaatjeOpener.wachtTotVoren() else { throw PlaatjeFout(zin: PlaatjeOpener.nietVoren) }
    switch await PlaatjeOpener.gedeeld.maak(v, tekst: PlaatjeOpener.tekst(v)) {
    case .success(let g):
      let data = try Data(contentsOf: g.url)
      let bestand = IntentFile(data: data, filename: g.url.lastPathComponent, type: .png)
      return .result(value: bestand, dialog: IntentDialog(stringLiteral: Plaatjes.klaarZin(v)),
                     view: AntwoordKaart(tekst: Plaatjes.klaarZin(v), foto: UIImage(data: data), knop: "", verder: nil))
    case .failure(.zin(let z)):
      throw PlaatjeFout(zin: z)
    }
  }
}

extension Ingang {
  /// "Vraag Melo: maak een plaatje van …" (VraagMeloIntent): de vraag om een plaatje, of nil. Het vangnet gaat voor.
  static func plaatjeVraag(_ t: String) -> PlaatjeVraag? {
    MeloRegels.zorgNodig(t) ? nil : PlaatjeVraag.herken(t)
  }

  /// Waar geen app naar voren kan komen (een antwoord als tekst, zonder venster): eerlijk zeggen waar het wel kan.
  static let plaatjeInApp = L("Plaatjes maak ik in de app Melo, of met de opdracht \"Maak een plaatje met Melo\". Vraag het daar.",
                              "I make pictures in the Melo app, or with the shortcut \"Make a picture with Melo\". Ask there.",
                              "Bilder mache ich in der Melo-App oder mit dem Kurzbefehl \"Mach ein Bild mit Melo\". Frag dort.")
}

#if DEBUG
/// Proef (alleen Debug, App Store 2.5.19): -plaatjeIntent "<onderwerp>" voert MaakPlaatjeIntent uit zoals Opdrachten dat doet,
/// en schrijft de uitkomst in tmp/plaatje-proef.txt (Plaatjes.proef, met -stuurProef). Siri zelf is niet van buitenaf te sturen.
enum PlaatjeIntentProef {
  @MainActor static func start() async {
    guard let wat = Proef.waarde("-plaatjeIntent") else { return }
    try? await Task.sleep(for: .seconds(3))
    let i = MaakPlaatjeIntent()
    i.onderwerp = wat
    do {
      _ = try await i.perform()
      Plaatjes.proef("intent klaar: PNG terug voor \(wat)")
    } catch let f as PlaatjeFout {
      Plaatjes.proef("intent fout: \(f.zin)")
    } catch {
      Plaatjes.proef("intent fout: \(error)")
    }
  }
}
#endif
