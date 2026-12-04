// Doorwerken op de achtergrond (12 nov 2026, iOS 26, BGContinuedProcessingTask): begint Melo aan een lange klus waar jij om
// vroeg (een document of lange brief, een moeilijke vraag) en ga je naar een andere app, dan werkt Melo door
// met een voortgangsbalk van iOS, met de GPU als dit toestel en Melo dat mogen. Alleen voor klussen die jij zelf startte
// (regel van Apple); Melo begint nooit uit zichzelf een achtergrondklus.
// Dit bestand: wanneer wel, met welke middelen, en de voortgang. Alleen Foundation, te toetsen op de Mac
// (toets-doorwerken.sh). De iOS-kant: App/Doorwerken.swift.
import Foundation

enum DoorwerkenRegels {
  /// BGTaskSchedulerPermittedIdentifiers: "eu.kamelo.melo.doorwerken.*"; elke klus krijgt er een eigen achtervoegsel.
  static let voorvoegsel = "eu.kamelo.melo.doorwerken"

  enum Soort: String, Sendable { case antwoord, document, ophalen }

  /// De naam van één klus: voorvoegsel en één deel met soort en een stukje id (alleen letters en cijfers, geen punt), zoals
  /// het voorbeeld van Apple ("com.foo.MyApplication.continuedProcessingTask.HD830D"). Elke klus meldt zich met precies deze
  /// naam aan vlak voor het indienen (App/Doorwerken.swift): een handler op "….doorwerken.*" vindt iOS 26 niet bij een
  /// ingediende naam, en dan stopt submit de app ("No launch handler registered", 14 nov: zo sloot een klus Melo).
  static func identifier(_ soort: Soort, id: UUID) -> String {
    voorvoegsel + "." + soort.rawValue + id.uuidString.replacingOccurrences(of: "-", with: "").prefix(12)
  }

  /// Past deze naam onder "eu.kamelo.melo.doorwerken.*" in Info.plist? Eén deel na het voorvoegsel, alleen letters en cijfers.
  static func past(_ identifier: String) -> Bool {
    guard identifier.hasPrefix(voorvoegsel + ".") else { return false }
    let rest = identifier.dropFirst(voorvoegsel.count + 1)
    return !rest.isEmpty && rest.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
  }

  /// Is dit een klus om door te laten werken? Alleen wat jij startte, en alleen wat lang duurt: een gewone vraag is klaar
  /// voordat je van app wisselt, en elke keer een balk van iOS zou alleen storen.
  static func magDoorwerken(soort: Soort, doorGebruiker: Bool, moeilijk: Bool = false) -> Bool {
    guard doorGebruiker else { return false }
    switch soort {
    case .document, .ophalen: return true   // ophalen (23 nov): het model, na jouw tik in de eerste start
    case .antwoord: return moeilijk
    }
  }

  enum Middelen: Equatable, Sendable { case gpu, gewoon, niet }

  /// Welke middelen vragen. Het eigen model (MLX) rekent op de GPU: zonder GPU op de achtergrond zou iOS het stoppen, dan
  /// liever niet doorwerken (de klus loopt gewoon door zolang Melo vooraan staat). De AI van Apple rekent buiten Melo om.
  static func middelen(gebruiktGPU: Bool, gpuOpToestel: Bool, gpuRecht: Bool) -> Middelen {
    guard gebruiktGPU else { return .gewoon }
    return gpuOpToestel && gpuRecht ? .gpu : .niet
  }

  /// Voortgang voor iOS: hoeveel tekens er al zijn van wat er ongeveer komt. Nooit 100 % voordat de klus echt klaar is
  /// (dan zou iOS hem als klaar zien), en altijd een beetje vooruit, zodat iOS hem niet als vastgelopen stopt.
  static func voortgang(tekens: Int, verwacht: Int, klaar: Bool) -> (gedaan: Int64, totaal: Int64) {
    let totaal: Int64 = 1000
    if klaar { return (totaal, totaal) }
    guard verwacht > 0 else { return (0, totaal) }
    let deel = min(0.95, Double(max(0, tekens)) / Double(verwacht))
    return (Int64(deel * Double(totaal)), totaal)
  }

  /// Ongeveer hoeveel tekens een antwoord wordt (voor de balk): een document korter samengevat.
  static func verwacht(_ soort: Soort) -> Int {
    switch soort { case .antwoord: 1800; case .document: 1400; case .ophalen: 1000 }   // ophalen: promille
  }
}
