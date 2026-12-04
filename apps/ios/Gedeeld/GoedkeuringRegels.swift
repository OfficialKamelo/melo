// De regels van de goedkeuringskaart (App/Goedkeuring.swift), zonder scherm: welke actie een kaart vraagt, de kop en de
// knoppen. Gelijk met GoedkeuringRegels in Goedkeuring.swift van melo-mac; getoetst in toets-stappen.sh.
import Foundation

enum GoedkeuringSoort: String, Sendable, Equatable {
  case verstuur, verwijder, overschrijf, wijzig
}

enum GoedkeuringRegels {
  /// Wat een actie is. Nil = maken of lezen: geen kaart (de "Doe het"-regel: maken mag, veranderen pas na jouw ja).
  static func soort(_ actie: String) -> GoedkeuringSoort? {
    let a = actie.lowercased()
    func heeft(_ woorden: [String]) -> Bool { woorden.contains { a.contains($0) } }
    if heeft(["verstuur", "stuur", "send", "post", "reply", "beantwoord", "forward", "message", "bericht", "whatsapp", "mail_"]) { return .verstuur }
    if heeft(["verwijder", "delete", "remove", "trash", "prullenbak", "wis", "erase", "destroy", "archive"]) { return .verwijder }
    if heeft(["overschrijf", "overwrite", "replace", "vervang", "update", "write", "edit", "set_"]) { return .overschrijf }
    if heeft(["hernoem", "rename", "verplaats", "move", "wijzig", "change", "modify"]) { return .wijzig }
    return nil
  }

  /// Een tool van een dienst (MCP op de Mac): alleen lezen gaat zonder kaart; al het andere krijgt de kaart.
  static func soort(mcp naam: String, leesAlleen: Bool) -> GoedkeuringSoort? {
    leesAlleen ? nil : (soort(naam) ?? .wijzig)
  }

  static func vraagtKaart(_ actie: String) -> Bool { soort(actie) != nil }

  /// De zinnen van MeloMap (hernoem, verplaats, verwijder, overschrijf); op de zin zelf, want een bestandsnaam kan alles bevatten.
  static func soort(meloMap zin: String) -> GoedkeuringSoort {
    zin.hasSuffix("Prullenbak?") || zin.hasSuffix("Trash?") ? .verwijder
      : zin.hasPrefix("Replace ") || zin.hasSuffix("door de nieuwe versie?") ? .overschrijf : .wijzig
  }

  static func kop(_ s: GoedkeuringSoort) -> String {
    switch s {
    case .verstuur: L("Dit versturen?", "Send this?", "Das senden?")
    case .verwijder: L("Dit verwijderen?", "Delete this?", "Das löschen?")
    case .overschrijf: L("Dit overschrijven?", "Overwrite this?", "Das überschreiben?")
    case .wijzig: L("Dit doen?", "Do this?", "Das machen?")
    }
  }

  // MARK: Nee en Ja (23 nov, bord "Kaart wacht op jouw ja")

  static var nee: String { L("Nee", "No", "Nein") }
  /// Wat Ja doet, staat op de knop.
  static func ja(_ s: GoedkeuringSoort) -> String {
    switch s {
    case .verstuur: L("Ja, verstuur", "Yes, send", "Ja, senden")
    case .verwijder: L("Ja, verwijder", "Yes, delete", "Ja, löschen")
    case .overschrijf: L("Ja, overschrijf", "Yes, overwrite", "Ja, überschreiben")
    case .wijzig: L("Ja, doe het", "Yes, do it", "Ja, mach es")
    }
  }
  static var wacht: String { L("Wacht op jou", "Waiting for you", "Wartet auf dich") }
  static var alles: String { L("Alles", "All", "Alle") }
  static var kiesEerst: String { L("Kies eerst iets", "Choose something first", "Wähle zuerst etwas") }
  /// De kop als vraag: "2 taken afvinken?".
  static func alsVraag(_ t: String) -> String {
    let t = t.trimmingCharacters(in: .whitespaces)
    if t.isEmpty || t.hasSuffix("?") || t.hasSuffix("？") { return t }
    switch MeloTaal.nu {
    case .es: return "¿\(t)?"
    case .fr: return t + "\u{00A0}?"
    case .ja, .zh: return t + "？"
    default: return t + "?"
    }
  }
  /// "2 taken afvinken?" bij elk aantal, en de knop "Ja, 2 taken" die meetelt. De lijsten zijn even lang als het aantal rijen + 1.
  static func vragen(_ n: Int, _ kop: (Int) -> String) -> [String] { (0...max(0, n)).map { alsVraag(kop(max(1, $0))) } }
  enum Ding: Sendable { case taak, bestand, uitnodiging, punt }
  static func jaKnoppen(_ d: Ding, _ n: Int) -> [String] { (0...max(0, n)).map { jaKnop(d, $0) } }
  static func jaKnop(_ d: Ding, _ n: Int) -> String {
    switch d {
    case .taak: n == 0 ? L("Kies eerst een taak", "Choose a task first", "Wähle zuerst eine Aufgabe") : n == 1 ? L("Ja, 1 taak", "Yes, 1 task", "Ja, 1 Aufgabe") : L("Ja, \(n) taken", "Yes, \(n) tasks", "Ja, \(n) Aufgaben")
    case .bestand: n == 0 ? L("Kies eerst een bestand", "Choose a file first", "Wähle zuerst eine Datei") : n == 1 ? L("Ja, 1 bestand", "Yes, 1 file", "Ja, 1 Datei") : L("Ja, \(n) bestanden", "Yes, \(n) files", "Ja, \(n) Dateien")
    case .uitnodiging: n == 0 ? L("Kies eerst een uitnodiging", "Choose an invitation first", "Wähle zuerst eine Einladung") : n == 1 ? L("Ja, 1 uitnodiging", "Yes, 1 invitation", "Ja, 1 Einladung") : L("Ja, \(n) uitnodigingen", "Yes, \(n) invitations", "Ja, \(n) Einladungen")
    case .punt: n == 0 ? kiesEerst : L("Ja, \(n) van de lijst", "Yes, \(n) from the list", "Ja, \(n) aus der Liste")
    }
  }

  // MARK: voorstellen uit tekst van buiten (28 nov 2026, pen test)

  /// De regel op de kaart als het voorstel uit een besmet gesprek komt (er kwam tekst van buiten in).
  static var vanBuitenRegel: String {
    L("Dit voorstel komt uit tekst van buiten. Lees het goed.", "This suggestion comes from outside text. Read it carefully.",
      "Dieser Vorschlag stammt aus fremdem Text. Lies ihn genau.")
  }
  /// Zo lang staat Doe het uit bij een voorstel uit tekst van buiten: eerst lezen, dan tikken.
  static let wachtVanBuiten: Double = 1
  /// Hooguit zoveel kaarten per beurt: een verborgen opdracht kan je niet bedelven onder kaarten tot je er één aantikt.
  static let maxPerBeurt = 3
  struct Teller: Sendable {
    private(set) var n = 0
    mutating func nieuweBeurt() { n = 0 }
    /// Mag er nog een kaart bij? Telt hem mee.
    mutating func neem() -> Bool { n += 1; return n <= maxPerBeurt }
  }
  /// De ontvangers, altijd op de kaart.
  static func aanRegel(_ aan: [String]) -> String? {
    let a = aan.filter { !$0.isEmpty }
    return a.isEmpty ? nil : L("Aan: ", "To: ", "An: ") + a.joined(separator: ", ")
  }

  // MARK: de lijstkaart (15 nov, Robin's test "Archive all newsletters from this month")

  /// De knoppen in de taal van de vraag (`taal`, vastgelegd toen de kaart gemaakt werd), anders die van de app. De kaart zelf
  /// staat buiten de vraag in beeld: zonder dit kwamen "17 emails to Archive" en "Nee / Ja" op één kaart.
  static func knoppen(taal: MeloTaal?, soort: GoedkeuringSoort = .wijzig) -> (nee: String, ja: String, wacht: String, alles: String, kiesEerst: String) {
    MeloTaal.$vraag.withValue(taal) { (nee, ja(soort), wacht, alles, kiesEerst) }
  }

  /// De kop bij zoveel aangevinkte rijen ("16 mails naar Archief" na één vinkje weg). `perAantal[n]` is de kop bij n; zonder
  /// lijst, of buiten de lijst, de vaste kop.
  static func kop(perAantal: [String], aan: Int, vast: String) -> String {
    perAantal.indices.contains(aan) ? perAantal[aan] : vast
  }

  /// Rijen van één afzender op de kaart.
  struct Groep: Hashable, Sendable { var naam: String; var rijen: [Int] }
  /// De rijen per afzender, in de volgorde waarin ze voor het eerst voorkomen. Een lege naam is een eigen groep per rij.
  static func groepen(_ namen: [String]) -> [Groep] {
    var uit: [Groep] = [], plek: [String: Int] = [:]
    for (i, n) in namen.enumerated() {
      if !n.isEmpty, let p = plek[n] { uit[p].rijen.append(i); continue }
      if !n.isEmpty { plek[n] = uit.count }
      uit.append(Groep(naam: n, rijen: [i]))
    }
    return uit
  }
  /// Groeperen loont als een afzender meer dan één rij heeft: "LinkedIn · 5", open te klappen.
  static func groeperen(_ namen: [String]) -> Bool { groepen(namen).contains { $0.rijen.count > 1 } }
  /// "LinkedIn · 5".
  static func groepKop(_ naam: String, _ n: Int) -> String { "\(naam) · \(n)" }
  /// Past de lijst zonder scrollen?
  static func past(rijen: Int, max: Double = 320) -> Bool { Double(rijen) * 56 <= max }
  /// De hoogte van de lijst: alles past tot `max`, daarna scrollen. 56 punten per rij (titel en regel).
  static func lijstHoogte(rijen: Int, max: Double = 320) -> Double { min(max, Double(Swift.max(1, rijen)) * 56) }
}
