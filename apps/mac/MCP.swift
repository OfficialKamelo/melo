// MCP in Melo voor Mac, proef (5 nov 2026: "we mogen echt wel meer dingen toevoegen aan connectors. kunnen we niet MCP
// gebruiken?", daarna "Nu al proberen"). Melo is een MCP-client (modelcontextprotocol.io, versie 2025-06-18): jij voegt een
// server toe op de pagina Connectors, Melo vraagt welke tools hij heeft, en Gemma 4 mag die tools aanroepen.
// - Twee soorten servers: op internet (Streamable HTTP: JSON-RPC per POST, antwoord als JSON of als SSE), eventueel met een
//   token (Authorization: Bearer); of op deze Mac (stdio: een opdracht zoals "npx -y @modelcontextprotocol/server-everything",
//   JSON-RPC per regel). Inloggen met OAuth (dynamische registratie) zit nog niet in de proef.
// - Alleen met Gemma 4: de AI van Apple heeft 4.096 tokens en kiest tools slecht (toets 22 okt).
// - Wat Gemma aan een server meegeeft gaat naar die server. De server zelf kies jij; Kamelo zit er niet tussen.
//   Geen "Vraagt eerst" per aanroep (5 nov: "Nee, niet nodig"): jij kiest de server, dan mag Melo hem gebruiken.
//   Behalve een tool die iets verandert (beveiligingsreview 5 nov): tekst uit een mail, bestand of zoekresultaat kon Gemma
//   anders iets laten doen zonder dat jij het zag. Alleen een tool die de server als alleen-lezen merkt (readOnlyHint) gaat
//   zonder vraag; de rest pas na "Doe het" op een kaart (MCPToestemming). Zit er zulke tekst in de vraag, dan krijgt Gemma
//   alleen de alleen-lezen-tools.
// - Tokens staan in de sleutelhanger, de lijst met servers versleuteld in mcp.kamelo (MCPOpslagKluis). Tot 5 nov stond die
//   lijst in UserDefaults: elk programma op deze Mac kon er een opdracht bijzetten die Melo bij de start uitvoerde. Nu start
//   een opdracht op deze Mac pas als jij precies die opdracht goedkeurde (SHA-256 in dezelfde versleutelde lijst).
// Toets: sh gemma-toets.sh mcp (DeepWiki op internet, een eigen echo-server op deze Mac, en Gemma die een tool kiest).
import Foundation
import Security
import CryptoKit
import AppKit
import os

// MARK: - servers

struct MCPServer: Codable, Identifiable, Hashable, Sendable {
  var id = UUID()
  var naam: String
  /// Een https-adres, of een opdracht voor een server op deze Mac.
  var adres: String
  var aan = true
  var opInternet: Bool { adres.lowercased().hasPrefix("http://") || adres.lowercased().hasPrefix("https://") }
  /// Kort en veilig voor in de naam van een tool: [a-z0-9].
  var kort: String {
    let k = naam.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) && $0.isASCII }
    return String(String.UnicodeScalarView(k).prefix(12)).isEmpty ? "srv" : String(String.UnicodeScalarView(k).prefix(12))
  }
  /// Vier tekens uit de id, vast per server: twee servers met dezelfde naam krijgen zo toch andere toolnamen.
  var merk: String { String(MCP.vingerafdruk(id.uuidString).prefix(4)) }
}

extension MCPServer {
  /// Tolerant lezen (data-audit 5 nov, D-02): een veld met een standaard dat ontbreekt kost de server niet.
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    id = try c.decode(UUID.self, forKey: .id); naam = try c.decode(String.self, forKey: .naam)
    adres = try c.decode(String.self, forKey: .adres); aan = (try? c.decodeIfPresent(Bool.self, forKey: .aan)) ?? true
  }
}

/// Eén server die niet gelezen kon worden wordt nil, in plaats van dat de hele lijst wegvalt.
private struct MCPLos<T: Decodable>: Decodable {
  let waarde: T?
  init(from d: Decoder) throws { waarde = try? T(from: d) }
}

/// De servers en de opdrachten die jij goedkeurde, versleuteld naast Over jou (zoals MappenKluis, Gesprekken.swift).
struct MCPOpslag: Codable {
  var servers: [MCPServer] = []
  /// SHA-256 van elke opdracht op deze Mac die jij goedkeurde. Een andere opdracht (ook één teken anders) start niet.
  var goedgekeurd: [String] = []
  /// Welke vorm het bestand heeft (sinds 5 nov). Ouder: geen veld.
  static let versie = 1
  enum CodingKeys: String, CodingKey { case servers, goedgekeurd, versie }
  init(servers: [MCPServer] = [], goedgekeurd: [String] = []) { self.servers = servers; self.goedgekeurd = goedgekeurd }
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    // Geen lijst waar een lijst hoort: dan het hele bestand niet (op slot), niet stil leeg.
    servers = (try c.decodeIfPresent([MCPLos<MCPServer>].self, forKey: .servers) ?? []).compactMap(\.waarde)
    goedgekeurd = (try? c.decodeIfPresent([String].self, forKey: .goedgekeurd)) ?? []
  }
  func encode(to e: Encoder) throws {
    var c = e.container(keyedBy: CodingKeys.self)
    try c.encode(servers, forKey: .servers); try c.encode(goedgekeurd, forKey: .goedgekeurd); try c.encode(Self.versie, forKey: .versie)
  }
}

/// mcp.kamelo (data-audit 5 nov, D-02 en D-03):
/// - Een server die deze versie niet kan lezen (een nieuwere Melo) blijft ongewijzigd in het bestand staan.
/// - Staat het bestand er maar opent het niet (geen sleutel, een andere sleutel, geen geldige inhoud), dan schrijft Melo er
///   niet overheen: eerst maakte "Voeg toe" dan een nieuwe lijst met één server, en waren je andere servers weg. Opent de
///   sleutel het niet, dan komt er een kopie naast (mcp.kamelo.kapot).
enum MCPOpslagKluis {
  static var bestand: URL { Kluis.map.appendingPathComponent("mcp.kamelo") }
  static var kopie: URL { bestand.appendingPathExtension("kapot") }
  /// Het bestand staat er maar kon niet worden gelezen: niet schrijven.
  nonisolated(unsafe) private(set) static var opSlot = false
  /// Servers die niet te lezen waren, zoals ze in het bestand stonden.
  nonisolated(unsafe) private static var onbekend: [Any] = []

  /// Nil: geen bestand, of op slot (zie `opSlot`).
  static func lees() -> MCPOpslag? {
    opSlot = false; onbekend = []
    guard FileManager.default.fileExists(atPath: bestand.path) else { return nil }
    guard let k = Kluis.sleutel() else { opSlot = true; return nil }
    guard let data = try? Data(contentsOf: bestand), let doos = try? AES.GCM.SealedBox(combined: data),
          let open = try? AES.GCM.open(doos, using: k), let o = try? JSONDecoder().decode(MCPOpslag.self, from: open),
          let ruw = (try? JSONSerialization.jsonObject(with: open)) as? [String: Any] else { return kapot() }
    let alle = ruw["servers"] as? [Any] ?? []
    if alle.count != o.servers.count {
      // Welke er niet lazen: per stuk opnieuw proberen, de rest ongewijzigd bewaren.
      onbekend = alle.filter { e in
        guard let d = try? JSONSerialization.data(withJSONObject: e) else { return true }
        return (try? JSONDecoder().decode(MCPServer.self, from: d)) == nil
      }
    }
    return o
  }
  private static func kapot() -> MCPOpslag? {
    if !FileManager.default.fileExists(atPath: kopie.path) { try? FileManager.default.copyItem(at: bestand, to: kopie) }
    opSlot = true
    return nil
  }

  /// Geeft terug of het bewaard is. Op slot: nooit.
  @discardableResult static func schrijf(_ o: MCPOpslag) -> Bool {
    guard !opSlot, let k = Kluis.sleutel(), var json = try? JSONEncoder().encode(o) else { return false }
    if !onbekend.isEmpty {
      guard var ruw = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any] else { return false }
      ruw["servers"] = (ruw["servers"] as? [Any] ?? []) + onbekend
      guard let samen = try? JSONSerialization.data(withJSONObject: ruw) else { return false }
      json = samen
    }
    guard let doos = try? AES.GCM.seal(json, using: k).combined else { return false }
    try? FileManager.default.createDirectory(at: Kluis.map, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    guard (try? doos.write(to: bestand, options: .atomic)) != nil else { return false }
    try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: bestand.path)
    return true
  }

  /// Delete data: het bestand en wat hier nog in het geheugen stond.
  static func wis() {
    try? FileManager.default.removeItem(at: bestand); try? FileManager.default.removeItem(at: kopie)
    opSlot = false; onbekend = []
  }
}

enum MCPSleutel {
  private static func basis(_ id: UUID) -> [String: Any] {
    [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "eu.kamelo.melo.mcp", kSecAttrAccount as String: id.uuidString]
  }
  static func lees(_ id: UUID) -> String? {
    var q = basis(id); q[kSecReturnData as String] = true
    var uit: CFTypeRef?
    guard Sleutelkast.kopieer(q as CFDictionary, &uit) == errSecSuccess, let d = uit as? Data else { return nil }
    return String(data: d, encoding: .utf8)
  }
  static func bewaar(_ t: String?, _ id: UUID) {
    Sleutelkast.wis(basis(id) as CFDictionary)
    guard let t, !t.isEmpty else { return }
    var q = basis(id); q[kSecValueData as String] = Data(t.utf8)
    Sleutelkast.voegToe(q as CFDictionary, nil)
  }
}

// MARK: - tools

/// Eén tool van een server. Het schema blijft JSON (Data), zodat het tussen threads mag.
struct MCPTool: Sendable, Identifiable {
  let server: UUID
  let serverNaam: String
  let naam: String
  let uitleg: String
  let schema: Data
  /// De naam voor Gemma: mcp_<server>_<merk>_<tool>, hooguit 64 tekens, alleen letters, cijfers en _.
  let gemmaNaam: String
  /// De server zegt dat deze tool niets verandert (annotations.readOnlyHint). Alleen dan zonder vraag vooraf.
  let leesAlleen: Bool
  var id: String { gemmaNaam }
}

enum MCPFout: Error, LocalizedError {
  case adres, start(String), antwoord(String), server(String), tijd
  var errorDescription: String? {
    switch self {
    case .adres: L("Dat adres klopt niet.", "That address isn’t valid.")
    case .start(let s): L("De server startte niet: \(s)", "The server didn’t start: \(s)")
    case .antwoord(let s): L("Onverwacht antwoord: \(s)", "Unexpected answer: \(s)")
    case .server(let s): s
    case .tijd: L("De server antwoordde niet op tijd.", "The server didn’t answer in time.")
    }
  }
}

// MARK: - verbinding

/// Eén verbinding met een server: initialize, daarna tools/list en tools/call.
actor MCPVerbinding {
  let server: MCPServer
  private let token: String?
  private var volgende = 1
  private var sessie: String?
  private var klaar = false
  // stdio
  private var proces: Process?
  private var schrijf: FileHandle?
  private var wachtend: [Int: CheckedContinuation<[String: Any], Error>] = [:]
  private var foutTekst = ""
  /// De tools die deze server noemde (tools/list): welke alleen lezen. Een onbekende tool telt als iets dat verandert.
  private var bekend: [String: MCPTool] = [:]

  init(_ s: MCPServer, token: String?) { server = s; self.token = token }

  func start() async throws {
    guard !klaar else { return }
    if !server.opInternet { try startProces() }
    let r = try await vraag("initialize", ["protocolVersion": "2025-06-18", "capabilities": [String: Any](),
                                           "clientInfo": ["name": "Melo", "version": "1.1"]])
    guard r["protocolVersion"] != nil else { throw MCPFout.antwoord("initialize") }
    try await meld("notifications/initialized")
    klaar = true
  }

  func tools() async throws -> [MCPTool] {
    try await start()
    var uit: [MCPTool] = []
    var cursor: String?
    var gezien: Set<String> = []
    repeat {
      let r = try await vraag("tools/list", cursor.map { ["cursor": $0] } ?? [:])
      for t in r["tools"] as? [[String: Any]] ?? [] {
        guard let n = t["name"] as? String else { continue }
        let schema = (try? JSONSerialization.data(withJSONObject: t["inputSchema"] as? [String: Any] ?? ["type": "object", "properties": [String: Any]()])) ?? Data("{}".utf8)
        let veilig = String(n.map { $0.isLetter || $0.isNumber ? $0 : "_" }.filter(\.isASCII))
        let gemmaNaam = String("mcp_\(server.kort)_\(server.merk)_\(veilig)".prefix(64))
        // Twee tools die op dezelfde naam uitkomen (a-b en a_b, of na 64 tekens): alleen de eerste, anders riep Gemma de verkeerde aan.
        guard gezien.insert(gemmaNaam).inserted else { continue }
        let leesAlleen = ((t["annotations"] as? [String: Any])?["readOnlyHint"] as? Bool) == true
        uit.append(MCPTool(server: server.id, serverNaam: server.naam, naam: n, uitleg: (t["description"] as? String) ?? "",
                           schema: schema, gemmaNaam: gemmaNaam, leesAlleen: leesAlleen))
      }
      cursor = r["nextCursor"] as? String
    } while cursor != nil && uit.count < 200
    for t in uit { bekend[t.naam] = t }
    return uit
  }

  /// Een tool aanroepen; de tekst uit het antwoord (content van het type text) komt terug.
  /// De poort (16 nov, release-review): een tool die niet als alleen-lezen bekendstaat, alleen met jouw tik voor precies deze
  /// aanroep (de kaart in MCPKluis.roep), je regels, en in een proef niets. Hier, vlak voor het verzoek: geldt voor elke aanroeper.
  func roep(_ tool: String, _ args: [String: Any], toestemming: Toestemming? = nil) async throws -> String {
    // De uitgang (28 nov, pen test): elke aanroep, ook van een tool die zichzelf alleen-lezen noemt. De argumenten gaan naar de
    // server; daar mag geen geheim, geen hele mail of bestand, en in een besmet gesprek geen adres of zoekwoord van buiten in.
    if case .nee(let z) = Uitgang.mag(Uitgang.Verzoek(kanaal: .koppeling, aan: [server.naam], tekst: String(decoding: (try? JSONSerialization.data(withJSONObject: args, options: [.sortedKeys, .withoutEscapingSlashes])) ?? Data(), as: UTF8.self), dienst: "mcp:" + server.naam)) {
      return "Not done in \(server.naam): \(z) Say so in one sentence."
    }
    if bekend[tool]?.leesAlleen != true {
      let h = bekend[tool].map { MCPKluis.handeling($0, args) }
        ?? Handeling(soort: .wijzigen, dienst: "mcp:" + server.naam, doelen: [tool], actie: tool, inhoud: Poort.afdruk(MCPKluis.toon(args)), uitgaand: MCPKluis.toon(args))
      switch Poort.mag(h, toestemming) {
      case .nee(let z): return "Not done in \(server.naam): \(z) Say so in one sentence."
      case .nep: return "Test mode: nothing was done in \(server.naam)."
      case .ja: break
      }
    }
    try await start()
    let r = try await vraag("tools/call", ["name": tool, "arguments": args])
    let teksten = (r["content"] as? [[String: Any]] ?? []).compactMap { c -> String? in
      if let t = c["text"] as? String { return t }
      if let res = c["resource"] as? [String: Any], let t = res["text"] as? String { return t }
      return nil
    }
    var tekst = teksten.joined(separator: "\n")
    if tekst.isEmpty, let s = r["structuredContent"], let d = try? JSONSerialization.data(withJSONObject: s) { tekst = String(decoding: d, as: UTF8.self) }
    // Buitenschoon (28 nov): het antwoord van een MCP-server is tekst van buiten (geen onzichtbare tekens, geen verborgen
    // HTML), en maakt het gesprek besmet (Buitenschoon.Melder.buiten).
    tekst = Buitenschoon.schoon(tekst)
    if (r["isError"] as? Bool) == true { return "Error from \(server.naam): \(tekst)" }
    return tekst.isEmpty ? "(no result)" : tekst
  }

  func stop() {
    proces?.terminate()
    for (_, c) in wachtend { c.resume(throwing: MCPFout.server("gestopt")) }
    wachtend = [:]
    klaar = false
  }

  // MARK: JSON-RPC

  private func vraag(_ methode: String, _ params: [String: Any]) async throws -> [String: Any] {
    let id = volgende; volgende += 1
    let bericht: [String: Any] = ["jsonrpc": "2.0", "id": id, "method": methode, "params": params]
    let antwoord = server.opInternet ? try await post(bericht, id: id) : try await stdio(bericht, id: id)
    if let f = antwoord["error"] as? [String: Any] { throw MCPFout.server((f["message"] as? String) ?? "\(f)") }
    return antwoord["result"] as? [String: Any] ?? [:]
  }

  private func meld(_ methode: String) async throws {
    let bericht: [String: Any] = ["jsonrpc": "2.0", "method": methode]
    if server.opInternet { _ = try? await post(bericht, id: nil) }
    else { try schrijfRegel(bericht) }
  }

  // MARK: Streamable HTTP

  private func post(_ bericht: [String: Any], id: Int?) async throws -> [String: Any] {
    guard let url = URL(string: server.adres) else { throw MCPFout.adres }
    var r = URLRequest(url: url, timeoutInterval: 60)
    r.httpMethod = "POST"
    r.setValue("application/json", forHTTPHeaderField: "Content-Type")
    r.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
    r.setValue("2025-06-18", forHTTPHeaderField: "MCP-Protocol-Version")
    if let sessie { r.setValue(sessie, forHTTPHeaderField: "Mcp-Session-Id") }
    if let token, !token.isEmpty { r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
    r.httpBody = try JSONSerialization.data(withJSONObject: bericht)
    let (d, a) = try await URLSession(configuration: .ephemeral).data(for: r)
    let h = a as? HTTPURLResponse
    if let s = h?.value(forHTTPHeaderField: "Mcp-Session-Id") { sessie = s }
    guard let id else { return [:] }
    let code = h?.statusCode ?? 0
    if code == 401 || code == 403 { throw MCPFout.server(L("Deze dienst laat me er niet in. Koppel hem opnieuw.", "This service won’t let me in. Connect it again.")) }
    guard (200..<300).contains(code) else { throw MCPFout.server("HTTP \(code): \(String(decoding: d.prefix(200), as: UTF8.self))") }
    // SSE mag \r\n als regeleinde hebben (DeepWiki doet dat).
    let tekst = String(decoding: d, as: UTF8.self).replacingOccurrences(of: "\r\n", with: "\n")
    if (h?.value(forHTTPHeaderField: "Content-Type") ?? "").contains("text/event-stream") {
      // SSE: elk "data:"-blok is een JSON-RPC-bericht; het antwoord is het bericht met ons id.
      for blok in tekst.components(separatedBy: "\n\n") {
        let data = blok.split(separator: "\n").filter { $0.hasPrefix("data:") }.map { $0.dropFirst(5).trimmingCharacters(in: .whitespaces) }.joined()
        if let j = try? JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: Any], (j["id"] as? Int) == id { return j }
      }
      throw MCPFout.antwoord(String(tekst.prefix(200)))
    }
    guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { throw MCPFout.antwoord(String(tekst.prefix(200))) }
    return j
  }

  // MARK: stdio

  private func startProces() throws {
    let p = Process()
    // Een gewone opdracht (woorden, eventueel tussen aanhalingstekens) gaat als losse woorden naar /usr/bin/env, met het PATH
    // van je login-shell, zodat npx, uvx en node gevonden worden zoals in Terminal. Dan leest geen shell de opdracht. Alleen
    // met tekens die een shell nodig hebben ($, |, ;, ~, …) via zsh -lc. Beide pas na jouw goedkeuring (MCP.magStarten).
    if let woorden = Self.woorden(server.adres) {
      p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
      p.arguments = woorden
      var omgeving = ProcessInfo.processInfo.environment
      if let pad = Self.loginPad { omgeving["PATH"] = pad }
      p.environment = omgeving
    } else {
      p.executableURL = URL(fileURLWithPath: "/bin/zsh")
      p.arguments = ["-lc", server.adres]
    }
    let invoer = Pipe(), uitvoer = Pipe(), fouten = Pipe()
    p.standardInput = invoer; p.standardOutput = uitvoer; p.standardError = fouten
    do { try p.run() } catch { throw MCPFout.start(error.localizedDescription) }
    proces = p; schrijf = invoer.fileHandleForWriting
    let lees = uitvoer.fileHandleForReading, foutLees = fouten.fileHandleForReading
    // Regel voor regel lezen met een eigen buffer (FileHandle.bytes.lines gaf op een pipe niets door, toets 5 nov).
    let buffer = OSAllocatedUnfairLock<Data>(initialState: Data())
    lees.readabilityHandler = { [weak self] h in
      let stuk = h.availableData
      if stuk.isEmpty { h.readabilityHandler = nil; Task { await self?.dicht() }; return }
      let regels: [Data] = buffer.withLock { b in
        b.append(stuk)
        var uit: [Data] = []
        while let n = b.firstIndex(of: 0x0A) { uit.append(b[b.startIndex..<n]); b.removeSubrange(b.startIndex...n) }
        return uit
      }
      for r in regels {
        guard let j = try? JSONSerialization.jsonObject(with: r) as? [String: Any], let id = (j["id"] as? NSNumber)?.intValue else { continue }
        Task { await self?.ontvang(id, j) }
      }
    }
    foutLees.readabilityHandler = { [weak self] h in
      let stuk = h.availableData
      if stuk.isEmpty { h.readabilityHandler = nil; return }
      let t = String(decoding: stuk, as: UTF8.self)
      Task { await self?.foutRegel(t) }
    }
  }

  /// De opdracht als losse woorden, of nil als er iets in staat wat alleen een shell begrijpt. Aanhalingstekens mogen
  /// ('…' letterlijk, "…" zonder $, ` of \), zoals python3 -I '/pad met spatie/server.py'.
  static func woorden(_ opdracht: String) -> [String]? {
    let shell = Set("$`;|&<>(){}*?[]!#~\\\n\r")
    var uit: [String] = [], woord = "", bezig = false
    var tussen: Character?
    for c in opdracht {
      if let q = tussen {
        if c == q { tussen = nil } else if q == "\"" && "$`\\".contains(c) { return nil } else { woord.append(c) }
        continue
      }
      if c == "'" || c == "\"" { tussen = c; bezig = true; continue }
      if shell.contains(c) { return nil }
      if c == " " || c == "\t" { if bezig { uit.append(woord); woord = ""; bezig = false }; continue }
      woord.append(c); bezig = true
    }
    guard tussen == nil else { return nil }
    if bezig { uit.append(woord) }
    return uit.isEmpty ? nil : uit
  }

  /// Het PATH zoals in Terminal (een app van het Dock krijgt alleen /usr/bin:/bin:/usr/sbin:/sbin). Eén keer opgehaald.
  static let loginPad: String? = {
    let p = Process(), uit = Pipe()
    p.executableURL = URL(fileURLWithPath: "/bin/zsh")
    p.arguments = ["-lc", "printf %s \"$PATH\""]
    p.standardOutput = uit; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return nil }
    let d = uit.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    let pad = String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    return pad.isEmpty ? nil : pad
  }()

  private func foutRegel(_ r: String) { foutTekst = String((foutTekst + "\n" + r).suffix(400)) }
  private func ontvang(_ id: Int, _ j: [String: Any]) { wachtend.removeValue(forKey: id)?.resume(returning: j) }
  private func dicht() {
    let f = foutTekst.trimmingCharacters(in: .whitespacesAndNewlines)
    for (_, c) in wachtend { c.resume(throwing: MCPFout.start(f.isEmpty ? L("de server stopte", "the server stopped") : f)) }
    wachtend = [:]; klaar = false
  }

  private func schrijfRegel(_ bericht: [String: Any]) throws {
    guard let schrijf else { throw MCPFout.start(L("niet gestart", "not started")) }
    var d = try JSONSerialization.data(withJSONObject: bericht)
    d.append(0x0A)
    try schrijf.write(contentsOf: d)
  }

  private func stdio(_ bericht: [String: Any], id: Int) async throws -> [String: Any] {
    let wacht = Task { [weak self] in
      try? await Task.sleep(for: .seconds(90))
      await self?.verloopt(id)
    }
    defer { wacht.cancel() }
    return try await withCheckedThrowingContinuation { c in
      wachtend[id] = c
      do { try schrijfRegel(bericht) } catch { wachtend.removeValue(forKey: id)?.resume(throwing: error) }
    }
  }
  private func verloopt(_ id: Int) { wachtend.removeValue(forKey: id)?.resume(throwing: MCPFout.tijd) }
}

// MARK: - de servers van deze Mac

/// Wat Gemma mag gebruiken, los van de main actor (GemmaSessie maakt zijn tools buiten de main actor).
enum MCPKluis {
  private static let stand = OSAllocatedUnfairLock<(tools: [MCPTool], verbindingen: [UUID: MCPVerbinding])>(initialState: ([], [:]))
  static var tools: [MCPTool] { stand.withLock { $0.tools } }
  /// Verandert als er tools bij komen of weggaan: dan krijgt een gesprek bij de volgende vraag een nieuwe sessie (Melo.swift).
  static var sleutel: String { stand.withLock { $0.tools.map(\.gemmaNaam).joined(separator: ",") } }
  static func zet(_ t: [MCPTool], _ v: [UUID: MCPVerbinding]) { stand.withLock { $0 = (t, v) } }
  /// Hooguit zoveel tools gaan naar Gemma: elke tool kost plek in het gesprek.
  static let maxTools = 12

  /// Hoe vaak Gemma een MCP-tool aanriep (voor de toets en het logboek).
  static let aanroepen = OSAllocatedUnfairLock<[String]>(initialState: [])

  /// Vraagt jou of een tool die iets verandert mag (MCPToestemming): de kaart, en na Doe het de tik voor precies deze aanroep.
  /// De toetsen zetten hier hun eigen antwoord.
  nonisolated(unsafe) static var vraagToestemming: @Sendable (MCPTool, String, Handeling) async -> Toestemming? = { t, a, h in
    await MCPToestemming.vraag(t, args: a, handeling: h)
  }

  /// De vingerafdruk van een aanroep (16 nov, release-review: een tool die iets verandert ging na de kaart zonder poort):
  /// de server, de tool en precies deze argumenten. Versturen en verwijderen zoals de kaart ze noemt, de rest wijzigen.
  static func handeling(_ t: MCPTool, _ args: [String: Any]) -> Handeling {
    let soort: Handeling.Soort = switch GoedkeuringRegels.soort(mcp: t.naam, leesAlleen: false) {
    case .verstuur?: .versturen
    case .verwijder?: .verwijderen
    default: .wijzigen
    }
    return Handeling(soort: soort, dienst: "mcp:" + t.serverNaam, doelen: [t.naam], actie: t.naam, inhoud: Poort.afdruk(toon(args)), uitgaand: toon(args))
  }

  /// - Parameter onvertrouwd: in deze beurt zit tekst die niet van jou komt (mail, bestand, zoekresultaat). Dan doet Melo
  ///   niets wat iets verandert, ook niet na een vraag: zo'n tekst kan precies om die vraag gevraagd hebben.
  static func roep(_ gemmaNaam: String, _ args: [String: Any], onvertrouwd: Bool = false) async -> String? {
    aanroepen.withLock { $0.append(gemmaNaam) }
    let (tool, verbinding): (MCPTool?, MCPVerbinding?) = stand.withLock { s in
      let t = s.tools.first { $0.gemmaNaam == gemmaNaam }
      return (t, t.flatMap { s.verbindingen[$0.server] })
    }
    guard let tool, let verbinding else { return nil }
    var tik: Toestemming? = nil
    if !tool.leesAlleen {
      if onvertrouwd {
        return "Not done: this question contains text from mail, a file or the web, so \(tool.serverNaam) can only be read now. Tell the user to ask for this action in a new message of their own."
      }
      guard let t = await vraagToestemming(tool, toon(args), handeling(tool, args)) else {
        return "The user declined this action in \(tool.serverNaam). Nothing was done. Say so in one sentence and don't try it again."
      }
      tik = t
    }
    // De poort zit in MCPVerbinding.roep, vlak voor het verzoek (jouw tik, je regels, de proef).
    do { return String(try await verbinding.roep(tool.naam, args, toestemming: tik).prefix(6000)) }
    catch { return "Error from \(tool.serverNaam): \(error.localizedDescription)" }
  }

  /// De argumenten leesbaar voor op de kaart: ingesprongen JSON, hooguit 800 tekens.
  static func toon(_ args: [String: Any]) -> String {
    guard !args.isEmpty else { return "" }
    let d = (try? JSONSerialization.data(withJSONObject: args, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])) ?? Data()
    let t = String(decoding: d, as: UTF8.self)
    return t.count > 800 ? String(t.prefix(800)) + "\n…" : t
  }
}

/// De vraag vóór een MCP-tool die iets verandert: sinds 12 nov de algemene goedkeuringskaart (Goedkeuring.swift), met wat
/// de tool doet, de dienst en de argumenten. Is er geen kaart in beeld (geen venster open), dan een venster van macOS.
@MainActor enum MCPToestemming {
  static func vraag(_ t: MCPTool, args: String, handeling: Handeling) async -> Toestemming? {
    await Goedkeuring.gedeeld.vraagMetTik(.init(soort: GoedkeuringRegels.soort(mcp: t.naam, leesAlleen: t.leesAlleen) ?? .wijzig,
                                                waar: t.serverNaam, wat: t.naam, detail: args, handeling: handeling))
  }
}

@MainActor final class MCP: ObservableObject {
  static let gedeeld = MCP()
  @Published private(set) var servers: [MCPServer] = []
  /// Per server: de tools, of wat er misging.
  @Published private(set) var tools: [UUID: [MCPTool]] = [:]
  @Published private(set) var fout: [UUID: String] = [:]
  @Published private(set) var bezig: Set<UUID> = []
  /// SHA-256 van de opdrachten op deze Mac die jij goedkeurde (MCPOpslag).
  @Published private(set) var goedgekeurd: Set<String> = []
  /// mcp.kamelo staat er maar kon niet worden gelezen: wat je nu toevoegt, wordt niet bewaard (MCPOpslagKluis).
  @Published private(set) var opSlot = false
  private var verbindingen: [UUID: MCPVerbinding] = [:]

  init() {
    let oud = UserDefaults.standard.data(forKey: "mcpServers")
    if let o = MCPOpslagKluis.lees() {
      servers = o.servers; goedgekeurd = Set(o.goedgekeurd)
    } else if MCPOpslagKluis.opSlot {
      opSlot = true
      return   // niets overzetten of weghalen: de oude lijst in UserDefaults (als die er nog is) blijft staan
    } else if !FileManager.default.fileExists(atPath: MCPOpslagKluis.bestand.path), let oud,
              let s = (try? JSONDecoder().decode([MCPLos<MCPServer>].self, from: oud))?.compactMap(\.waarde) {
      // Eén keer over uit UserDefaults. Een opdracht op deze Mac is daarmee nog niet goedgekeurd: die vraagt Melo eerst.
      servers = s
      guard MCPOpslagKluis.schrijf(MCPOpslag(servers: s)) else { return }   // niet gelukt: de oude lijst blijft staan
    }
    if oud != nil { UserDefaults.standard.removeObject(forKey: "mcpServers") }
  }

  nonisolated static func vingerafdruk(_ t: String) -> String { SHA256.hash(data: Data(t.utf8)).map { String(format: "%02x", $0) }.joined() }

  /// Op internet altijd; op deze Mac alleen als jij precies deze opdracht goedkeurde.
  func magStarten(_ s: MCPServer) -> Bool { s.opInternet || goedgekeurd.contains(Self.vingerafdruk(s.adres)) }

  /// Jij keurt de opdracht van deze server goed (MCPDetail, of "Voeg toe" in MCPNieuw waar de opdracht in beeld staat).
  func keurGoed(_ id: UUID) {
    guard let s = servers.first(where: { $0.id == id }) else { return }
    goedgekeurd.insert(Self.vingerafdruk(s.adres)); bewaar()
    if s.aan { Task { await vernieuw(id) } }
  }

  /// - Parameter goedgekeurd: de opdracht stond in beeld toen je op "Voeg toe" klikte.
  func voegToe(naam: String, adres: String, token: String?, goedgekeurd ok: Bool = false) {
    let s = MCPServer(naam: naam.trimmingCharacters(in: .whitespaces), adres: adres.trimmingCharacters(in: .whitespacesAndNewlines))
    MCPSleutel.bewaar(token, s.id)
    if ok, !s.opInternet { goedgekeurd.insert(Self.vingerafdruk(s.adres)) }
    servers.append(s); bewaar()
    Task { await vernieuw(s.id) }
  }
  func verwijder(_ id: UUID) {
    Task { await verbindingen[id]?.stop() }
    verbindingen[id] = nil; tools[id] = nil; fout[id] = nil
    MCPSleutel.bewaar(nil, id)
    if let s = servers.first(where: { $0.id == id }), !servers.contains(where: { $0.id != id && $0.adres == s.adres }) {
      goedgekeurd.remove(Self.vingerafdruk(s.adres))
    }
    servers.removeAll { $0.id == id }; bewaar(); publiceer()
  }
  func zet(_ id: UUID, aan: Bool) {
    guard let i = servers.firstIndex(where: { $0.id == id }) else { return }
    servers[i].aan = aan; bewaar()
    if aan { Task { await vernieuw(id) } } else { publiceer() }
  }

  /// Alle servers die aan staan opnieuw verbinden en hun tools ophalen. Een opdracht op deze Mac die je niet goedkeurde start niet.
  func vernieuwAlles() async { for s in servers where s.aan && magStarten(s) { await vernieuw(s.id) } }

  func vernieuw(_ id: UUID) async {
    guard let s = servers.first(where: { $0.id == id }) else { return }
    guard magStarten(s) else { tools[id] = nil; fout[id] = nil; publiceer(); return }
    bezig.insert(id); fout[id] = nil
    defer { bezig.remove(id) }
    await verbindingen[id]?.stop()
    let v = MCPVerbinding(s, token: MCPSleutel.lees(id))
    verbindingen[id] = v
    do { tools[id] = try await v.tools() }
    catch { tools[id] = nil; fout[id] = error.localizedDescription }
    publiceer()
  }

  private func publiceer() {
    let aan = servers.filter(\.aan).map(\.id)
    // Dezelfde naam twee keer (hooguit bij twee servers met dezelfde naam én hetzelfde merk): alleen de eerste.
    var gezien: Set<String> = []
    let lijst = aan.flatMap { tools[$0] ?? [] }.filter { gezien.insert($0.gemmaNaam).inserted }
    MCPKluis.zet(Array(lijst.prefix(MCPKluis.maxTools)), verbindingen.filter { aan.contains($0.key) })
  }
  private func bewaar() { MCPOpslagKluis.schrijf(MCPOpslag(servers: servers, goedgekeurd: goedgekeurd.sorted())) }

  /// Delete data (GegevensWissen): alle servers en hun verbindingen weg, ook uit het geheugen; de tokens in de sleutelhanger
  /// wist GegevensWissen zelf (dienst eu.kamelo.melo.mcp).
  func wisAlles() {
    let weg = Array(verbindingen.values)
    Task { for v in weg { await v.stop() } }
    verbindingen = [:]; servers = []; tools = [:]; fout = [:]; bezig = []; goedgekeurd = []; opSlot = false
    MCPOpslagKluis.wis()
    UserDefaults.standard.removeObject(forKey: "mcpServers")
    publiceer()
  }
}
