// Wat er bij een antwoord over internet ging (12 nov 2026: onder het invoerveld "● Op deze iPhone · niets verstuurd",
// maar "nooit niets verstuurd zeggen als er iets verstuurd is"). De app noteert elk verzoek naar buiten met de tijd:
// - VerstuurdWaarnemer ziet elk verzoek van URLSession.shared en van de eigen sessies (zoeken, nieuws, openingstijden, vluchten,
//   WhatsApp): die zetten hem in hun protocolClasses. Hij beantwoordt zelf niets (canInit geeft false).
// - Kaarten en Weer van Apple lopen niet via URLSession: daar staat Verstuurd.noteer bij de aanroep (App) of
//   Koppelingen.opInternet (Gedeeld, zodat de toetsen zonder dit bestand blijven bouwen).
// Chat kijkt na elk antwoord wat er tussen de vraag en het einde van het antwoord genoteerd is (Chat.internetBij).
// Het downloaden van een AI-model of een stem telt niet: daar gaat niets van jou mee.
import Foundation
import SwiftUI
import os

enum Verstuurd {
  enum Soort: Int, Comparable, Sendable {
    /// Iets opgehaald: het weer, een route, een station, een nieuwsbericht.
    case ophalen = 1
    /// Een zoekopdracht op het web (DuckDuckGo of de zoekrelay).
    case zoek = 2
    static func < (a: Soort, b: Soort) -> Bool { a.rawValue < b.rawValue }
  }

  private static let log = OSAllocatedUnfairLock<[(tijd: Date, soort: Soort)]>(initialState: [])

  static func noteer(_ s: Soort, op tijd: Date = Date()) {
    log.withLock { l in
      l.append((tijd, s))
      // Alleen het laatste uur bewaren: een antwoord duurt hooguit een paar minuten.
      if l.count > 200 { l.removeFirst(l.count - 200) }
    }
  }

  /// Het zwaarste dat tussen `van` en `tot` naar buiten ging (zoeken boven ophalen), of nil als er niets ging.
  static func tussen(_ van: Date, _ tot: Date = Date()) -> Soort? {
    log.withLock { l in l.filter { $0.tijd >= van && $0.tijd <= tot }.map(\.soort).max() }
  }

  /// Een verzoek naar dit adres: wat voor soort, of nil als het niet meetelt (een model of stem downloaden).
  static func soort(_ url: URL?) -> Soort? {
    guard let url, let host = url.host()?.lowercased(), url.scheme?.hasPrefix("http") == true else { return nil }
    let downloads = ["huggingface.co", "hf.co", "cdn-lfs", "xethub", "githubusercontent.com"]
    if downloads.contains(where: { host.contains($0) }) { return nil }
    if host.contains("duckduckgo") { return .zoek }
    if host == "zoek.kamelo.eu", url.path().hasSuffix("/zoek") { return .zoek }
    return .ophalen
  }

  /// De regel onder het invoerveld in een gesprek. `soort` nil met `bekend` = niets verstuurd; zonder `bekend` (een oud,
  /// heropend gesprek zonder notitie) zegt de regel alleen waar Melo draait, zonder te beloven dat er niets ging.
  static func regel(_ soort: Soort?, bekend: Bool) -> String {
    switch soort {
    case .zoek: return L("Zoekopdracht via internet", "Searched via the internet", "Suche über das Internet")
    case .ophalen: return L("Opgehaald via internet", "Fetched via the internet", "Über das Internet abgerufen")
    case nil:
      return bekend ? L("Op deze iPhone · niets verstuurd", "On this iPhone · nothing sent", "Auf diesem iPhone · nichts gesendet")
                    : L("Op deze iPhone", "On this iPhone", "Auf diesem iPhone")
    }
  }
}

/// Ziet elk verzoek naar buiten en noteert het; beantwoordt zelf nooit iets.
final class VerstuurdWaarnemer: URLProtocol {
  override class func canInit(with request: URLRequest) -> Bool {
    if let s = Verstuurd.soort(request.url) { Verstuurd.noteer(s) }
    return false
  }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {}
  override func stopLoading() {}

  /// Eén keer bij het starten (App.swift): URLSession.shared en de Kaarten-/Weer-haak van Gedeeld/Koppelingen.swift.
  static func start() {
    URLProtocol.registerClass(VerstuurdWaarnemer.self)
    Koppelingen.opInternet = { Verstuurd.noteer(.ophalen) }
  }
}

extension URLSessionConfiguration {
  /// Een eigen sessie die de waarnemer meeneemt (zoeken, nieuws, openingstijden, vluchten).
  func metWaarnemer() -> URLSessionConfiguration {
    protocolClasses = [VerstuurdWaarnemer.self] + (protocolClasses ?? [])
    return self
  }
}

extension Verstuurd {
  /// Wat de stappen van bewaarde antwoorden zeggen (Gedeeld/Stappen.swift): zoeken, koppelingen en diensten gaan naar buiten.
  static func uitStappen(_ verslagen: [StappenVerslag]) -> Soort? {
    let tools = verslagen.flatMap(\.stappen).map(\.tool)
    if tools.contains("zoek") { return .zoek }
    if tools.contains(where: { $0 == "connectors" || $0.hasPrefix("mcp_") }) { return .ophalen }
    return nil
  }
}

/// De regel onder het invoerveld in een gesprek: een groen stipje met "Op deze iPhone · niets verstuurd", of eerlijk
/// "Zoekopdracht via internet" / "Opgehaald via internet" (dan een blauw stipje). Kijkt elke twee seconden opnieuw: een
/// zoekopdracht kan ook na een tik op een kaart gebeuren.
struct VerstuurdRegel: View {
  let van: Date?
  let vanafBegin: Bool
  let stappen: [StappenVerslag]
  var body: some View {
    TimelineView(.periodic(from: .now, by: 2)) { _ in
      let soort = max(van.flatMap { Verstuurd.tussen($0) }, Verstuurd.uitStappen(stappen))
      let tekst = Verstuurd.regel(soort, bekend: vanafBegin && van != nil)
      HStack(spacing: 6) {
        Circle().fill(soort == nil ? StartKleur.groen : StartKleur.blauw).frame(width: 7, height: 7)
          .background(Circle().fill((soort == nil ? StartKleur.groen : StartKleur.blauw).opacity(0.2)).frame(width: 13, height: 13))
        Text(tekst).font(.system(size: meeschalend(12.5), weight: .medium)).foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity)
      .padding(.top, 2).padding(.bottom, 4)
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier("verstuurdRegel")
    }
  }
}

private func max(_ a: Verstuurd.Soort?, _ b: Verstuurd.Soort?) -> Verstuurd.Soort? {
  switch (a, b) {
  case let (x?, y?): return Swift.max(x, y)
  default: return a ?? b
  }
}
