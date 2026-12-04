// Is dit een nieuwe installatie? (15 nov 2026, review.) GegevensWissen.naInstalleren haalt bij de eerste start na installeren
// de sleutels van een vorige installatie uit de Sleutelhanger (die blijven staan als je Melo verwijdert). Maar bij een start
// op de achtergrond vóór de eerste ontgrendeling na een herstart zijn UserDefaults en bestanden nog dicht: dan leek een
// bestaande installatie nieuw, en gingen je koppelingen weg. Nu alleen wissen als we het zeker weten:
// - er staat iets van Melo in de Sleutelhanger én we kunnen het lezen (errSecSuccess). Dan is de iPhone sinds de herstart
//   ontgrendeld geweest, dus UserDefaults en bestanden zijn ook open (zelfde beschermingsklasse);
// - niets in de Sleutelhanger (errSecItemNotFound): niets om te wissen, klaar;
// - elke andere uitkomst (op slot, fout) of een map die we niet kunnen lezen: weet niet, dus niets doen en de volgende start
//   opnieuw kijken.
// Zuiver, zodat toets-herinstallatie alle standen nakijkt.
import Foundation
import Security

enum Herinstallatie {
  struct Besluit: Equatable { var wis: Bool; var onthoud: Bool }

  /// - nagekeken: deze installatie keek al eens (UserDefaults).
  /// - sleutels: de uitkomst van SecItemCopyMatching voor de sleutels van Melo.
  /// - sporen: is er iets van een eerdere start (welkom gezien, bestanden in Application Support)? nil = kon het niet lezen.
  static func besluit(nagekeken: Bool, sleutels: OSStatus, sporen: Bool?) -> Besluit {
    if nagekeken { return Besluit(wis: false, onthoud: false) }
    if sleutels == errSecItemNotFound { return Besluit(wis: false, onthoud: true) }
    guard sleutels == errSecSuccess, let sporen else { return Besluit(wis: false, onthoud: false) }
    return Besluit(wis: !sporen, onthoud: true)
  }

  /// De bestanden in een map, of nil als we de map niet konden lezen. Een map die er nog niet is: leeg (nieuw).
  static func inhoud(van pad: String, fm: FileManager = .default) -> [String]? {
    do { return try fm.contentsOfDirectory(atPath: pad) }
    catch let e as NSError where e.domain == NSCocoaErrorDomain && (e.code == NSFileReadNoSuchFileError || e.code == NSFileNoSuchFileError) { return [] }
    catch { return nil }
  }

  /// Staan er sleutels van Melo (deze diensten) in de Sleutelhanger, en kunnen we erbij? Eén "gelukt" wint; anders een
  /// "op slot" of fout; alleen als alles "niet gevonden" zegt: niet gevonden.
  static func sleutelStand(diensten: [String], vraag: (String) -> OSStatus) -> OSStatus {
    let s = diensten.map(vraag)
    if s.contains(errSecSuccess) { return errSecSuccess }
    return s.first { $0 != errSecItemNotFound } ?? errSecItemNotFound
  }
}
