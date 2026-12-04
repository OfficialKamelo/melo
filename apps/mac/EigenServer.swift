// Eigen server (28 nov 2026): Ollama, LM Studio, llama.cpp of vLLM, OpenAI-compatibel. Alleen Mac. Ontwerp: ROADMAP.md §3.3, mockup 5c.
// Zoals Nod: serveradres (standaard http://localhost:11434/v1), optionele sleutel, Verbind.
// Alleen modellen die tools kunnen gebruiken. Waarschuwing onder 65.536 context. Klein testverzoek bij kiezen en bij opstarten.
import Foundation

struct EigenServer: Sendable {
  let adres: URL
  let sleutel: String?
  var sessie: URLSession = .shared

  /// Bekende adressen, voor de knopjes onder het veld.
  static let ollama = "http://localhost:11434/v1"
  static let vllm = "http://localhost:8000/v1"
  static let llamaCpp = "http://localhost:8080/v1"
  static let lmStudio = "http://localhost:1234/v1"
  static let nodigeContext = 65_536

  /// Maakt een adres van wat de gebruiker typte. "localhost:11434" wordt "http://localhost:11434/v1".
  /// Alleen http(s), geen gebruikersnaam in het adres. http alleen naar dit toestel of het eigen netwerk.
  static func adres(_ tekst: String) -> URL? {
    var t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return nil }
    if !t.contains("://") { t = "http://" + t }
    guard var c = URLComponents(string: t), let s = c.scheme?.lowercased(), s == "http" || s == "https",
          let h = c.host, !h.isEmpty, c.user == nil, c.password == nil else { return nil }
    if s == "http" && !Self.lokaal(h) { return nil }
    while c.path.hasSuffix("/") { c.path.removeLast() }
    if !c.path.hasSuffix("/v1") { c.path += "/v1" }
    c.query = nil; c.fragment = nil
    return c.url
  }

  /// Dit toestel of het eigen netwerk (dan mag http; daarbuiten alleen https).
  static func lokaal(_ host: String) -> Bool {
    let h = host.lowercased()
    if h == "localhost" || h == "127.0.0.1" || h == "::1" || h.hasSuffix(".local") { return true }
    let d = h.split(separator: ".").compactMap { Int($0) }
    guard d.count == 4 else { return false }
    return d[0] == 10 || (d[0] == 192 && d[1] == 168) || (d[0] == 172 && (16...31).contains(d[1]))
  }

  struct Model: Equatable, Sendable, Identifiable {
    let id: String
    let tools: Bool?      // nil = de server zegt het niet
    let context: Int?
    var genoegContext: Bool { (context ?? Self.onbekend) >= EigenServer.nodigeContext }
    static let onbekend = Int.max
  }

  enum Fout: Error, Equatable {
    case onbereikbaar, geenModellen, sleutelFout, geenAntwoord
    var zin: String {
      switch self {
      case .onbereikbaar: L("Ik kan je server niet bereiken. Staat hij aan?", "I can’t reach your server. Is it running?", "Ich erreiche deinen Server nicht. Läuft er?")
      case .geenModellen: L("Je server heeft geen model dat tools kan gebruiken.", "Your server has no model that can use tools.", "Dein Server hat kein Modell, das Tools nutzen kann.")
      case .sleutelFout: L("De sleutel klopt niet.", "The key is wrong.", "Der Schlüssel stimmt nicht.")
      case .geenAntwoord: L("Het model gaf geen antwoord.", "The model didn’t answer.", "Das Modell hat nicht geantwortet.")
      }
    }
  }

  private func verzoek(_ pad: String, body: Data? = nil, wacht: TimeInterval) -> URLRequest {
    var r = URLRequest(url: adres.appendingPathComponent(pad), timeoutInterval: wacht)
    r.httpMethod = body == nil ? "GET" : "POST"
    r.setValue("application/json", forHTTPHeaderField: "Accept")
    if let body { r.httpBody = body; r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
    if let s = sleutel, !s.isEmpty { r.setValue("Bearer \(s)", forHTTPHeaderField: "Authorization") }
    return r
  }

  private func haal(_ r: URLRequest) async throws -> Data {
    let (d, a): (Data, URLResponse)
    do { (d, a) = try await sessie.data(for: r) } catch { throw Fout.onbereikbaar }
    let code = (a as? HTTPURLResponse)?.statusCode ?? 0
    if code == 401 || code == 403 { throw Fout.sleutelFout }
    guard (200..<300).contains(code) else { throw Fout.onbereikbaar }
    return d
  }

  /// GET /v1/models. Modellen die zeggen dat ze geen tools kunnen, vallen weg. Zegt de server niets, dan blijft het model,
  /// en de testvraag beslist.
  func modellen() async throws -> [Model] {
    let lijst = Self.leesModellen(try await haal(verzoek("models", wacht: 5))).filter { $0.tools != false }
    guard !lijst.isEmpty else { throw Fout.geenModellen }
    return lijst
  }

  /// Leest de OpenAI-vorm {"data":[{"id":..}]}, met de extra velden van Ollama, LM Studio en vLLM als ze er zijn.
  static func leesModellen(_ d: Data) -> [Model] {
    guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let rijen = j["data"] as? [[String: Any]] else { return [] }
    return rijen.compactMap { r in
      guard let id = r["id"] as? String, !id.isEmpty else { return nil }
      var tools: Bool?
      if let c = r["capabilities"] as? [String] { tools = c.contains("tools") }
      else if let c = r["capabilities"] as? [String: Any], let t = c["tool_use"] as? Bool ?? c["tools"] as? Bool { tools = t }
      let ctx = (r["max_model_len"] as? Int) ?? (r["context_length"] as? Int) ?? (r["max_context_length"] as? Int)
      return Model(id: id, tools: tools, context: ctx)
    }
  }

  /// Eén chatbeurt. Lage temperatuur, zoals overal waar Melo acties kiest.
  func vraag(_ berichten: [ChatBericht], model: String, maxTokens: Int) async throws -> String {
    struct Vraag: Encodable { let model: String; let messages: [ChatBericht]; let max_tokens: Int; let temperature: Double; let stream: Bool }
    let body = try JSONEncoder().encode(Vraag(model: model, messages: berichten, max_tokens: maxTokens, temperature: 0, stream: false))
    let d = try await haal(verzoek("chat/completions", body: body, wacht: 120))
    guard let t = Self.leesAntwoord(d) else { throw Fout.geenAntwoord }
    return t
  }

  static func leesAntwoord(_ d: Data) -> String? {
    guard let k = leesKeuze(d), !k.tekst.isEmpty else { return nil }
    return k.tekst
  }

  /// Het eerste antwoord uit een chatantwoord (OpenAI-vorm). nil = geen chatantwoord. Lege of ontbrekende content = ""
  /// (2 dec: een denkend model dat alle tokens opmaakte geeft status 200 zonder tekst; dat is geen storing).
  /// afgekapt: finish_reason "length".
  static func leesKeuze(_ d: Data) -> (tekst: String, afgekapt: Bool)? {
    guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
          let c = (j["choices"] as? [[String: Any]])?.first,
          let m = c["message"] as? [String: Any] else { return nil }
    let t = (m["content"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    // Wat Melo doet (2 dec): gaf het model een redeneerveld terug, dan ingeklapt onder Nagedacht. Het antwoord blijft gelijk.
    if let r = MeloStappenRedenering.uit(d) { MeloStappen.gedeeld.nagedacht(r) }
    return (t, c["finish_reason"] as? String == "length")
  }

  /// Het kleine testverzoek bij kiezen en bij opstarten (zoals Nod). Gooit Fout als het niet werkt.
  func test(model: String) async throws {
    _ = try await vraag([.gebruiker("Say OK.")], model: model, maxTokens: 5)
  }
}
