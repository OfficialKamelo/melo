// Wacht op jou en Geschiedenis (28 nov 2026, Muse-functies stap 1). Elke kaart die om jouw ja vroeg, en wat je zei: toegestaan,
// geweigerd, verlopen (twee minuten niemand) of teruggezet (Zet terug op de bon). Nieuwste eerst, hooguit 500, versleuteld op
// deze Mac (MuseOpslag.swift). Alleen de kop en de korte regels van de kaart, geen wachtwoorden of inhoud van mails.
// Plus de statusregel naast Melo: "Verbonden", "Is bezig" of "Wacht op jou".
import Foundation
import Combine

struct Beslissing: Codable, Identifiable, Equatable, Sendable {
  enum Uitkomst: String, Codable, Sendable, CaseIterable { case toegestaan, geweigerd, verlopen, teruggezet }
  var id = UUID()
  var op: Date
  var kop: String
  var waar: String = ""
  var wat: String = ""
  var detail: String = ""
  var uitkomst: Uitkomst

  var uitkomstTekst: String {
    switch uitkomst {
    case .toegestaan: L("Toegestaan", "Allowed")
    case .geweigerd: L("Geweigerd", "Denied")
    case .verlopen: L("Verlopen", "Expired")
    case .teruggezet: L("Teruggezet", "Undone")
    }
  }
}

@MainActor final class GoedkeuringLog: ObservableObject {
  static let gedeeld = GoedkeuringLog()
  static let maximum = 500
  @Published private(set) var lijst = MuseLijst<Beslissing>()
  var plek: Bewaarplek<Beslissing> { get { lijst.plek } set { lijst.plek = newValue; lijst.zet(Self.orde(lijst.items)) } }
  init(plek: Bewaarplek<Beslissing> = .geheugen()) { lijst = MuseLijst(plek: plek) }

  /// Nieuwste eerst.
  var items: [Beslissing] { lijst.items }

  static func orde(_ l: [Beslissing]) -> [Beslissing] { Array(l.sorted { $0.op > $1.op }.prefix(maximum)) }

  func voeg(_ b: Beslissing) {
    var b = b
    b.kop = String(b.kop.prefix(200)); b.waar = String(b.waar.prefix(200)); b.wat = String(b.wat.prefix(400)); b.detail = String(b.detail.prefix(1500))
    lijst.zet(Self.orde([b] + lijst.items))
  }
  func wis() { lijst.zet([]) }
}

/// De regel naast Melo in het gesprek.
enum MeloStatus: Equatable, Sendable {
  case verbonden, bezig, wachtOpJou, nietVerbonden
  /// Een kaart die wacht gaat voor alles; dan bezig; dan of de AI klaarstaat.
  static func bepaal(wacht: Bool, bezig: Bool, verbonden: Bool) -> MeloStatus {
    if wacht { return .wachtOpJou }
    if bezig { return .bezig }
    return verbonden ? .verbonden : .nietVerbonden
  }
  var tekst: String {
    switch self {
    case .verbonden: L("Verbonden", "Connected")
    case .bezig: L("Is bezig", "Working")
    case .wachtOpJou: L("Wacht op jou", "Waiting for you")
    case .nietVerbonden: L("Niet verbonden", "Not connected")
    }
  }
}
