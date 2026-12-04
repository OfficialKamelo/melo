// Toets van het journaal van de toets van 1000 (14 nov 2026, Gedeeld/Proefjournaal.swift): maken → in het journaal →
// weghalen → nakijken; een bestaand bestand terug naar de oude inhoud; een momentopname byte voor byte terug; meldingen
// alleen wat erbij kwam; iets wat niet weg kan blijft staan en telt als fout. Op deze Mac, met een nagemaakte wereld en
// echte bestanden in een tijdelijke map. sh toets-journaal.sh
import Foundation

final class NepWereld: Proefjournaal.Wereld, @unchecked Sendable {
  var er: Set<String> = []          // "soort:id" die bestaan
  var meldingenNu: [String] = []
  var weigert: Set<String> = []     // "soort:id" die niet weg willen
  var weggehaald: [String] = []
  func sleutel(_ d: Proefjournaal.Ding) -> String { "\(d.soort.rawValue):\(d.id)" }
  func haalWeg(_ d: Proefjournaal.Ding) async -> Bool {
    let k = sleutel(d); weggehaald.append(k)
    if d.soort == .bestand { try? FileManager.default.removeItem(atPath: d.id); return !FileManager.default.fileExists(atPath: d.id) }
    if d.soort == .melding { meldingenNu.removeAll { $0 == d.id }; return true }
    if weigert.contains(k) { return false }
    er.remove(k); return true
  }
  func bestaat(_ d: Proefjournaal.Ding) async -> Bool {
    if d.soort == .bestand { return FileManager.default.fileExists(atPath: d.id) }
    if d.soort == .melding { return meldingenNu.contains(d.id) }
    return er.contains(sleutel(d))
  }
  func meldingen() async -> [String] { meldingenNu }
}

@main struct ToetsJournaal {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ extra: String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra)") } }

  static func main() async {
    let fm = FileManager.default
    let tmp = fm.temporaryDirectory.appending(path: "toets-journaal-\(UUID().uuidString)", directoryHint: .isDirectory)
    try? fm.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: tmp) }
    let w = NepWereld()

    // 1. Maken → journaal → weghalen → weg. Iets van Robin zelf (niet in het journaal) blijft.
    w.er = ["afspraak:van-robin", "herinnering:van-robin"]
    w.meldingenNu = ["dagstart-robin"]
    var j = Proefjournaal(run: "t1")
    j.meldingenVooraf = await w.meldingen()
    for (s, id) in [(Proefjournaal.Soort.afspraak, "A1"), (.afspraak, "A2"), (.herinnering, "H1"), (.wekker, "W1"), (.gesprek, "G1")] { w.er.insert("\(s.rawValue):\(id)"); j.noteer(s, id) }
    j.noteer(.afspraak, "A1")   // dubbel: één keer
    let nieuw = tmp.appending(path: "Melo/Notities/boodschappen.md")
    try? fm.createDirectory(at: nieuw.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? Data("melk".utf8).write(to: nieuw); j.noteer(.bestand, nieuw.path)
    w.meldingenNu.append("terug-123")   // een melding die de proef liet plannen
    check(j.dingen.count == 6, "journaal: 6 dingen, dubbel telt één keer", "\(j.dingen.count)")
    // Het journaal op schijf en terug (na een crash leest de app het opnieuw).
    let url = tmp.appending(path: "journaal.json"); j.schrijf(url)
    check(Proefjournaal.lees(url) == j, "journaal op schijf en terug gelezen is gelijk")
    var t = await j.ruimOp(w)
    check(t.klopt, "alles weg en nagekeken", "\(t.nogEr) \(t.nietTeruggezet)")
    check(t.gemaakt["afspraak"] == 2 && t.weg["afspraak"] == 2 && t.gemaakt["melding"] == 1 && t.weg["melding"] == 1, "telling per soort (gemaakt = weg)", "\(t.gemaakt) \(t.weg)")
    check(w.er == ["afspraak:van-robin", "herinnering:van-robin"], "wat van Robin was, staat er nog", "\(w.er)")
    check(w.meldingenNu == ["dagstart-robin"], "zijn eigen melding blijft, de nieuwe is weg", "\(w.meldingenNu)")
    check(!fm.fileExists(atPath: nieuw.path), "het nieuwe notitiebestand is weg")
    check(!w.weggehaald.contains { $0.hasSuffix(":van-robin") || $0.hasSuffix(":dagstart-robin") }, "niets weggehaald wat niet in het journaal stond", "\(w.weggehaald)")
    check(j.dingen.isEmpty, "journaal daarna leeg")

    // 2. Iets wat niet weg wil: blijft in het journaal en telt als niet weg; een tweede poging lukt.
    var j2 = Proefjournaal(run: "t2")
    w.er.insert("afspraak:B1"); j2.noteer(.afspraak, "B1"); w.weigert = ["afspraak:B1"]
    t = await j2.ruimOp(w)
    check(!t.klopt && t.nogEr == ["afspraak B1"] && j2.bevat(.afspraak, "B1"), "niet weg: gemeld en blijft in het journaal", "\(t.nogEr)")
    w.weigert = []
    t = await j2.ruimOp(w)
    check(t.klopt && !w.er.contains("afspraak:B1"), "tweede poging: weg")

    // 3. Een bestaande notitie die de proef aanvulde: oude inhoud terug, byte voor byte.
    let oud = tmp.appending(path: "Notities/Ideeën.md")
    try? fm.createDirectory(at: oud.deletingLastPathComponent(), withIntermediateDirectories: true)
    let origineel = Data("# Ideeën\nfietsen 🚲\n".utf8); try? origineel.write(to: oud)
    var j3 = Proefjournaal(run: "t3")
    j3.bewaarOrigineel(oud.path, in: tmp.appending(path: "originelen"))
    try? (origineel + Data("- toegevoegd door de proef\n".utf8)).write(to: oud)
    j3.bewaarOrigineel(oud.path, in: tmp.appending(path: "originelen"))   // tweede keer: niet de aangevulde versie bewaren
    t = await j3.ruimOp(w)
    check(t.teruggezet == 1 && fm.contents(atPath: oud.path) == origineel, "aangevulde notitie: oude inhoud terug", "\(t)")

    // 4. Momentopname: Over jou en de map Gesprekken byte voor byte terug (gewijzigd, erbij gekomen, weggehaald, niet bestaand).
    let overJou = tmp.appending(path: "over-jou.txt"), gesprekken = tmp.appending(path: "Gesprekken", directoryHint: .isDirectory)
    let nooitGemaakt = tmp.appending(path: "bestaat-niet.txt")
    try? Data("Ik heet Robin.\nIk hou van fietsen.\n".utf8).write(to: overJou)
    try? fm.createDirectory(at: gesprekken, withIntermediateDirectories: true)
    try? Data("{\"a\":1}".utf8).write(to: gesprekken.appending(path: "a.json"))
    try? Data("{\"mappen\":[]}".utf8).write(to: gesprekken.appending(path: "mappen.json"))
    let snap = tmp.appending(path: "momentopname", directoryHint: .isDirectory), paden = [overJou, gesprekken, nooitGemaakt]
    do { try Proefjournaal.momentopname(paden, naar: snap) } catch { check(false, "momentopname maken", "\(error)") }
    try? Data("Ik heet Robin.\nIk hou van fietsen.\nIk heb ruzie met Daan.\n".utf8).write(to: overJou)
    try? Data("{\"b\":2}".utf8).write(to: gesprekken.appending(path: "b.json"))
    try? fm.removeItem(at: gesprekken.appending(path: "mappen.json"))
    try? Data("nieuw".utf8).write(to: nooitGemaakt)
    let mis = Proefjournaal.zetTerug(paden, van: snap)
    check(mis.isEmpty, "momentopname terug zonder verschillen", "\(mis)")
    check(fm.contents(atPath: overJou.path) == Data("Ik heet Robin.\nIk hou van fietsen.\n".utf8), "Over jou byte voor byte terug")
    check(((try? fm.contentsOfDirectory(atPath: gesprekken.path)) ?? []).sorted() == ["a.json", "mappen.json"], "Gesprekken: nieuw gesprek weg, weggehaalde map terug")
    check(!fm.fileExists(atPath: nooitGemaakt.path), "wat er vóór de proef niet was, is weer weg")
    check(Proefjournaal.gelijk(gesprekken, snap.appending(path: "1")), "map Gesprekken gelijk aan de momentopname")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
