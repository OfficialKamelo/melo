// Een antwoord op een bericht (22 okt 2026, koers "Your Artificial Intelligence"): je deelt of selecteert een bericht uit
// WhatsApp, Mail of Slack, en Melo schrijft wat jij terug kunt sturen. Bij een vraag ("kom je zaterdag?") drie korte
// opties: ja, nee en een die het openlaat, want het kleine model koos anders zelf een kant of verzon een tijd (toets 22 okt).
// Zonder vraag één antwoord. Een eigen, korte instructie: met de chat-instructies van Melo werd het een praatje als van
// een therapeut. De taal bepaalt de code (NaturalLanguage), niet het model. Jij kiest en verstuurt; Melo verstuurt niets.
// Hetzelfde bestand in melo-mac (Antwoord.swift): pas ze samen aan.
import Foundation
import FoundationModels
import NaturalLanguage

enum Antwoord {
  @Generable struct Opties {
    @Guide(description: "A short reply that says yes, thanks or agrees, in the first person, as the user")
    var ja: String
    @Guide(description: "A short, friendly reply that says no thanks or declines, in the first person, as the user")
    var nee: String
    @Guide(description: "A short reply that keeps it open (for example: I'll let you know soon), in the first person, as the user")
    var open: String
  }

  /// De taal van het bericht als Engelse naam voor de instructie, en de code ("nl").
  static func taal(_ bericht: String) -> (naam: String, code: String) {
    let r = NLLanguageRecognizer(); r.processString(bericht)
    let code = r.dominantLanguage?.rawValue ?? ""
    return (MeloTaal(rawValue: code)?.naam ?? "the language of the message", code)
  }

  /// Vraag je bij een afbeelding om een reactie ("wat zal ik hierop reageren?", "schrijf een antwoord", "reply to this")?
  /// Dan schrijft Melo wat jij terug kunt sturen, met dezelfde weg als ⌃⌥M (27 okt: Melo schreef de mail over en
  /// vertaalde hem in plaats van een reactie voor te stellen). "Wat is het antwoord op opgave 4" telt niet.
  static func isAntwoordVraag(_ vraag: String) -> Bool {
    let v = vraag.lowercased()
    let patronen = [#"\breage?e?r(en)?\b"#, #"terug ?(sturen|schrijven|zeggen|appen|mailen)"#, #"schrijf (een |mijn )?(antwoord|reactie|reply)"#,
                    #"antwoord (op|voor) (dit|deze|haar|hem|die|dat)"#, #"wat (moet|zal|kan|zou) ik (hier|er)?(op )?(zeggen|antwoorden|terug)"#,
                    #"\b(reply|respond)\b"#, #"what (should|do|can) i (say|answer|write) back"#, #"\bantworten\b|zurückschreiben"#]
    return patronen.contains { v.range(of: $0, options: .regularExpression) != nil }
  }

  /// De opties in de chat: kort en plakklaar, met de soort ervoor als het er drie zijn. `taal`: "nl", "en" of "de".
  static func inChat(_ opties: [String], taal: String) -> String {
    let t = ["nl": ("Drie opties om terug te sturen:", "Dit kun je terugsturen:", ["Ja", "Nee", "Later"]),
             "de": ("Drei Antworten zum Zurückschicken:", "Das kannst du zurückschicken:", ["Ja", "Nein", "Später"])][taal]
      ?? (Vertaling.van("Three replies you could send:"), Vertaling.van("You could send this back:"), ["Yes", "No", "Later"].map(Vertaling.van))
    if opties.count == 3 { return t.0 + "\n\n" + zip(t.2, opties).map { "**\($0):** \($1)" }.joined(separator: "\n\n") }
    return t.1 + "\n\n" + (opties.first ?? "")
  }

  /// Vraagt het bericht iets aan jou? Dan drie opties.
  static func isVraag(_ bericht: String) -> Bool { bericht.contains("?") }

  static func instructies(_ taal: String) -> String {
    "You draft text-message replies for the user. Someone else sent the user a message; you write what the user could send back, in the first person, as the user, one or two short casual sentences. Never add times, places or facts that are not in the message, and never say the user already did, made or decided something. A long email gets a short, polite reply that answers what it asks or offers (thanks, yes, no or maybe later). Never give advice or comfort as if you were a counsellor. Write in \(taal). Output only the reply."
  }

  /// De route (2 dec): de app zet hier Klusroute.lijn neer (AltijdKluis.swift). Met Melo Cloud of je eigen AI een lijn: dan
  /// schrijft dat model de voorstellen, nooit het model op dit toestel (lukt het niet, dan een fout en geen voorstel); nil: het
  /// model op dit toestel.
  nonisolated(unsafe) static var lijn: @Sendable () -> (@Sendable (String, String) async throws -> String)? = { nil }

  /// De opties om uit te kiezen: drie bij een vraag, anders één. Zonder aanhalingstekens of inleiding.
  static func opties(_ bericht: String) async throws -> [String] {
    let b = String(bericht.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1500))
    let t = taal(b)
    if let l = lijn() { return try await opties(b, taal: t.naam, via: l) }
    let s = LanguageModelSession(instructions: instructies(t.naam))
    // Een lange mail (een aanbod, een uitnodiging) ook drie: met één antwoord koos het model zelf een kant (27 okt).
    if isVraag(b) || b.count > 280 {
      let o = try await s.respond(to: "Message the user received: «\(b)»", generating: Opties.self, options: GenerationOptions(maximumResponseTokens: 400)).content
      return [o.ja, o.nee, o.open].map(plakklaar).filter { !$0.isEmpty }
    }
    // Een grens aan de lengte: het model van Apple bleef soms dezelfde zin herhalen tot het einde (toets 10 nov, "Ik voel me
    // echt rot…": honderd keer "Ik ben blij dat we dit kunnen doen…").
    return [plakklaar(try await s.respond(to: "Message the user received: «\(b)»\n\nWrite the user's reply.", options: GenerationOptions(maximumResponseTokens: 160)).content)]
  }

  /// Via de lijn (Melo Cloud of je eigen AI): drie als JSON {"ja", "nee", "open"}, anders één antwoord.
  static func opties(_ b: String, taal: String, via lijn: @Sendable (String, String) async throws -> String) async throws -> [String] {
    if isVraag(b) || b.count > 280 {
      let a = try await lijn(instructies(taal) + " Give three replies as JSON only: {\"ja\": a reply that says yes, thanks or agrees, \"nee\": a friendly reply that declines, \"open\": a reply that keeps it open}.",
                             "Message the user received: «\(b)»")
      guard let s = a.firstIndex(of: "{"), let e = a.lastIndex(of: "}"), s < e,
            let j = (try? JSONSerialization.jsonObject(with: Data(a[s...e].utf8))) as? [String: Any] else { return [] }
      return ["ja", "nee", "open"].compactMap { j[$0] as? String }.map(plakklaar).filter { !$0.isEmpty }
    }
    return [plakklaar(try await lijn(instructies(taal), "Message the user received: «\(b)»\n\nWrite the user's reply."))].filter { !$0.isEmpty }
  }

  /// Een antwoord zonder lus: bij de eerste zin die er al stond (zonder hoofdletters en leestekens) stopt het (10 nov: een
  /// berichtje van honderd keer dezelfde zin). Zo'n antwoord is ook nooit langer dan vier zinnen; de instructie vraagt er één
  /// of twee.
  static func zonderLus(_ a: String) -> String {
    var gezien = Set<String>(), uit: [String] = []
    var zin = ""
    func klaar() -> Bool {
      let sleutel = zin.lowercased().filter { $0.isLetter || $0.isNumber }
      defer { zin = "" }
      if sleutel.isEmpty { if !zin.isEmpty { uit.append(zin) }; return false }
      if sleutel.count >= 12 && !gezien.insert(sleutel).inserted { return true }
      uit.append(zin)
      return uit.count >= 4
    }
    for c in a {
      zin.append(c)
      if ".!?\n".contains(c), klaar() { return uit.joined().trimmingCharacters(in: .whitespacesAndNewlines) }
    }
    if !zin.isEmpty { _ = klaar() }
    return uit.joined().trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Een antwoord om te plakken: zonder inleidende regel ("Sure, here's a short reply:") en zonder aanhalingstekens eromheen.
  static func plakklaar(_ a: String) -> String {
    var t = zonderLus(a).trimmingCharacters(in: .whitespacesAndNewlines)
    let regels = t.split(separator: "\n", omittingEmptySubsequences: true)
    if regels.count > 1, regels[0].hasSuffix(":"), regels[0].count < 60 { t = regels.dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines) }
    for (b, e) in [("\"", "\""), ("“", "”"), ("„", "“"), ("«", "»"), ("'", "'")] where t.count > 2 && t.hasPrefix(b) && t.hasSuffix(e) && !t.dropFirst().dropLast().contains(Character(b)) {
      return String(t.dropFirst().dropLast())
    }
    return t
  }
}
