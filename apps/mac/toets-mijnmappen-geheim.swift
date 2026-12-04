// Toets: Mijn mappen leest en indexeert geen geheime bestanden (28 nov 2026, Geheimfilter, stap 12b). Een tijdelijke map met
// verzonnen bestanden en een eigen index; geen inbedder (alleen woorden). Raakt geen echte map of index van de gebruiker aan.
import Foundation
import SQLite3
import CryptoKit

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ extra: @autoclosure () -> String = "") {
  if ok { goed += 1 } else { fout += 1; print("✗ \(naam) \(extra())") }
}

@main struct ToetsMijnMappenGeheim {
  static func main() async throws {
    let wortel = FileManager.default.temporaryDirectory.appendingPathComponent("toets-mm-geheim-\(UUID().uuidString)")
    let map = wortel.appendingPathComponent("map")
    try FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: wortel) }
    func zet(_ n: String, _ t: String) throws { try t.write(to: map.appendingPathComponent(n), atomically: true, encoding: .utf8) }
    try zet("password.txt", "gmail: Zomer2026kaas!\nbank: Kaas#4821xyz")
    try zet("notities.txt", "Mijn herstelzin voor de wallet:\nappel boom kaas deur fiets gras huis ijs jas kat lamp maan")
    try zet("sleutel.md", "Zie: ghp_" + "abcdefghijklmnopqrstuvwxyz0123456789 voor de repo")
    try zet("recept.txt", "Bananenbrood met walnoten: drie bananen, bloem en eieren, vijftig minuten bakken.")
    try zet("factuur.txt", "Factuur november: te betalen € 145,00 op NL91 ABNA 0417 1643 00, kenmerk 12345678.")

    let idx = try MijnMappen.Index(pad: wortel.appendingPathComponent("index.sqlite"), inbed: nil, sleutel: SymmetricKey(size: .bits256))
    _ = await idx.werkBij(mappen: [map])
    let alle = await idx.alle()
    func soort(_ n: String) -> String { alle.first { ($0.pad as NSString).lastPathComponent == n }?.soort ?? "?" }
    for n in ["password.txt", "notities.txt", "sleutel.md"] { check(soort(n) == MijnMappen.Index.geheimSoort, "geheim gemarkeerd: \(n)", soort(n)) }
    for n in ["recept.txt", "factuur.txt"] { check(soort(n) == "txt", "gewoon geïndexeerd: \(n)", soort(n)) }
    for w in ["Zomer2026kaas", "walnoten", "ghp_" + "abcdefghijklmnopqrstuvwxyz0123456789", "herstelzin"] {
      let t = await idx.zoek(w, methode: .woorden)
      let verwacht = w == "walnoten"
      check(t.isEmpty != verwacht, "zoeken naar \(w): \(verwacht ? "gevonden" : "niets")", "\(t.map(\.pad))")
    }
    check(await idx.isGeheim(map.appendingPathComponent("notities.txt").standardizedFileURL.path), "isGeheim (inhoud)")
    check(await idx.vind(naam: "password").isEmpty, "vind_bestand toont de geheime niet als leesbaar bestand")

    // Al geïndexeerd vóór het filter (een oude index zonder de vlag): bij de volgende ronde eruit.
    let oud = wortel.appendingPathComponent("oud.sqlite")
    do {
      let i2 = try MijnMappen.Index(pad: oud, inbed: nil)
      _ = await i2.werkBij(mappen: [])
    }
    var db: OpaquePointer?
    sqlite3_open(oud.path, &db)
    let p = map.appendingPathComponent("recept.txt").standardizedFileURL.path
    let w = try FileManager.default.attributesOfItem(atPath: p)
    let datum = (w[.modificationDate] as! Date).timeIntervalSince1970, grootte = (w[.size] as! NSNumber).intValue
    sqlite3_exec(db, "DELETE FROM meta WHERE sleutel = 'geheimfilter'; INSERT INTO bestanden(pad, gewijzigd, grootte, soort) VALUES('\(p)', \(datum), \(grootte), 'txt'); INSERT INTO stukken(bestand, pagina, kop, tekst, vector) VALUES(last_insert_rowid(), 1, X'', CAST('wachtwoord: Geheim123! en pin: 4821' AS BLOB), NULL); INSERT INTO woorden(rowid, tekst, naam) VALUES(last_insert_rowid(), 'wachtwoord Geheim123', 'recept');", nil, nil, nil)
    sqlite3_close(db)
    let i3 = try MijnMappen.Index(pad: oud, inbed: nil)
    check(!(await i3.zoek("Geheim123", methode: .woorden)).isEmpty, "voor de ronde: de oude rij staat erin")
    _ = await i3.werkBij(mappen: [map])
    check((await i3.zoek("Geheim123", methode: .woorden)).isEmpty, "na de ronde: oude geheime rij weg uit de woordenindex")
    check(await i3.isGeheim(p), "na de ronde: oude rij als geheim gemarkeerd")

    // Stap 12e: een bijlage met een geheime naam of inhoud krijgt geen kopie in Melo-map › Bewaard (tijdelijke Melo-map).
    MeloMap.vasteWortel = wortel.appendingPathComponent("melomap")
    check(MeloMapBewaar.gegeven(Data("gmail: Zomer2026kaas!".utf8), naam: "password.txt") == nil, "Bewaard: password.txt niet")
    check(MeloMapBewaar.gegeven(Data("wachtwoord: Zomer2026!\npin: 4821".utf8), naam: "lijstje.txt") == nil, "Bewaard: geheime inhoud niet")
    check(MeloMapBewaar.gegeven(Data("Factuur november, € 145,00".utf8), naam: "factuur.txt") != nil, "Bewaard: gewone factuur wel")
    MeloMap.vasteWortel = nil

    print(fout == 0 ? "✓ mijnmappen-geheim \(goed)/0" : "mijnmappen-geheim \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
