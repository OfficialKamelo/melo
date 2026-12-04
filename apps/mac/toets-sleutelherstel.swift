// Toets Sleutel herstel (2 dec 2026). Aparte toetsschrijver (docs/testen/TOETS-EERST.md); draaien met toets-sleutelherstel.sh.
// Een swiftc-toets die Geheugen.swift meebouwde, zette vandaag de echte gegevens in ~/Library/Application Support/Melo apart.
// Nu: een losse binary gebruikt een tijdelijke map en een sleutel in het geheugen; nooit een nieuwe sleutel bij
// errSecMissingEntitlement als er gegevens staan; en wat apart gezet is maar met de sleutel van nu opengaat, komt terug.
// Zonder argument: punt 1 t/m 4 en de willekeurige invoer. Met argument "haal": punt 5 (Sleutel.haal), in een eigen proces,
// omdat Sleutel zijn bewaarde sleutel alleen met vergeet() loslaat (en die wist de sleutel).
// VEILIG: het eerste wat hier gebeurt is controleren dat Kluis.map in een tijdelijke map begint. Zo niet: meteen stoppen.
import Foundation
import CryptoKit
import Security

@main @MainActor struct ToetsSleutelherstel {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }
  static let fm = FileManager.default
  static let dienst = "eu.kamelo.melo", account = "over-jou-sleutel"
  static var mappen: [URL] = []

  // MARK: hulp

  static func zonderPrivate(_ p: String) -> String { p.hasPrefix("/private/") ? String(p.dropFirst(8)) : p }
  static func onderTmp(_ u: URL) -> Bool {
    let t = zonderPrivate(URL(fileURLWithPath: NSTemporaryDirectory()).standardizedFileURL.path)
    let p = zonderPrivate(u.standardizedFileURL.path)
    return !t.isEmpty && t != "/" && p.hasPrefix(t + "/")
  }
  static func bytes(_ k: SymmetricKey) -> Data { k.withUnsafeBytes { Data($0) } }
  static func json(_ x: Any) -> Data { try! JSONSerialization.data(withJSONObject: x, options: [.fragmentsAllowed]) }
  static func versleutel(_ d: Data, _ k: SymmetricKey) -> Data { try! AES.GCM.seal(d, using: k).combined! }
  static func open(_ d: Data?, _ k: SymmetricKey) -> Data? {
    d.flatMap { try? AES.GCM.SealedBox(combined: $0) }.flatMap { try? AES.GCM.open($0, using: k) }
  }
  /// Eigen vorm om JSON-waarden te vergelijken (niet die van de app): getallen als Double, sleutels gesorteerd.
  static func canon(_ x: Any) -> String {
    if let n = x as? NSNumber {
      if CFGetTypeID(n) == CFBooleanGetTypeID() { return "b:\(n.boolValue)" }
      return "n:\(n.doubleValue)"
    }
    if let s = x as? String { return "s:" + s.debugDescription }
    if let a = x as? [Any] { return "[" + a.map(canon).joined(separator: ",") + "]" }
    if let o = x as? [String: Any] { return "{" + o.keys.sorted().map { $0.debugDescription + ":" + canon(o[$0]!) }.joined(separator: ",") + "}" }
    if x is NSNull { return "null" }
    return "?\(x)"
  }
  /// De elementen van een JSON-lijst in eigen vorm, of nil als het geen lijst is.
  static func elementen(_ d: Data?) -> [String]? {
    guard let d, let a = (try? JSONSerialization.jsonObject(with: d, options: [.fragmentsAllowed])) as? [Any] else { return nil }
    return a.map(canon)
  }
  /// Alles in de map: naam → bytes.
  static func stand(_ m: URL) -> [String: Data] {
    var r: [String: Data] = [:]
    for n in (try? fm.contentsOfDirectory(atPath: m.path)) ?? [] { r[n] = (try? Data(contentsOf: m.appendingPathComponent(n))) ?? Data() }
    return r
  }
  static func kamelo(_ s: [String: Data]) -> Int { s.keys.filter { $0.contains(".kamelo") }.count }
  static func apartVlag() -> Bool { UserDefaults.standard.object(forKey: Kluis.apartNaam) != nil }

  static func nieuweMap(_ k: SymmetricKey?) -> URL {
    let m = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("toets-sleutelherstel-\(UUID().uuidString)", isDirectory: true)
    try! fm.createDirectory(at: m, withIntermediateDirectories: true)
    mappen.append(m)
    Kluis.map = m
    if let k { Kluis.sleutel = { k } }
    Kluis.vergeetSleutel = {}
    Kluis.opSlot = [:]
    UserDefaults.standard.removeObject(forKey: Kluis.apartNaam)
    return m
  }
  static func zet(_ m: URL, _ naam: String, _ d: Data) { try! d.write(to: m.appendingPathComponent(naam)) }
  static func ruimOp() {
    for m in mappen where onderTmp(m) { try? fm.removeItem(at: m) }
    UserDefaults.standard.removeObject(forKey: Kluis.apartNaam)
  }
  static func sleutelkastItems() -> (OSStatus, [[String: Any]]) {
    let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst,
                            kSecMatchLimit as String: kSecMatchLimitAll, kSecReturnAttributes as String: true, kSecReturnData as String: true]
    var uit: CFTypeRef?
    let st = Sleutelkast.kopieer(q as CFDictionary, &uit)
    return (st, (uit as? [[String: Any]]) ?? [])
  }

  // MARK: start

  static func main() {
    // Veiligheid eerst: de standaard-map moet tijdelijk zijn, anders gebeurt er niets.
    let begin = Kluis.map
    guard onderTmp(begin), begin.lastPathComponent.hasPrefix("melo-toets-"), !begin.path.contains("Application Support") else {
      print("✗ GESTOPT: Kluis.map begint niet in een tijdelijke map melo-toets-… (\(begin.lastPathComponent)); er is niets uitgevoerd")
      exit(2)
    }
    defer { ruimOp() }
    if CommandLine.arguments.dropFirst().first == "haal" { haalProef(begin) } else { alles(begin) }
    check(Sleutelkast.echt == 0, "de echte sleutelhanger is nooit aangeroepen")
    print("\(goed) goed, \(fout) fout")
    ruimOp()
    exit(fout == 0 ? 0 : 1)
  }

  static func alles(_ begin: URL) {
    losseBinary(begin)
    standaardMap()
    magNieuweSleutel()
    heeftGegevens()
    geenToegang()
    herstel()
    var w = Willekeur()
    willekeurig(&w)
    let r = w.klaar("toets-sleutelherstel willekeurig")
    if r != 0 { fout += 1 }
  }

  // MARK: 1. losse binary

  static func losseBinary(_ begin: URL) {
    check(Kluis.losseToets, "1: Kluis.losseToets is waar in een losse swiftc-binary (zonder -D TOETS)")
    check(begin.lastPathComponent == "melo-toets-\(getpid())", "1: standaard-map heet melo-toets-<pid> (is \(begin.lastPathComponent))")
    let s1 = Kluis.sleutel(), s2 = Kluis.sleutel()
    check(s1 != nil, "1: standaard Kluis.sleutel() geeft een sleutel")
    check(s1.map(bytes) == s2.map(bytes), "1: twee keer Kluis.sleutel() geeft dezelfde sleutel")
    check(s1.map(bytes)?.count == 32, "1: sleutel van 256 bits")
    let (st, items) = sleutelkastItems()
    check(st == errSecItemNotFound && items.isEmpty, "1: geen item in Sleutelkast voor \(dienst) (status \(st), \(items.count) items)")
    check(!fm.fileExists(atPath: begin.appendingPathComponent("sleutel.se").path), "1: geen sleutel.se in de standaard-map")
    check(Kluis.map == begin, "1: Kluis.map is niet ongevraagd veranderd")
    if onderTmp(begin) { try? fm.removeItem(at: begin) }
  }

  // MARK: 1 en 2. standaardMap en zonderSleutelhanger

  static func standaardMap() {
    check(!Kluis.zonderSleutelhanger, "2: Kluis.zonderSleutelhanger is onwaar in een toets")
    let steun = zonderPrivate(fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].standardizedFileURL.path)
    for lt in [true, false] { for wp in [true, false] { for zs in [true, false] {
      let u = Kluis.standaardMap(losseToets: lt, welkomProef: wp, zonderSleutelhanger: zs)
      let tag = "standaardMap(losseToets: \(lt), welkomProef: \(wp), zonderSleutelhanger: \(zs)) = \(u.lastPathComponent)"
      if lt {
        check(onderTmp(u) && u.lastPathComponent == "melo-toets-\(getpid())", "1: \(tag): tijdelijke map melo-toets-<pid>")
        check(!u.path.contains("Application Support"), "1: \(tag): nooit Application Support")
      } else {
        let naam = wp ? "Melo-welkomproef" : zs ? "Melo-zonderSleutel" : "Melo"
        check(u.lastPathComponent == naam, "2: \(tag): verwacht \(naam)")
        check(zonderPrivate(u.deletingLastPathComponent().standardizedFileURL.path) == steun, "2: \(tag): in Application Support")
      }
    } } }
    // Grens: de echte "Melo" alleen als alle drie onwaar zijn.
    let echt = [(true, false, false), (false, true, false), (false, false, true), (true, true, true)].filter {
      Kluis.standaardMap(losseToets: $0.0, welkomProef: $0.1, zonderSleutelhanger: $0.2).lastPathComponent == "Melo"
    }
    check(echt.isEmpty, "2: de map Melo alleen zonder losseToets, welkomProef en zonderSleutelhanger")
  }

  // MARK: 3. magNieuweSleutel, heeftGegevens, geenToegang

  static func magNieuweSleutel() {
    let tabel: [(OSStatus, Bool, Bool, Bool, String)] = [
      (errSecItemNotFound, false, false, true, "niet gevonden, geen sleutel.se, geen gegevens"),
      (errSecItemNotFound, false, true, true, "niet gevonden, geen sleutel.se, wel gegevens"),
      (errSecItemNotFound, true, false, false, "niet gevonden maar sleutel.se"),
      (errSecItemNotFound, true, true, false, "niet gevonden, sleutel.se en gegevens"),
      (errSecMissingEntitlement, false, false, true, "geen entitlement, geen gegevens"),
      (errSecMissingEntitlement, false, true, false, "geen entitlement MET gegevens: nooit een nieuwe sleutel"),
      (errSecMissingEntitlement, true, false, false, "geen entitlement, sleutel.se"),
      (errSecMissingEntitlement, true, true, false, "geen entitlement, sleutel.se en gegevens"),
      (errSecInteractionNotAllowed, false, false, false, "Mac op slot (-25308)"),
      (-25308, false, true, false, "-25308 met gegevens"),
      (errSecAuthFailed, false, false, false, "errSecAuthFailed"),
      (errSecSuccess, false, false, false, "errSecSuccess"),
      (errSecDecode, false, false, false, "errSecDecode (item zonder 32 bytes)"),
      (errSecNotAvailable, false, false, false, "errSecNotAvailable"),
      (errSecDuplicateItem, false, false, false, "errSecDuplicateItem"),
      (0, true, true, false, "0 met alles"),
      (OSStatus.min, false, false, false, "OSStatus.min"),
      (OSStatus.max, false, false, false, "OSStatus.max"),
    ]
    for (s, se, g, verwacht, naam) in tabel {
      check(Sleutel.magNieuweSleutel(status: s, seBestand: se, gegevens: g) == verwacht, "3: magNieuweSleutel \(naam) (status \(s)) → \(verwacht)")
    }
  }

  static func heeftGegevens() {
    let k = SymmetricKey(size: .bits256)
    let gevallen: [([String], Bool, String)] = [
      ([], false, "lege map"),
      (["sleutel.se"], false, "alleen sleutel.se"),
      (["notities.txt", ".DS_Store", "kamelo.txt"], false, "andere bestanden (ook 'kamelo' zonder punt)"),
      (["over-jou.kamelo"], true, "over-jou.kamelo"),
      (["gesprekken.kamelo.onleesbaar-2026-12-02"], true, "*.kamelo.onleesbaar-…"),
      (["taken.kamelo.kapot"], true, "*.kamelo.kapot"),
      (["sleutel.se", "mappen.kamelo.onleesbaar-2026-11-17-2"], true, "sleutel.se en een onleesbaar"),
    ]
    for (namen, verwacht, naam) in gevallen {
      let m = nieuweMap(k)
      for n in namen { zet(m, n, Data("x".utf8)) }
      check(Kluis.heeftGegevens == verwacht, "3: heeftGegevens \(naam) → \(verwacht)")
    }
    Kluis.map = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("toets-sleutelherstel-bestaat-niet-\(UUID().uuidString)")
    check(!Kluis.heeftGegevens, "3: heeftGegevens in een map die niet bestaat → onwaar")
  }

  static func geenToegang() {
    let nl = "Deze versie van Melo mag niet bij je sleutelhanger; je gegevens zijn niet aangeraakt."
    let en = "This version of Melo isn't allowed to use your keychain; your data hasn't been touched."
    let norm = { (s: String?) in (s ?? "").replacingOccurrences(of: "\u{2019}", with: "'") }
    _ = nieuweMap(SymmetricKey(size: .bits256))
    Sleutel.geenToegang = false
    toetsTaal = "nl"
    check(!norm(Kluis.melding).contains("mag niet bij je sleutelhanger"), "3: geenToegang onwaar → die zin staat niet in de melding")
    Sleutel.geenToegang = true
    check(norm(Kluis.melding).contains(nl), "3: geenToegang → melding (nl) bevat: \(nl)  [kreeg: \(norm(Kluis.melding))]")
    toetsTaal = "en"
    check(norm(Kluis.melding).contains(en), "3: geenToegang → melding (en) bevat: \(en)  [kreeg: \(norm(Kluis.melding))]")
    toetsTaal = "nl"
    // Samen met een andere melding: de zin staat er nog steeds.
    Kluis.opSlot = ["gesprekken.kamelo": .geenSleutel]
    check(norm(Kluis.melding).contains(nl), "3: geenToegang samen met 'nu niet openen' → zin blijft")
    Kluis.opSlot = [:]
    Sleutel.geenToegang = false
    check(!norm(Kluis.melding).contains("mag niet bij je sleutelhanger"), "3: geenToegang weer onwaar → zin weg")
  }

  // MARK: 4. herstelApart

  static let dag = "2026-12-02"

  static func herstel() {
    let k = SymmetricKey(size: .bits256), ander = SymmetricKey(size: .bits256)

    // a. onleesbaar opent met k, X ontbreekt → terug, byte-gelijk; vlag gewist.
    do {
      let m = nieuweMap(k)
      let b = versleutel(json(["Tessa", "Joost", "über", "café ☕"]), k)
      zet(m, "gesprekken.kamelo.onleesbaar-\(dag)", b)
      UserDefaults.standard.set(true, forKey: Kluis.apartNaam)
      let voor = stand(m)
      Kluis.herstelApart(met: k)
      let na = stand(m)
      check(na["gesprekken.kamelo"] == b, "4a: onleesbaar dat opent komt terug als gesprekken.kamelo, byte-gelijk")
      check(!na.keys.contains { $0.contains("onleesbaar") }, "4a: geen onleesbaar meer")
      check(kamelo(na) >= kamelo(voor), "4a: aantal .kamelo-bestanden neemt niet af")
      check(!apartVlag(), "4a: geen onleesbaar meer → UserDefaults \(Kluis.apartNaam) gewist")
      Kluis.herstelApart(met: k)
      check(stand(m) == na, "4a: twee keer herstelApart = één keer")
    }
    // a2. over-jou (een object) zonder over-jou.kamelo → terug.
    do {
      let m = nieuweMap(k)
      let b = versleutel(json(["naam": "Tessa Voorbeeld", "feiten": ["houdt van fietsen"]] as [String: Any]), k)
      zet(m, "over-jou.kamelo.onleesbaar-\(dag)", b)
      Kluis.herstelApart(met: k)
      check(stand(m)["over-jou.kamelo"] == b, "4a2: over-jou.kamelo.onleesbaar komt terug als over-jou.kamelo")
    }
    // b. .kapot dat opent, X ontbreekt → terug.
    do {
      let m = nieuweMap(k)
      let b = versleutel(json([["id": 1, "titel": "Rekening betalen"]]), k)
      zet(m, "taken.kamelo.kapot", b)
      let voor = stand(m)
      Kluis.herstelApart(met: k)
      let na = stand(m)
      check(na["taken.kamelo"] == b, "4b: taken.kamelo.kapot dat opent komt terug als taken.kamelo")
      check(kamelo(na) >= kamelo(voor), "4b: aantal .kamelo-bestanden neemt niet af")
      Kluis.herstelApart(met: k)
      check(stand(m) == na, "4b: twee keer = één keer")
    }
    // c. opent niet met k → onaangeroerd; vlag blijft.
    do {
      let m = nieuweMap(k)
      zet(m, "gesprekken.kamelo.onleesbaar-\(dag)", versleutel(json(["oud"]), ander))
      zet(m, "taken.kamelo.onleesbaar-\(dag)", Data())  // leeg bestand: geen doos
      zet(m, "mappen.kamelo.onleesbaar-\(dag)", Data("geen versleuteling".utf8))
      UserDefaults.standard.set(true, forKey: Kluis.apartNaam)
      let voor = stand(m)
      Kluis.herstelApart(met: k)
      check(stand(m) == voor, "4c: apart gezet bestand dat niet opent (andere sleutel, leeg, onversleuteld) blijft onaangeroerd")
      check(apartVlag(), "4c: er staat nog een onleesbaar → \(Kluis.apartNaam) blijft staan")
    }
    // d. X bestaat en opent, beide lijsten → vereniging; apart blijft onder een naam zonder 'onleesbaar'.
    do {
      let m = nieuweMap(k)
      let x: [Any] = ["a", "b", ["id": 1, "t": "één"] as [String: Any], 7]
      let y: [Any] = ["b", "c", ["t": "één", "id": 1] as [String: Any], 8, "ñandú"]
      zet(m, "gesprekken.kamelo", versleutel(json(x), k))
      let yJson = json(y)
      zet(m, "gesprekken.kamelo.onleesbaar-\(dag)", versleutel(yJson, k))
      UserDefaults.standard.set(true, forKey: Kluis.apartNaam)
      let voor = stand(m)
      Kluis.herstelApart(met: k)
      let na = stand(m)
      let e = elementen(open(na["gesprekken.kamelo"], k))
      let verwacht = Set((x + y).map(canon))
      check(e != nil, "4d: gesprekken.kamelo opent en is een lijst")
      check(e.map(Set.init) == verwacht, "4d: vereniging van beide lijsten (\(e?.count ?? -1) elementen, verwacht \(verwacht.count))")
      check(e.map { $0.count == Set($0).count } == true, "4d: geen duplicaten")
      let bewaard = na.filter { $0.key != "gesprekken.kamelo" && $0.key.contains(".kamelo") && !$0.key.contains("onleesbaar") && open($0.value, k) == yJson }
      check(!bewaard.isEmpty, "4d: het apart gezette bestand blijft bestaan, onder een naam zonder 'onleesbaar'")
      check(!na.keys.contains { $0.contains("onleesbaar") }, "4d: geen onleesbaar meer (anders wordt het opnieuw samengevoegd)")
      check(kamelo(na) >= kamelo(voor), "4d: aantal .kamelo-bestanden neemt niet af")
      check(!apartVlag(), "4d: \(Kluis.apartNaam) gewist")
      Kluis.herstelApart(met: k)
      check(stand(m) == na, "4d: twee keer = één keer (niet opnieuw samengevoegd)")
    }
    // e. X bestaat maar opent niet → X apart (onleesbaar), origineel terug; beide blijven.
    do {
      let m = nieuweMap(k)
      let oudX = versleutel(json(["van een oude sleutel"]), ander)
      let apart = versleutel(json(["goed", "ook goed"]), k)
      zet(m, "taken.kamelo", oudX)
      zet(m, "taken.kamelo.onleesbaar-\(dag)", apart)
      UserDefaults.standard.set(true, forKey: Kluis.apartNaam)
      let voor = stand(m)
      Kluis.herstelApart(met: k)
      let na = stand(m)
      check(na["taken.kamelo"] == apart, "4e: het origineel (opent met k) staat weer als taken.kamelo")
      check(na.contains { $0.key.contains("onleesbaar") && $0.key != "taken.kamelo" && $0.value == oudX }, "4e: de oude taken.kamelo staat apart, met 'onleesbaar' in de naam")
      check(kamelo(na) >= kamelo(voor), "4e: aantal .kamelo-bestanden neemt niet af")
      check(apartVlag(), "4e: er staat nog een onleesbaar → \(Kluis.apartNaam) blijft")
      Kluis.herstelApart(met: k)
      check(stand(m) == na, "4e: twee keer = één keer")
    }
    // f. Beide openen maar samenvoegen kan niet veilig (twee objecten, object en lijst, geen JSON) → alles blijft.
    let onveilig: [(String, Data, Data, String)] = [
      ("over-jou.kamelo", json(["naam": "Tessa"]), json(["naam": "Joost"]), "twee objecten (over-jou)"),
      ("gesprekken.kamelo", json(["a"]), json(["id": 1]), "lijst en object"),
      ("gesprekken.kamelo", json(["id": 1]), json(["a"]), "object en lijst"),
      ("taken.kamelo", Data("geen json".utf8), json(["a"]), "X is geen JSON"),
      ("taken.kamelo", json(["a"]), Data("geen json".utf8), "apart is geen JSON"),
    ]
    for (naam, x, y, wat) in onveilig {
      let m = nieuweMap(k)
      zet(m, naam, versleutel(x, k))
      zet(m, "\(naam).onleesbaar-\(dag)", versleutel(y, k))
      UserDefaults.standard.set(true, forKey: Kluis.apartNaam)
      let voor = stand(m)
      Kluis.herstelApart(met: k)
      check(stand(m) == voor, "4f: \(wat): beide blijven ongewijzigd staan")
      check(apartVlag(), "4f: \(wat): onleesbaar staat er nog → \(Kluis.apartNaam) blijft")
    }
    // Randgevallen: lege map, map die niet bestaat, lege lijsten, heel lange lijsten.
    do {
      let m = nieuweMap(k)
      Kluis.herstelApart(met: k)
      check(stand(m).isEmpty, "4: lege map blijft leeg")
      let weg = m.appendingPathComponent("bestaat-niet")
      Kluis.map = weg
      Kluis.herstelApart(met: k)
      check(stand(weg).keys.filter { $0.contains(".kamelo") }.isEmpty, "4: map die niet bestaat: geen .kamelo-bestanden gemaakt")
    }
    do {
      let m = nieuweMap(k)
      zet(m, "mappen.kamelo", versleutel(json([] as [Any]), k))
      zet(m, "mappen.kamelo.onleesbaar-\(dag)", versleutel(json(["x"]), k))
      Kluis.herstelApart(met: k)
      check(elementen(open(stand(m)["mappen.kamelo"], k)) == ["s:\"x\""], "4: lege lijst + [x] → [x]")
    }
    do {
      let m = nieuweMap(k)
      let x = (0..<3000).map { "x\($0)" }, y = (2000..<5000).map { "x\($0)" }
      zet(m, "gesprekken.kamelo", versleutel(json(x), k))
      zet(m, "gesprekken.kamelo.onleesbaar-\(dag)", versleutel(json(y), k))
      Kluis.herstelApart(met: k)
      let e = elementen(open(stand(m)["gesprekken.kamelo"], k)) ?? []
      check(e.count == 5000 && Set(e) == Set((x + y).map(canon)), "4: lange lijsten (3000 + 3000, 1000 overlap) → 5000, niets kwijt (kreeg \(e.count))")
    }
  }

  // MARK: willekeurige invoer

  static let tekens = "abcxyzABÉéèëçñßäöüœ€ 0123你好🙂\"\\\n/:"
  static func element(_ g: inout Kans) -> Any {
    switch g.geheel(0...4) {
    case 0: return g.tekst(tekens, 0...24)
    case 1: return g.geheel(-1000...1000)
    case 2: return ["id": g.geheel(0...40), "tekst": g.tekst(tekens, 0...10)] as [String: Any]
    case 3: return [g.tekst(tekens, 0...5), g.geheel(0...9)] as [Any]
    default: return ["datum": "2026-\(g.geheel(1...12))-\(g.geheel(1...28))", "bedrag": g.geheel(-500...500), "klaar": g.ja()] as [String: Any]
    }
  }
  /// Een lijst zonder dubbele elementen, uit een gedeelde pool (zodat lijsten overlappen).
  static func lijst(_ g: inout Kans, _ pool: [Any]) -> [Any] {
    var gezien = Set<String>(), r: [Any] = []
    for _ in 0..<g.geheel(0...12) { let x = g.kies(pool); if gezien.insert(canon(x)).inserted { r.append(x) } }
    return r
  }

  static func willekeurig(_ w: inout Willekeur) {
    let k = SymmetricKey(size: .bits256), ander = SymmetricKey(size: .bits256)
    let achtervoegsels = ["onleesbaar-2026-12-02", "onleesbaar-2026-11-17", "onleesbaar-2026-12-02-2", "onleesbaar-2025-01-01-3"]
    w.eigenschap("herstelApart verliest geen element, maakt geen duplicaten, wist niets en is idempotent", aantal: min(w.aantal, 300)) { g in
      let m = nieuweMap(k)
      let pool = (0..<g.geheel(1...20)).map { _ in element(&g) }
      let naam = g.kies(["gesprekken.kamelo", "taken.kamelo", "mappen.kamelo", "geschiedenis.kamelo"])
      var moetErIn = Set<String>(), dicht: [Data] = [], ietsOpen = false
      switch g.geheel(0...2) {
      case 0: break  // X ontbreekt
      case 1: let l = lijst(&g, pool); zet(m, naam, versleutel(json(l), k)); l.forEach { moetErIn.insert(canon($0)) }; ietsOpen = true
      default: let d = versleutel(json(lijst(&g, pool)), ander); zet(m, naam, d); dicht.append(d)
      }
      var rest = achtervoegsels
      for _ in 0..<g.geheel(1...3) {
        let s = rest.remove(at: g.geheel(0...(rest.count - 1)))
        if g.ja(0.75) { let l = lijst(&g, pool); zet(m, "\(naam).\(s)", versleutel(json(l), k)); l.forEach { moetErIn.insert(canon($0)) }; ietsOpen = true }
        else { let d = versleutel(json(lijst(&g, pool)), ander); zet(m, "\(naam).\(s)", d); dicht.append(d) }
      }
      let mag = moetErIn
      UserDefaults.standard.set(true, forKey: Kluis.apartNaam)
      let voor = stand(m)
      Kluis.herstelApart(met: k)
      let na = stand(m)
      let invoer = voor.keys.sorted().joined(separator: ", ")
      if kamelo(na) < kamelo(voor) { return "minder .kamelo-bestanden (\(kamelo(voor)) → \(kamelo(na))); invoer: \(invoer); na: \(na.keys.sorted())" }
      for d in dicht where !na.values.contains(d) { return "een bestand dat niet opent is weg of veranderd; invoer: \(invoer); na: \(na.keys.sorted())" }
      if ietsOpen {
        guard let e = elementen(open(na[naam], k)) else { return "\(naam) opent niet of is geen lijst; invoer: \(invoer); na: \(na.keys.sorted())" }
        if e.count != Set(e).count { return "duplicaten in \(naam); invoer: \(invoer)" }
        let mis = moetErIn.subtracting(e)
        if !mis.isEmpty { return "\(mis.count) elementen kwijt, bv. \(mis.first!); invoer: \(invoer)" }
        let extra = Set(e).subtracting(mag)
        if !extra.isEmpty { return "elementen die nergens vandaan komen: \(extra.first!); invoer: \(invoer)" }
      } else if na[naam] != voor[naam] {
        return "\(naam) veranderd terwijl niets met k opent; invoer: \(invoer)"
      }
      let nogApart = na.keys.contains { $0.contains("onleesbaar") }
      if nogApart != apartVlag() { return "onleesbaar over: \(nogApart), maar \(Kluis.apartNaam) gezet: \(apartVlag()); na: \(na.keys.sorted())" }
      Kluis.herstelApart(met: k)
      if stand(m) != na { return "twee keer herstelApart ≠ één keer; invoer: \(invoer)" }
      try? fm.removeItem(at: m)
      return nil
    }
    let bekend: [OSStatus] = [0, -25300, -34018, -25308, -25293, -25299, -26276, -25291, -67671, -25244, -50, -108]
    w.eigenschap("magNieuweSleutel volgt de tabel") { g in
      let s: OSStatus = g.ja(0.7) ? g.kies(bekend) : OSStatus(truncatingIfNeeded: g.volgende())
      let se = g.ja(), gg = g.ja()
      // Eigen uitwerking van de tabel, met de getallen zelf: -25300 = errSecItemNotFound, -34018 = errSecMissingEntitlement.
      let verwacht: Bool
      if se { verwacht = false } else if s == -25300 { verwacht = true } else if s == -34018 { verwacht = !gg } else { verwacht = false }
      let echt = Sleutel.magNieuweSleutel(status: s, seBestand: se, gegevens: gg)
      return echt == verwacht ? nil : "status \(s), seBestand \(se), gegevens \(gg): \(echt), verwacht \(verwacht)"
    }
    w.eigenschap("heeftGegevens ⇔ een naam met '.kamelo'", aantal: min(w.aantal, 200)) { g in
      let m = nieuweMap(k)
      let namen = ["sleutel.se", "a.txt", "over-jou.kamelo", "taken.kamelo.kapot", "x.kamelo.onleesbaar-2026-12-02", "kamelo", "notitie.md", ".kamelo-niet"]
      var gekozen = Set<String>()
      for _ in 0..<g.geheel(0...4) { gekozen.insert(g.kies(namen)) }
      for n in gekozen { zet(m, n, Data("x".utf8)) }
      let verwacht = gekozen.contains { $0.contains(".kamelo") }
      defer { try? fm.removeItem(at: m) }
      return Kluis.heeftGegevens == verwacht ? nil : "bestanden \(gekozen.sorted()): \(Kluis.heeftGegevens), verwacht \(verwacht)"
    }
  }

  // MARK: 5. Sleutel.haal (eigen proces)

  static func haalProef(_ begin: URL) {
    if onderTmp(begin) { try? fm.removeItem(at: begin) }
    let m = nieuweMap(nil)
    Kluis.sleutel = Sleutel.haal
    let K = SymmetricKey(size: .bits256)
    var item: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: dienst,
                               kSecAttrAccount as String: account, kSecUseDataProtectionKeychain as String: true]
    item[kSecValueData as String] = bytes(K)
    check(Sleutelkast.voegToe(item as CFDictionary) == errSecSuccess, "5: sleutel K in de Sleutelkast (geheugen) gezet")
    let gesprekken = ["Hoi Tessa", "Wanneer is de afspraak?", "Morgen om 9:00"]
    let bestanden: [String: Data] = [
      "over-jou.kamelo.onleesbaar-\(dag)": versleutel(json(["naam": "Tessa Voorbeeld", "feiten": ["woont in Voorbeelddorp"]] as [String: Any]), K),
      "gesprekken.kamelo.onleesbaar-\(dag)": versleutel(json(gesprekken), K),
      "geschiedenis.kamelo.onleesbaar-\(dag)": versleutel(json(["goedgekeurd: agenda", "goedgekeurd: herinnering"]), K),
    ]
    for (n, d) in bestanden { zet(m, n, d) }
    UserDefaults.standard.set(true, forKey: Kluis.apartNaam)
    let voor = stand(m)

    let h = Sleutel.haal()
    let na = stand(m)
    check(h.map(bytes) == bytes(K), "5: Sleutel.haal() geeft K (de sleutel uit de Sleutelkast)")
    for (n, d) in bestanden {
      let eigen = n.components(separatedBy: ".onleesbaar-")[0]
      check(na[eigen] == d, "5: \(eigen) staat weer onder zijn eigen naam, byte-gelijk")
    }
    check(!na.keys.contains { $0.contains("onleesbaar") }, "5: niets meer (of opnieuw) apart gezet als onleesbaar (na: \(na.keys.sorted()))")
    check(!na.keys.contains { $0.hasSuffix(".kapot") }, "5: geen .kapot-kopie")
    check(na["sleutel.se"] == nil, "5: geen nieuwe sleutel.se")
    check(kamelo(na) >= kamelo(voor), "5: aantal .kamelo-bestanden neemt niet af")
    let (st, items) = sleutelkastItems()
    check(st == errSecSuccess && items.count == 1, "5: één item in de Sleutelkast voor \(dienst) (status \(st), \(items.count) items)")
    check(items.first?[kSecValueData as String] as? Data == bytes(K), "5: de Sleutelkast heeft nog steeds K (geen nieuwe sleutel)")
    check(Kluis.lees() != nil, "5: Over jou opent weer")
    var l = KluisLijst<String>(naam: "gesprekken.kamelo")
    check(l.lees() == gesprekken, "5: gesprekken openen weer, alles terug")
    check(!apartVlag(), "5: \(Kluis.apartNaam) gewist")
    check(Kluis.opSlot.isEmpty, "5: niets op slot")
    let h2 = Sleutel.haal()
    check(h2.map(bytes) == bytes(K), "5: tweede Sleutel.haal() geeft K")
    check(stand(m) == na, "5: tweede keer verandert niets")
  }
}
