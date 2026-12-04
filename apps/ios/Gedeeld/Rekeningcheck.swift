// Nep-rekening (28 nov 2026, pen test "ja fix alles"). Een oplichter stuurt een echte rekening na, maar met zijn eigen IBAN.
// Melo onthoudt per afzenderdomein welke rekeningnummers het eerder zag. Een rekening uit mail of een bijlage met een IBAN die
// nieuw is voor die afzender, anders dan de vorige keer, of zonder bekende afzender: een vaste rode waarschuwing boven het
// antwoord, en de melding is nooit Time Sensitive (Dringend geeft dan geen .betaaltermijn).
// Bewaard versleuteld in Kluis.map (rekeningen.kamelo), zoals de andere bestanden: de app geeft de opslag mee (App.swift).
// Alleen Foundation. Toets: sh toets-rekeningcheck.sh.
import Foundation

final class Rekeningcheck: @unchecked Sendable {
  enum Uitslag: String, Equatable, Sendable { case bekend, nieuw, anders, onbekendeAfzender }

  /// Lezen en schrijven van het bestand (versleuteld door de app). In een toets: in het geheugen.
  struct Opslag: Sendable {
    var lees: @Sendable () -> Data?
    var schrijf: @Sendable (Data) -> Void
    static func geheugen() -> Opslag {
      final class Doos: @unchecked Sendable { var d: Data? }
      let b = Doos()
      return Opslag(lees: { b.d }, schrijf: { b.d = $0 })
    }
  }

  /// Per afzenderdomein: de rekeningnummers in volgorde (de laatste is die van de vorige keer), met wanneer Melo hem voor het
  /// eerst zag. Pas na `wacht` telt een nummer als bekend: wie twee keer naar dezelfde nep-rekening vraagt, ziet de
  /// waarschuwing ook de tweede keer.
  struct Gezien: Codable, Equatable { var iban: String; var eerst: Date }
  private var gezien: [String: [Gezien]]
  static let wacht: TimeInterval = 7 * 86400
  private let opslag: Opslag
  private let slot = NSLock()
  init(opslag: Opslag) {
    self.opslag = opslag
    gezien = opslag.lees().flatMap { try? JSONDecoder().decode([String: [Gezien]].self, from: $0) } ?? [:]
  }
  nonisolated(unsafe) static var gedeeld = Rekeningcheck(opslag: .geheugen())

  /// Het domein van een afzender ("Vattenfall <factuur@mail.vattenfall.nl>" wordt "vattenfall.nl"). Nil: geen adres.
  static func domein(_ afzender: String) -> String? {
    let t = Herkomst.normaal(afzender).lowercased()
    guard let r = t.range(of: #"[a-z0-9._%+\-]+@([a-z0-9\-]+\.)+[a-z]{2,}"#, options: .regularExpression) else { return nil }
    let host = t[r].split(separator: "@").last.map(String.init) ?? ""
    let delen = host.split(separator: ".")
    // Twee laatste delen (mail.vattenfall.nl wordt vattenfall.nl); bij co.uk en dergelijke drie.
    let n = delen.count >= 3 && ["co", "com", "org", "net", "gov", "ac"].contains(String(delen[delen.count - 2])) ? 3 : 2
    return delen.suffix(n).joined(separator: ".")
  }
  static func normaalIBAN(_ s: String) -> String { s.uppercased().filter { $0.isLetter || $0.isNumber } }

  /// Kijk en onthoud: wat is deze IBAN voor deze afzender?
  func kijk(iban: String, afzender: String?, nu: Date = Date()) -> Uitslag {
    let i = Self.normaalIBAN(iban)
    guard let d = afzender.flatMap(Self.domein) else { return .onbekendeAfzender }
    return slot.withLock {
      let lijst = gezien[d] ?? []
      let oud = lijst.first { $0.iban == i }
      let u: Uitslag = oud.map { nu.timeIntervalSince($0.eerst) < Self.wacht } ?? true ? .nieuw : lijst.last?.iban == i ? .bekend : .anders
      var nieuw = lijst.filter { $0.iban != i }; nieuw.append(oud ?? Gezien(iban: i, eerst: nu))
      gezien[d] = Array(nieuw.suffix(10))
      if let data = try? JSONEncoder().encode(gezien) { opslag.schrijf(data) }
      return u
    }
  }

  /// Moet Melo waarschuwen?
  static func waarschuwt(_ u: Uitslag) -> Bool { u != .bekend }

  /// De afzender uit een mail zoals Melo hem las ("From: …" of "Van: …"), of nil (een foto, een pdf).
  static func afzender(in tekst: String) -> String? {
    for regel in tekst.split(separator: "\n").prefix(12) {
      let r = regel.trimmingCharacters(in: .whitespaces)
      for kop in ["From:", "Van:", "Von:", "De :", "Da:"] where r.hasPrefix(kop) { return String(r.dropFirst(kop.count)).trimmingCharacters(in: .whitespaces) }
    }
    return nil
  }

  static var zin: String {
    L("Dit rekeningnummer ken ik niet van deze afzender. Controleer het bij het bedrijf zelf, niet via deze mail.",
      "I don't know this account number from this sender. Check it with the company itself, not through this email.",
      "Diese Kontonummer kenne ich von diesem Absender nicht. Prüfe sie beim Unternehmen selbst, nicht über diese E-Mail.")
  }
}
