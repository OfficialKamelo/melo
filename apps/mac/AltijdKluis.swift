// Altijd via de kluis (29 nov 2026: "het oude systeem zit nu nog in melo met de local ai etc zorg dat dat via tinfoil
// gaat altijd"). Met de schakelaar aan gaat elk chatantwoord naar Melo Kluis (Tinfoil, via de relay), of naar je eigen AI als
// je bij Jouw AI "Ik heb al een eigen AI" koos. Nooit stil naar het model op deze Mac: lukt de kluis niet, dan een duidelijke
// melding. De schakelaar staat uit tot de kluis op de relay live is (zoek.kamelo.eu/kluis gaf op 29 nov nog 404); aanzetten
// in de testversie met -altijdKluis.
import Foundation

enum AltijdKluis {
  /// De schakelaar (pentest 29 nov): niet via UserDefaults of een beheerprofiel. Sinds 30 nov in elke uitgave aan (zie hieronder).
  nonisolated(unsafe) static var toets = false
  private static var schakelaar: Bool {
#if MELO_ALTIJD_KLUIS
    true   // 29 nov ("zet die shakelaar gwn altijd aan"): alleen in de bouw voor zijn eigen toestellen (iphone.sh, de testapp op de Mac)
#elseif DEBUG
    // Sinds 29 nov ("zet die shakelaar gwn altijd aan") in elke testbouw aan; -zonderKluis zet hem voor een proef uit.
    toets || !ProcessInfo.processInfo.arguments.contains("-zonderKluis")
#else
    // 30 nov (geen Melo Free, 7 dagen proef en dan betalen): in elke uitgave aan. Er is geen stille terugval op het toestel;
    // je eigen AI ("Ik heb al een eigen AI") gaat via dezelfde lijn. Een losse toets (swiftc, zonder app-bundel) houdt hem uit,
    // tenzij hij `toets` zet: zo blijven de oude toetsen meten wat ze maten.
    toets || Bundle.main.bundleIdentifier != nil
#endif
  }
  /// Aan, tenzij je bij de start "het model op dit toestel" koos (2 dec): dan gaat alles via dat model, nooit gemengd.
  /// De andere eigen keuzes (eigen server, eigen Tinfoil-sleutel) lopen wel via deze lijn (AltijdKluis.route).
  static var aan: Bool { schakelaar && DenkplekKeuze.huidig != .toestel }

  /// De naam die je je assistent gaf (StartTegels.swift, MeloNaamKeuze), met een hoofdletter; Melo als je niets koos.
  static var naam: String {
    let n = (UserDefaults.standard.string(forKey: "melo.eigenNaam") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    return n.isEmpty ? "Melo" : n.prefix(1).uppercased() + n.dropFirst()
  }
  /// Het land voor de systeemprompt (2 dec): de app zet hier MeloRegio.code; zonder app het land van het apparaat.
  nonisolated(unsafe) static var regio: @Sendable () -> String = { Locale.current.region?.identifier ?? "NL" }
  static var systeem: String { systeem(op: Date(), tijdzone: .current) }
  /// De prompt voor een vast moment: de vaste tekst en daarachter `nu` (2 dec).
  static func systeem(op moment: Date, tijdzone: TimeZone) -> String { basis + " " + nu(op: moment, tijdzone: tijdzone) }
  /// Wanneer en waar (2 dec, review: het model wist de datum niet, "hoeveel dagen tot kerst" ging mis), en eerlijk zijn.
  /// Een eigen stuk, los van de vaste tekst hieronder.
  static var nu: String { nu(op: Date(), tijdzone: .current) }
  static func nu(op nu: Date, tijdzone: TimeZone) -> String {
    let f = DateFormatter()
    f.locale = MeloTaal.nu.locale
    f.timeZone = tijdzone
    f.dateFormat = "EEEE d MMMM yyyy"
    let dag = f.string(from: nu)
    f.dateFormat = "HH:mm"
    let tijd = f.string(from: nu)
    let code = regio()
    let land = (MeloTaal.nu.locale.localizedString(forRegionCode: code) ?? code) + " (\(code))"
    return L("Nu is het \(dag), \(tijd) (tijdzone \(tijdzone.identifier)). Land van de gebruiker: \(land). Weet je iets niet zeker of staat het niet in de vraag, zeg dat eerlijk.",
             "It is now \(dag), \(tijd) (time zone \(tijdzone.identifier)). The user's country: \(land). If you're not sure about something or it isn't in the question, say so honestly.")
  }
  private static var basis: String {
    // Eerlijk over wat Melo is (29 nov, pen test; de maker zag "Ik draai op Gemini Nano in Chrome", dat was de Chrome-extensie):
    // Melo Cloud, elke vraag versleuteld naar een kluis van Tinfoil, niet op dit toestel.
    L("Je bent \(naam), een privé AI-agent van Kamelo (Melo Cloud). Elke vraag gaat versleuteld naar een kluis van Tinfoil die niemand kan openen, ook Kamelo niet; je draait dus niet op dit toestel en niet op Gemini, ChatGPT of Claude. De app zelf zet afspraken klaar en geeft mail, agenda, bestanden of zoekresultaten mee als die bij de vraag horen; ze staan dan in de vraag. Heb je iets niet, zeg dat dan gewoon, en zeg nooit dat je iets hebt gedaan of opgezocht wat niet in de vraag staat. \(draaitOp.nl) Weet je iets niet zeker, zeg dat; staan er zoekresultaten bij, gebruik die en noem de bron. Verzin geen reden of probleem dat de gebruiker niet noemde. Bij een knobbel, pijn op de borst of een andere ernstige klacht is je eerste advies de huisarts, bij acuut gevaar 112. Spreek de gebruiker aan met je en jij. Formules schrijf je in LaTeX tussen $-tekens; de app tekent ze. \(Streepjes.regelNL) Staat er „(Achtergrond van de gebruiker zelf: …)” bij de vraag, dan is dat wat de gebruiker je eerder vertelde (Over jou en wat Melo onthield): gebruik het als het past en zeg nooit dat je niets onthoudt. Wil iemand iets uitgebreids (een plan, een strategie, code), geef het dan helemaal, met korte tussenkopjes of stappen waar dat helpt, en in één taal: die van de vraag.",
      "You are \(naam), a private AI agent from Kamelo (Melo Cloud). Every question goes encrypted to a Tinfoil vault nobody can open, not even Kamelo; so you don't run on this device and not on Gemini, ChatGPT or Claude. The app itself prepares appointments and adds mail, calendar, files or search results when they belong to the question; they are then in the question. If you don't have something, just say so, and never say you did or looked up something that isn't in the question. \(draaitOp.en) If you're not sure, say so; if search results come with the question, use them and name the source. Don't invent a reason or problem the user didn't mention. For a lump, chest pain or another serious complaint, your first advice is to see a doctor, and the emergency number if in danger now. Write formulas in LaTeX between $ signs; the app renders them. \(Streepjes.regelEN) If the question comes with “(Background from the user: …)”, that is what the user told you before (About you and what Melo remembered): use it when it fits and never say you remember nothing. When someone asks for something substantial (a plan, a strategy, code), give all of it, with short section titles or steps where that helps, in one language: the language of the question.")
  }

  /// Waar Melo draait, voor de systeemprompt (2 dec: "nooit DeepSeek benoemen"). Melo Cloud en je eigen Tinfoil-sleutel:
  /// geen modelnaam, ook niet als iemand ernaar vraagt. Je eigen server: de naam die je zelf invulde.
  static var draaitOp: (nl: String, en: String) {
    if case .eigenServer(_, let m) = DenkplekKeuze.huidig {
      return ("Je draait nu op \(m), op de eigen server van de gebruiker.", "You now run on \(m), on the user's own server.")
    }
    return ("Je draait in Melo Cloud, een versleutelde kluis. Vraagt iemand welk model je bent of waarop je draait, zeg dan dat je in Melo Cloud draait, zonder een modelnaam te noemen.",
            "You run in Melo Cloud, an encrypted vault. If someone asks which model you are or what you run on, say you run in Melo Cloud, without naming a model.")
  }

  /// Het model in de kluis dat nu antwoordt (Instellingen › Waar Melo denkt), met zijn echte naam.
  static var modelNaam: String {
    switch DenkplekKeuze.huidig {
    // Melo Cloud: altijd DeepSeek V4.1 Flash (2 dec: "dit moet sws naar deepseek").
    // 2 dec ("nooit DeepSeek benoemen"): nooit een modelnaam voor de gebruiker, alleen Melo Cloud. Het echte model-id gaat
    // alleen naar de relay (X-Tinfoil-Model).
    case .meloKluis: "Melo Cloud"
    case .eigenTinfoil: "Melo Cloud"
    case .eigenServer(_, let m): m
    case .toestel: L("het model op dit toestel", "the model on this device")
    }
  }

  static var privacy: String {
    L("Je vragen gaan versleuteld naar \(modelNaam), een kluis van Tinfoil. Niemand kan ze lezen: Kamelo niet, Tinfoil niet en Apple niet. Je gesprekken bewaar ik versleuteld op dit toestel; die wis je zelf.",
      "Your questions go encrypted to \(modelNaam), a Tinfoil vault. Nobody can read them: not Kamelo, not Tinfoil and not Apple. I keep your chats encrypted on this device; you delete them yourself.")
  }

  /// Een vaste tekst van vóór Melo Cloud waar "alles blijft op deze Mac" in staat: in de kluis klopt dat niet meer.
  static func eerlijk(_ t: String) -> String {
    t.replacingOccurrences(of: "Alles blijft op deze Mac.", with: "Je vragen gaan versleuteld naar een kluis van Tinfoil: niemand leest mee, ook Kamelo niet.")
      .replacingOccurrences(of: "Everything stays on this Mac.", with: "Your questions go encrypted to a Tinfoil vault: nobody reads along, not even Kamelo.")
      .replacingOccurrences(of: "Alles blijft op deze iPhone.", with: "Je vragen gaan versleuteld naar een kluis van Tinfoil: niemand leest mee, ook Kamelo niet.")
      .replacingOccurrences(of: "Everything stays on this iPhone.", with: "Your questions go encrypted to a Tinfoil vault: nobody reads along, not even Kamelo.")
  }

  /// "Hoe goed ben je vergeleken met Claude", "benchmarks": dan zoekt Melo de echte cijfers op.
  static func vraagtBenchmark(_ t: String) -> Bool {
    let v = t.lowercased()
    let w = Set(v.split(whereSeparator: { !($0.isLetter || $0.isNumber) }).map(String.init))
    if w.contains("benchmark") || w.contains("benchmarks") { return true }
    let vergelijk = ["vergeleken", "vergelijk", "vergelijking", "compared", "compare", "beter", "better", "slimmer", "smarter"].contains { w.contains($0) }
    let ai = !w.isDisjoint(with: ["claude", "chatgpt", "gpt", "gemini", "grok", "llama", "mistral", "deepseek", "kimi", "ai", "llm"])
    let jij = !w.isDisjoint(with: ["je", "jij", "jou", "you", "melo"])
    return vergelijk && ai && jij
  }
  /// Iets van nu of iets om op te zoeken: dan zoekt de app eerst (de kluis heeft geen zoek-tool) en geeft de resultaten mee.
  /// Alleen een duidelijke vraag om te zoeken of om nieuws (hele woorden), niet "recent" of "online" in een gewone zin.
  static func vraagtWeb(_ t: String) -> Bool {
    let v = " " + t.lowercased() + " "
    return ["zoek op ", "zoek even ", "zoek het op", "opzoeken", "op internet", "op het web", "wat is het nieuws", "het laatste nieuws",
            "wie won ", "uitslag van", "search for", "look up", "latest news", "who won "].contains { v.contains($0) }
      // 3 dec (tester: "couldn't verify recent developments"): ook bij actuele onderwerpen en jaartallen vanaf 2025, niet alleen
      // bij vaste zinnen. Niet bij je eigen spullen ("mijn laatste mail"): die gaan via de koppelingen.
      || (actueel.firstMatch(in: v, range: NSRange(v.startIndex..., in: v)) != nil
          && eigen.firstMatch(in: v, range: NSRange(v.startIndex..., in: v)) == nil)
  }
  static let actueel = try! NSRegularExpression(pattern: #"(?<!\p{L})(nieuws|news|nachrichten|actueel|actuele|actualiteit\w*|aktuell\w*|latest|up to date|up-to-date|ontwikkelingen|developments|entwicklungen|current events|stand van zaken|laatste stand|vandaag gebeurd|wat speelt er|right now|20(2[5-9]|3\d))(?!\p{L}|\d)"#, options: [.caseInsensitive])
  /// Zegt het antwoord dat het niets actueels kon nagaan ("Dat kan ik niet verifiëren: ik heb geen live nieuwsfeed")? Dan zoekt
  /// Melo alsnog op het web en vraagt het opnieuw (3 dec, de maker met een screenshot van "Oké en actueel?").
  static func zegtGeenLiveInfo(_ a: String) -> Bool {
    a.range(of: #"(kan|kon) (ik )?(dat |dit |het )?niet (verifi|nagaan|controleren|checken|opzoeken)|geen (live|actuele|recente|realtime|real-time) (informatie|gegevens|nieuwsfeed|nieuws|zoekresultaten|data|bronnen)|geen toegang tot (het )?(internet|web)|(can't|cannot|can not|couldn't) (verify|browse|look (this |that |it )?up|access (the )?(internet|web))|no (live|real-time|realtime|current) (data|information|access|news|feed)|(kann|konnte) (ich )?(das |es )?nicht (überprüfen|nachprüfen|verifizieren)|keinen (live|aktuellen)"#,
            options: [.regularExpression, .caseInsensitive]) != nil
  }
  static let eigen = try! NSRegularExpression(pattern: #"(?<!\p{L})(mijn|m'n|my|mein|meine|ik|i)\s+(\w+\s+)?(mail\w*|e-?mails?|bestand\w*|files?|notitie\w*|notes?|agenda|calendar|afspra\w*|chats?|gesprek\w*|foto\w*|photos?|berichten|messages)(?!\p{L})"#, options: [.caseInsensitive])

  static var fout: String {
    L("Melo kan de kluis nu niet bereiken. Je vraag is nergens anders heen gegaan. Probeer het zo nog eens.",
      "Melo can't reach the vault right now. Your question went nowhere else. Please try again in a moment.")
  }

  /// Waarom het niet lukte, eerlijk en zonder "ik werk nu op je toestel" (dat gebeurt met Melo Cloud nooit). Elke weigering
  /// zijn eigen zin (review 2 dec): niet alles "geen Pro" of "niet bereikbaar".
  static func zin(_ fout: Error) -> String {
    if let e = fout as? EigenServer.Fout { return e.zin }   // je eigen server: zijn eigen eerlijke zin
    guard let w = fout as? KluisWeigering else { return Self.fout }
    return switch w {
    case .geenPro: L("Melo Cloud zit in Pro, Ultra en Family, en op dit toestel loopt nog geen abonnement. Je vraag is nergens heen gegaan.",
                     "Melo Cloud comes with Pro, Ultra and Family, and there’s no subscription on this device yet. Your question went nowhere.")
    case .tegoedOp: L("Je tegoed voor deze maand is op. Je vraag is nergens heen gegaan.",
                      "Your credit for this month is used up. Your question went nowhere.")
    // 2 dec: de TestFlight-proef eerlijk, niet "geen Pro" (tester kreeg dat terwijl de onboarding "Je bent Pro" zei).
    case .proefVol: L("De TestFlight-proef is vol: alle plekken voor testers zijn bezet. Je vraag is nergens heen gegaan.",
                      "The TestFlight trial is full: all tester spots are taken. Your question went nowhere.")
    case .proefVoorbij: L("Je 7 dagen Pro van TestFlight zijn voorbij. Je vraag is nergens heen gegaan.",
                          "Your 7 days of Pro from TestFlight are over. Your question went nowhere.")
    case .modelNietInAbonnement: L("Dit model zit niet in je abonnement. Je vraag is nergens heen gegaan.",
                                   "This model isn't part of your plan. Your question went nowhere.")
    case .teGroot: L("Je vraag is te groot voor de kluis. Maak hem korter of stuur een kleiner bestand mee. Er is niets verstuurd.",
                     "Your question is too large for the vault. Make it shorter or attach a smaller file. Nothing was sent.")
    case .teDruk: L("Het is even te druk bij Melo Cloud. Probeer het over een minuut nog eens. Je vraag is nergens anders heen gegaan.",
                    "Melo Cloud is a bit too busy right now. Try again in a minute. Your question went nowhere else.")
    case .storing: L("Er is een storing bij de kluis van Tinfoil. Probeer het zo nog eens. Je vraag is nergens anders heen gegaan.",
                     "There's a problem at the Tinfoil vault. Try again in a moment. Your question went nowhere else.")
    case .traag: L("De kluis gaf te lang geen antwoord, dus ik ben gestopt. Vraag het gerust nog eens, eventueel korter.",
                   "The vault took too long to answer, so I stopped. Feel free to ask again, maybe shorter.")
    case .leeg: L("Het model gaf deze keer geen antwoord. Probeer het nog eens, of stel de vraag anders.",
                  "The model gave no answer this time. Try again, or ask it differently.")
    case .nietGecontroleerd, .controleMislukt, .sleutelFout, .kimiOp: w.basisZin
    case .onbereikbaar: Self.fout
    }
  }

  /// Het gesprek tot nu toe voor de kluis (review 2 dec; was 6 berichten van 600 tekens in één bericht): de laatste `berichten`
  /// berichten met echte rollen, oudste eerst, samen hooguit `tekens` tekens. De oudste vallen eerst weg.
  static func geschiedenis(_ items: [(ik: Bool, tekst: String)], berichten: Int = 20, tekens: Int = 30_000) -> [ChatBericht] {
    var uit: [ChatBericht] = [], som = 0
    for item in items.reversed() where !item.tekst.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      guard uit.count < berichten else { break }
      var t = item.tekst
      if uit.isEmpty, t.count > tekens { t = String(t.prefix(tekens)) }
      guard som + t.count <= tekens else { break }
      som += t.count
      uit.append(ChatBericht(role: item.ik ? "user" : "assistant", content: t))
    }
    return uit.reversed()
  }

  /// De lijn naar de kluis of je eigen AI; de app zet hem bij het starten (App.swift, met DenkplekLijnen). Zonder lijn: een fout.
  nonisolated(unsafe) static var lijn: (@Sendable (_ systeem: String, _ vraag: String) async throws -> String)?
  static func antwoord(systeem: String, vraag: String) async throws -> String {
    guard let lijn else { throw URLError(.cannotConnectToHost) }
    // 2 dec: het model kiest zelf de vorm (Antwoordvorm.swift) en zet die op regel 1; de gebruiker ziet die regel niet.
    return Antwoordvorm.tekst(try await lijn(systeem + Antwoordvorm.instructies, vraag))
  }
}

// MARK: - Kleine AI-klussen buiten de chat (2 dec 2026)

/// Een map kiezen, een titel, een vertaling, een antwoordvoorstel, een kaart, een feit beoordelen: dezelfde route als de chat
/// (2 dec: "Cloud → alles via Melo Cloud; lokaal of eigen AI → alles via dat model. Nooit mengen, geen stille
/// terugval"). Koos je Melo Cloud of je eigen AI, dan gaat de klus via die lijn en nooit naar het model op dit toestel, ook
/// niet als de lijn faalt (dan nil, en de plek doet wat hij zonder AI doet). Koos je het model op dit toestel, dan alleen dat.
/// Zelfde code op de Mac (AltijdKluis.swift) en de iPhone (App/AltijdKluis.swift).
enum Klusroute {
  /// De lijn voor een klus: nil als je het model op dit toestel koos. Met Melo Cloud of je eigen AI altijd een lijn; staat
  /// AltijdKluis.lijn nog niet klaar, dan een lijn die faalt (nooit het toestel).
  static var lijn: (@Sendable (_ systeem: String, _ vraag: String) async throws -> String)? {
    guard AltijdKluis.aan else { return nil }
    return { systeem, vraag in
      guard let l = AltijdKluis.lijn else { throw URLError(.cannotConnectToHost) }
      return try await l(systeem, vraag)
    }
  }

  /// Eén tekst via de gekozen route: met een lijn alleen de lijn, anders alleen `toestel`. Getrimd; leeg of een fout: nil.
  static func tekst(systeem: String, vraag: String, toestel: () async -> String?) async -> String? {
    let uit: String?
    if let lijn { uit = try? await lijn(systeem, vraag) } else { uit = await toestel() }
    guard let t = uit?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
    return t
  }

  private static func plat(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
  private static func woorden(_ s: String) -> [Substring] { s.split(whereSeparator: { !($0.isLetter || $0.isNumber) }) }

  /// De optie (zoals geschreven in `opties`) die als heel woord het vroegst in het antwoord staat; hoofdletters en accenten
  /// tellen niet. Geen: nil.
  static func woord(_ antwoord: String, uit opties: [String]) -> String? {
    let ws = woorden(plat(antwoord)).map(String.init)
    let platte = opties.map { (optie: $0, delen: woorden(plat($0)).map(String.init)) }.filter { !$0.delen.isEmpty }
    guard !ws.isEmpty, !platte.isEmpty else { return nil }
    for i in ws.indices {
      if let o = platte.first(where: { o in i + o.delen.count <= ws.count && Array(ws[i..<(i + o.delen.count)]) == o.delen }) { return o.optie }
    }
    return nil
  }

  /// Het eerste hele getal in de tekst (ook negatief), of nil.
  static func getal(_ antwoord: String) -> Int? {
    guard let r = antwoord.range(of: #"-?\d+"#, options: .regularExpression) else { return nil }
    return Int(antwoord[r])
  }

  /// Begint het antwoord met ja (yes, ja, oui, sí, si)? Witruimte, aanhalingstekens, sterretjes en leestekens vooraan tellen niet.
  static func ja(_ antwoord: String) -> Bool {
    guard let eerste = woorden(antwoord.lowercased()).first else { return false }
    return ["yes", "ja", "oui", "sí", "si"].contains(String(eerste))
  }

  /// Het eerste JSON-object in een antwoord (ook tussen ```json … ``` of met tekst eromheen), of nil.
  static func json(_ antwoord: String) -> [String: Any]? {
    let tekens = Array(antwoord)
    var begin = tekens.startIndex
    while let b = tekens[begin...].firstIndex(of: "{") {
      // Het bijbehorende sluithaakje, met strings en escapes erbij.
      var diepte = 0, inString = false, escape = false
      for i in b..<tekens.count {
        let c = tekens[i]
        if inString {
          if escape { escape = false } else if c == "\\" { escape = true } else if c == "\"" { inString = false }
          continue
        }
        if c == "\"" { inString = true } else if c == "{" { diepte += 1 } else if c == "}" {
          diepte -= 1
          if diepte == 0 {
            if let o = try? JSONSerialization.jsonObject(with: Data(String(tekens[b...i]).utf8)) as? [String: Any] { return o }
            break
          }
        }
      }
      begin = b + 1
    }
    return nil
  }
}
