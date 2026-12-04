// Het taakjournaal (17 nov 2026, stap 2 van het ontwerp van de maker): elke taak van begin tot eind, in SQLite op het toestel.
// Een herstart hervat dezelfde taak; succes staat er pas als de dienst het bevestigde (een referentie); een verbroken
// verbinding na versturen wordt "uitkomst onbekend", nooit een tweede poging.
//   - Eén rij per taak: id, soort, toestand, versie en afdruk van het voorstel, vervaltijd, idempotentiesleutel, externe
//     referentie, het voorstel zelf (JSON) en wanneer bijgewerkt. Plus een logboek met elke overgang.
//   - De overgang naar "bezig" is één UPDATE met een voorwaarde (toestand = wacht_op_akkoord en dezelfde afdruk): dubbeltikken
//     of twee uitvoerders tegelijk geeft hooguit één "bezig". De idempotentiesleutel staat erin vóór het verzoek naar de dienst.
//   - Geen wachtwoorden of tokens: die staan in de Sleutelhanger. Op de iPhone met bestandsbescherming (complete) en
//     uitgesloten van back-up en iCloud.
// Alleen Foundation en SQLite3 (in elk Apple-systeem). Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-tafel.sh.
import Foundation
import SQLite3

enum TaakToestand: String, Codable, Sendable, CaseIterable {
  /// Melo stelt één vraag (dag, plaats, welk restaurant).
  case vraagt
  /// Er is een voorstel en een kaart; nog geen tik.
  case wacht_op_akkoord
  /// De uitvoerder is begonnen; de idempotentiesleutel staat vast.
  case bezig
  /// De dienst bevestigde, met een referentie als die er is.
  case bevestigd
  /// Verzonden, maar geen uitsluitsel (verbinding weg). Eerst de status opvragen; nooit opnieuw versturen.
  case uitkomst_onbekend
  /// Een concept is geopend (mail, bericht): jij verstuurt.
  case concept_geopend
  /// De Mac slaapt of is niet bereikbaar.
  case wacht_op_mac
  case mislukt, geannuleerd
  /// Het aanbod veranderde (ander tijdslot, bedrag): de kaart is verouderd, er komt een nieuwe.
  case verouderd

  var klaar: Bool { [.bevestigd, .mislukt, .geannuleerd, .verouderd, .concept_geopend].contains(self) }
}

struct JournaalTaak: Equatable, Sendable {
  var id: String
  var soort: String
  var toestand: TaakToestand
  var versie: Int
  var afdruk: String
  var vervalt: Date?
  var sleutel: String?
  var extern: String?
  var voorstel: Data?
  var reden: String?
  var bijgewerkt: Date
}

final class Taakjournaal: @unchecked Sendable {
  enum Fout: Error, Equatable { case openen(String), sql(String) }
  private var db: OpaquePointer?
  private let slot = NSLock()
  let url: URL

  static var standaardURL: URL { URL.applicationSupportDirectory.appending(path: "Melo/taken.sqlite") }

  init(url: URL = Taakjournaal.standaardURL) throws {
    self.url = url
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK else {
      throw Fout.openen(String(cString: sqlite3_errmsg(db)))
    }
    try voer("PRAGMA journal_mode=DELETE")   // geen losse -wal-bestanden naast de beschermde database
    try voer("""
      CREATE TABLE IF NOT EXISTS taak(id TEXT PRIMARY KEY, soort TEXT NOT NULL, toestand TEXT NOT NULL, versie INTEGER NOT NULL,
        afdruk TEXT NOT NULL, vervalt REAL, sleutel TEXT, extern TEXT, voorstel BLOB, reden TEXT, bijgewerkt REAL NOT NULL);
      CREATE TABLE IF NOT EXISTS logboek(taak TEXT NOT NULL, op REAL NOT NULL, van TEXT, naar TEXT NOT NULL, reden TEXT);
      """)
    bescherm()
  }
  deinit { sqlite3_close(db) }

  /// Bestandsbescherming en geen back-up (strikt lokaal).
  private func bescherm() {
    var u = url
    var w = URLResourceValues(); w.isExcludedFromBackup = true
    try? u.setResourceValues(w)
    #if os(iOS)
    try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: url.path)
    #endif
  }

  // MARK: schrijven

  /// Een nieuwe taak, of een nieuwe versie van het voorstel (een nieuwe kaart). Een taak die al bezig of klaar is, verandert niet.
  @discardableResult
  func zet(_ v: Actievoorstel, nu: Date = Date()) throws -> Bool {
    let data = try JSONEncoder().encode(v)
    return try slot.withLock {
      if let oud = try leesZonderSlot(v.taakID), [.bezig, .bevestigd, .uitkomst_onbekend].contains(oud.toestand) { return false }
      try stap("""
        INSERT INTO taak(id, soort, toestand, versie, afdruk, vervalt, voorstel, bijgewerkt) VALUES(?,?,?,?,?,?,?,?)
        ON CONFLICT(id) DO UPDATE SET toestand=excluded.toestand, versie=excluded.versie, afdruk=excluded.afdruk,
          vervalt=excluded.vervalt, voorstel=excluded.voorstel, reden=NULL, bijgewerkt=excluded.bijgewerkt
        """, [.t(v.taakID), .t(v.soort.rawValue), .t(TaakToestand.wacht_op_akkoord.rawValue), .i(v.versie), .t(v.afdruk),
              .r(v.vervalt.timeIntervalSince1970), .b(data), .r(nu.timeIntervalSince1970)])
      try log(v.taakID, van: nil, naar: .wacht_op_akkoord, reden: "voorstel v\(v.versie)", nu: nu)
      return true
    }
  }

  /// Een vraag terug, zonder voorstel.
  func vraag(_ id: String, soort: String, tekst: String, nu: Date = Date()) throws {
    try slot.withLock {
      try stap("""
        INSERT INTO taak(id, soort, toestand, versie, afdruk, reden, bijgewerkt) VALUES(?,?,?,0,'',?,?)
        ON CONFLICT(id) DO UPDATE SET toestand=excluded.toestand, reden=excluded.reden, bijgewerkt=excluded.bijgewerkt
        """, [.t(id), .t(soort), .t(TaakToestand.vraagt.rawValue), .t(tekst), .r(nu.timeIntervalSince1970)])
      try log(id, van: nil, naar: .vraagt, reden: tekst, nu: nu)
    }
  }

  /// De enige weg naar "bezig": alleen vanuit wacht_op_akkoord, met dezelfde afdruk. True = deze aanroep mag versturen.
  func begin(_ id: String, afdruk: String, sleutel: String, nu: Date = Date()) throws -> Bool {
    try slot.withLock {
      try stap("UPDATE taak SET toestand=?, sleutel=?, bijgewerkt=? WHERE id=? AND toestand=? AND afdruk=?",
               [.t(TaakToestand.bezig.rawValue), .t(sleutel), .r(nu.timeIntervalSince1970), .t(id), .t(TaakToestand.wacht_op_akkoord.rawValue), .t(afdruk)])
      guard sqlite3_changes(db) == 1 else { return false }
      try log(id, van: .wacht_op_akkoord, naar: .bezig, reden: nil, nu: nu)
      return true
    }
  }

  /// Een overgang. Alleen toegestane overgangen; anders false.
  @discardableResult
  func naar(_ id: String, _ t: TaakToestand, extern: String? = nil, reden: String? = nil, nu: Date = Date()) throws -> Bool {
    try slot.withLock {
      guard let oud = try leesZonderSlot(id), Self.mag(oud.toestand, t) else { return false }
      try stap("UPDATE taak SET toestand=?, extern=COALESCE(?, extern), reden=?, bijgewerkt=? WHERE id=?",
               [.t(t.rawValue), extern.map { .t($0) } ?? .null, reden.map { .t($0) } ?? .null, .r(nu.timeIntervalSince1970), .t(id)])
      try log(id, van: oud.toestand, naar: t, reden: reden, nu: nu)
      return true
    }
  }

  /// Welke overgangen kunnen. Een bevestigde taak gaat nergens meer heen; uitkomst onbekend alleen naar bevestigd of mislukt
  /// (na het opvragen van de status), nooit terug naar bezig.
  static func mag(_ van: TaakToestand, _ naar: TaakToestand) -> Bool {
    switch (van, naar) {
    case (.vraagt, .wacht_op_akkoord), (.vraagt, .geannuleerd), (.vraagt, .mislukt): true
    case (.wacht_op_akkoord, .geannuleerd), (.wacht_op_akkoord, .verouderd), (.wacht_op_akkoord, .wacht_op_mac),
         (.wacht_op_akkoord, .concept_geopend), (.wacht_op_akkoord, .mislukt): true
    case (.wacht_op_mac, .wacht_op_akkoord), (.wacht_op_mac, .geannuleerd): true
    case (.bezig, .bevestigd), (.bezig, .uitkomst_onbekend), (.bezig, .mislukt), (.bezig, .verouderd): true
    case (.uitkomst_onbekend, .bevestigd), (.uitkomst_onbekend, .mislukt): true
    default: false
    }
  }

  // MARK: lezen

  func lees(_ id: String) throws -> JournaalTaak? { try slot.withLock { try leesZonderSlot(id) } }

  /// Wat na een herstart verder moet: alles wat niet klaar is, oudste eerst.
  func open() throws -> [JournaalTaak] {
    try slot.withLock {
      let klaar = TaakToestand.allCases.filter(\.klaar).map { "'\($0.rawValue)'" }.joined(separator: ",")
      return try rijen("SELECT id, soort, toestand, versie, afdruk, vervalt, sleutel, extern, voorstel, reden, bijgewerkt FROM taak WHERE toestand NOT IN (\(klaar)) ORDER BY bijgewerkt", [])
    }
  }

  /// Voor de pagina Agent › Activiteit (28 nov, Muse stap 9): de laatste taken, nieuwste eerst, ook wat klaar is.
  func recent(_ n: Int = 100) throws -> [JournaalTaak] {
    try slot.withLock {
      try rijen("SELECT id, soort, toestand, versie, afdruk, vervalt, sleutel, extern, voorstel, reden, bijgewerkt FROM taak ORDER BY bijgewerkt DESC LIMIT ?", [.i(n)])
    }
  }

  func logboek(_ id: String) throws -> [(van: String?, naar: String)] {
    try slot.withLock {
      var s: OpaquePointer?
      guard sqlite3_prepare_v2(db, "SELECT van, naar FROM logboek WHERE taak=? ORDER BY rowid", -1, &s, nil) == SQLITE_OK else { throw Fout.sql(fout) }
      defer { sqlite3_finalize(s) }
      bind(s, [.t(id)])
      var uit: [(String?, String)] = []
      while sqlite3_step(s) == SQLITE_ROW { uit.append((tekst(s, 0), tekst(s, 1) ?? "")) }
      return uit
    }
  }

  func voorstel(_ id: String) throws -> Actievoorstel? {
    try lees(id)?.voorstel.flatMap { try? JSONDecoder().decode(Actievoorstel.self, from: $0) }
  }

  // MARK: SQLite

  private enum Waarde { case t(String), i(Int), r(Double), b(Data), null }
  private var fout: String { String(cString: sqlite3_errmsg(db)) }
  /// Gegevens wissen (audit 18 nov): alle taken en het logboek weg, ook uit de vrije ruimte van het bestand. Werkt met de
  /// database open, zodat elke plek die dit journaal vasthoudt daarna gewoon leeg verder gaat.
  func wisAlles() throws {
    try slot.withLock { try voer("DELETE FROM logboek; DELETE FROM taak; VACUUM;") }
  }

  private func voer(_ sql: String) throws { guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw Fout.sql(fout) } }
  private static let tijdelijk = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
  private func bind(_ s: OpaquePointer?, _ w: [Waarde]) {
    for (n, x) in w.enumerated() {
      let i = Int32(n + 1)
      switch x {
      case .t(let t): sqlite3_bind_text(s, i, t, -1, Self.tijdelijk)
      case .i(let v): sqlite3_bind_int64(s, i, Int64(v))
      case .r(let v): sqlite3_bind_double(s, i, v)
      case .b(let d): _ = d.withUnsafeBytes { sqlite3_bind_blob(s, i, $0.baseAddress, Int32(d.count), Self.tijdelijk) }
      case .null: sqlite3_bind_null(s, i)
      }
    }
  }
  private func stap(_ sql: String, _ w: [Waarde]) throws {
    var s: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &s, nil) == SQLITE_OK else { throw Fout.sql(fout) }
    defer { sqlite3_finalize(s) }
    bind(s, w)
    guard sqlite3_step(s) == SQLITE_DONE else { throw Fout.sql(fout) }
  }
  private func tekst(_ s: OpaquePointer?, _ k: Int32) -> String? { sqlite3_column_text(s, k).map { String(cString: $0) } }
  private func rijen(_ sql: String, _ w: [Waarde]) throws -> [JournaalTaak] {
    var s: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &s, nil) == SQLITE_OK else { throw Fout.sql(fout) }
    defer { sqlite3_finalize(s) }
    bind(s, w)
    var uit: [JournaalTaak] = []
    while sqlite3_step(s) == SQLITE_ROW {
      let blob: Data? = sqlite3_column_type(s, 8) == SQLITE_NULL ? nil : Data(bytes: sqlite3_column_blob(s, 8), count: Int(sqlite3_column_bytes(s, 8)))
      uit.append(JournaalTaak(id: tekst(s, 0) ?? "", soort: tekst(s, 1) ?? "", toestand: TaakToestand(rawValue: tekst(s, 2) ?? "") ?? .mislukt,
                              versie: Int(sqlite3_column_int64(s, 3)), afdruk: tekst(s, 4) ?? "",
                              vervalt: sqlite3_column_type(s, 5) == SQLITE_NULL ? nil : Date(timeIntervalSince1970: sqlite3_column_double(s, 5)),
                              sleutel: tekst(s, 6), extern: tekst(s, 7), voorstel: blob, reden: tekst(s, 9),
                              bijgewerkt: Date(timeIntervalSince1970: sqlite3_column_double(s, 10))))
    }
    return uit
  }
  private func leesZonderSlot(_ id: String) throws -> JournaalTaak? {
    try rijen("SELECT id, soort, toestand, versie, afdruk, vervalt, sleutel, extern, voorstel, reden, bijgewerkt FROM taak WHERE id=?", [.t(id)]).first
  }
  private func log(_ id: String, van: TaakToestand?, naar: TaakToestand, reden: String?, nu: Date) throws {
    try stap("INSERT INTO logboek(taak, op, van, naar, reden) VALUES(?,?,?,?,?)",
             [.t(id), .r(nu.timeIntervalSince1970), van.map { .t($0.rawValue) } ?? .null, .t(naar.rawValue), reden.map { .t($0) } ?? .null])
  }
}
