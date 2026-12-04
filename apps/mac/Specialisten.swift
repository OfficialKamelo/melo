// Melo kiest zelf het model dat goed is in waar je mee bezig bent (10 nov 2026: "ieder lokaal model is goed in iets
// specifieks toch? dus kunnen we het niet maken dat je gwn switched op basis waar je mee bezig bent", en "noem het maar gwn
// makkelijk dat je weet oh, wiskunde, moeilijke redeneren, alledaagse dingen").
//
// Drie specialisten, genoemd naar waar ze goed in zijn:
// - Alledaagse dingen: de AI van Apple. Staat al op de Mac, snelst, goed met de tools (plannen, agenda, reken, zoeken).
// - Moeilijk redeneren: Gemma 4 E4B (5,2 GB ophalen). Enige kleine model met goed en veilig Nederlands (meting 9 nov,
//   docs/melo-ios/ROUTER-MAC.md): voor recht, contracten, brieven, afwegingen en langere stukken schrijven.
// - Wiskunde: Phi-4-mini-reasoning van Microsoft (2,2 GB ophalen, MIT). Rekent een som stap voor stap uit; daarna schrijft
//   Gemma (of Apple) het antwoord in jouw taal, want Phi is vooral Engelstalig (10 nov "isg" op dat voorstel).
//
// Automatisch (de standaard) kiest per vraag; een specialist die niet op deze Mac staat, wordt overgeslagen. Alles draait op
// deze Mac: ophalen gebeurt alleen als jij op de knop drukt, en daarna gaat er niets naar buiten.
//
// Een nieuwe specialist erbij: een LokaalModel (Gemma.swift), een Rol hieronder, en een regel in `rol(voor:)`.
#if canImport(MLXLLM)
import Foundation
import FoundationModels
import SwiftUI
import MLXLMCommon
import MLXLLM
import os

enum Specialisten {
  enum Rol: String { case alledaags, moeilijk, wiskunde
    var naam: String {
      switch self {
      case .alledaags: return L("Alledaagse dingen", "Everyday things")
      case .moeilijk: return L("Moeilijk redeneren", "Hard reasoning")
      case .wiskunde: return L("Wiskunde", "Math")
      }
    }
  }

  /// Wat deze vraag is. Plannen en gewone sommen ("15% van 240") blijven alledaags: die doen de tools van de app exact.
  static func rol(voor vraag: String) -> Rol {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    let r = NSRange(t.startIndex..., in: t)
    if Plannen.planVraag.firstMatch(in: t, range: r) != nil || Plannen.agendaVraag.firstMatch(in: t, range: r) != nil { return .alledaags }
    // Een klein sociaal vervolg ("haha oké, bedankt!", "top"): altijd het snelste model (14 nov: "kleine vervolgbeurten
    // niet op het grote model laten wachten"; Gespreksvorm.swift).
    if Gespreksvorm.isSociaal(t) { return .alledaags }
    if isWiskunde(t) { return .wiskunde }
    if moeilijk(t) { return .moeilijk }
    // Wat EmbeddingGemma ervan vond (Herkenner.swift), als Melo hem voor deze vraag al liet kijken.
    return ingeschat.withLock { $0[t] } ?? .alledaags
  }

  /// Uitkomsten van de herkenner per vraag (Melo.send vult dit vóór het antwoord).
  static let ingeschat = OSAllocatedUnfairLock<[String: Rol]>(initialState: [:])

  /// Laat EmbeddingGemma naar de vraag kijken; daarna weet `rol(voor:)` het ook bij een vraag zonder vaste woorden.
  static func schat(_ vraag: String) async {
    let t = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let r = await Herkenner.rol(voor: t) else { return }
    ingeschat.withLock { if $0.count > 200 { $0.removeAll() }; $0[t] = r }
  }

  // MARK: welk model

  /// Moet het gesprek voor deze vraag op Gemma draaien (en anders op Apple)? Ook als Apple Intelligence niet aanstaat en
  /// Gemma er wel is.
  @MainActor static func opGemma(voor vraag: String?) -> Bool {
    let g = Gemma.gedeeld
    guard g.staat == .klaar, g.container != nil else { return false }
    // Plannen en in de agenda kijken: altijd de AI van Apple als die er is, wat je ook koos (Plannen.voorApple).
    if appleKan, let vraag, Plannen.voorApple(vraag) { return false }
    switch MeloAI.keuze {
    case .apple: return false
    case .gemma, .wiskunde: return true
    case .automatisch:
      if !appleKan { return true }
      guard let vraag else { return false }
      // Een vraag aan een gekoppelde MCP-server: alleen Gemma kiest tools van anderen (MCP.swift).
      if MCPKluis.tools.contains(where: { vraag.localizedCaseInsensitiveContains($0.serverNaam) }) { return true }
      // Een vraag over je eigen bestanden (Mijn mappen vond iets): Gemma, die mag ook hele pagina's lezen.
      if MijnMappenChat.isMappenVraag(vraag) { return true }
      // Wiskunde: Phi rekent, Gemma schrijft het uit (beter Nederlands dan Apple, en het kent de formules).
      return rol(voor: vraag) != .alledaags
    }
  }

  /// Rekent Phi deze vraag eerst uit?
  @MainActor static func phiRekent(_ vraag: String) -> Bool {
    guard Gemma.wiskunde.opgehaald else { return false }
    switch MeloAI.keuze {
    case .wiskunde: return isWiskunde(vraag) || Rekenen.heeftGetal(vraag)
    // Alleen met een rekenwoord of een getal (29 nov, -snelheidProef): EmbeddingGemma vond "Wat is de hoofdstad van
    // Frankrijk?" wiskunde, en dan laadde Phi 6 s voor een vraag zonder som.
    case .automatisch: return rol(voor: vraag) == .wiskunde && (isWiskunde(vraag) || Rekenen.heeftGetal(vraag))
    default: return false
    }
  }

  @MainActor static var appleKan: Bool {
    if case .available = FoundationModels.SystemLanguageModel.default.availability { return true }
    return false
  }

  /// De vraag waarvoor Melo nu een sessie maakt (Melo.send zet hem, Sessie.init leest hem).
  @MainActor static var vraag: String?

  /// Welke specialist de laatste vraag deed (voor het etiket in de invoer).
  @MainActor static var laatste: Rol? { get { Kiezer.gedeeld.laatste } set { Kiezer.gedeeld.laatste = newValue } }

  // MARK: Phi rekent

  /// De uitwerking van Phi (alleen het deel na het denken), of nil als het niet lukte of te lang duurde. `stap` krijgt een
  /// korte stand ("denkt na", aantal stappen) om naast de puntjes te zetten.
  static func reken(_ vraag: String, stap: @escaping @MainActor (String) -> Void = { _ in }) async -> String? {
    guard let c = await Gemma.wiskunde.geladen(binnen: 30) else { return nil }
    let begin = Date()
    let s = ChatSession(c, instructions: """
      Solve the user's problem. Think it through, then write a short worked solution in English: the key steps as \
      formulas in LaTeX between $…$ (or $$…$$ for a display line), and end with the line "Answer: " followed by the final \
      result. Do not explain basics. If the question is not math, answer only "Answer: not a math question".
      """, generateParameters: GenerateParameters(maxTokens: 4096, temperature: 0.6, topP: 0.95))
    var tot = "", regels = 0
    // Hooguit 75 s rekenen (13 nov, zoals de iPhone): Phi mocht 4096 tokens denken en dat duurde vaak langer dan de waakhond
    // wachtte (Chat.vastZin bij een som). Te laat: geen uitwerking, en het gewone model legt de som zelf uit.
    let eind = Date().addingTimeInterval(75)
    do {
      await GemmaRij.gedeeld.neem()
      defer { Task { await GemmaRij.gedeeld.geef() } }
      _ = MLXVeilig.neemFout()
      for try await stuk in s.streamResponse(to: vraag) {
        if MLXVeilig.neemFout() != nil { return nil }   // MLX-fout opgevangen (MLXVeilig, 15 nov)
        if Task.isCancelled { return nil }
        if Date() > eind { Gemma.logboek.notice("phi: na 75 s gestopt"); return nil }
        tot += stuk
        if stuk.contains("\n") { regels += 1; await stap(L("Melo rekent het na op deze Mac (Wiskunde)…", "Melo is working it out on this Mac (Math)…")) }
      }
    } catch { Gemma.logboek.error("phi: \(String(describing: error), privacy: .public)"); return nil }
    if GemmaSessie.log { print("[phi] \(Int(Date().timeIntervalSince(begin))) s, \(tot.count) tekens\n\(tot)") }
    Gemma.logboek.notice("phi: \(Date().timeIntervalSince(begin), privacy: .public) s")
    // Past Phi niet naast Gemma (ModelBudget), dan nu los: Gemma legt de som zo meteen uit.
    if ModelBudget.besluit(nieuw: (Gemma.gedeeld.model.naam, UInt64(Gemma.gedeeld.model.totaal)),
                           geladen: [(Gemma.wiskunde.model.naam, UInt64(Gemma.wiskunde.model.totaal))],
                           fysiek: ProcessInfo.processInfo.physicalMemory) != .laad {
      await MainActor.run { Gemma.wiskunde.losLaten() }
    }
    guard let uitwerking = uitwerking(tot) else { return nil }
    if uitwerking.localizedCaseInsensitiveContains("not a math question") { return nil }
    return uitwerking
  }

  /// Het deel na </think>, met \( \) en \[ \] als $ en $$ (zoals Melo's formules ze tekenen) en \boxed{x} als x.
  static func uitwerking(_ ruw: String) -> String? {
    guard let e = ruw.range(of: "</think>") else { return nil }
    var t = String(ruw[e.upperBound...])
    // Alleen de eerste beurt.
    for einde in ["<|end|>", "<|assistant|>", "<|user|>", "<think>"] { if let r = t.range(of: einde) { t = String(t[..<r.lowerBound]) } }
    for rest in ["<|end|>", "<|endoftext|>"] { t = t.replacingOccurrences(of: rest, with: "") }
    t = t.replacingOccurrences(of: #"\\\((.+?)\\\)"#, with: "\\$$1\\$", options: .regularExpression)
    t = t.replacingOccurrences(of: #"\\\[([\s\S]+?)\\\]"#, with: "\\$\\$$1\\$\\$", options: .regularExpression)
    t = zonderBoxed(t)
    t = t.trimmingCharacters(in: .whitespacesAndNewlines)
    return t.isEmpty ? nil : t
  }

  /// \boxed{…} met geneste accolades → de inhoud.
  static func zonderBoxed(_ s: String) -> String {
    var t = s
    while let r = t.range(of: "\\boxed{") {
      var diepte = 1, i = r.upperBound
      while i < t.endIndex, diepte > 0 {
        if t[i] == "{" { diepte += 1 } else if t[i] == "}" { diepte -= 1 }
        if diepte > 0 { i = t.index(after: i) }
      }
      guard i < t.endIndex else { break }
      t.replaceSubrange(r.lowerBound...i, with: t[r.upperBound..<i])
    }
    return t
  }

  /// Wat het hoofdmodel meekrijgt: de uitwerking, en dat het die in de taal van de vraag uitlegt zonder de uitkomst te
  /// veranderen.
  static func aanwijzing(_ uitwerking: String, vraag: String = "") -> String {
    // De taal bij naam: met alleen "the language of their question" schreef Gemma een kansvraag in het Turks uit (toets 10 nov).
    let taal = Locale(identifier: "en").localizedString(forLanguageCode: (MeloTaal.van(vraag) ?? MeloTaal.nu).rawValue) ?? "Dutch"
    return """
    (Melo's math model on this Mac (Phi-4-mini-reasoning) already solved this. Its worked solution, in English:)
    \(uitwerking)
    (Answer the user in \(taal). Start with one sentence that gives the final answer. Then explain the steps, each with a \
    short sentence in \(taal) and its formula between $…$. End with the final answer in bold. Keep every number, formula and the final answer exactly as above; don't redo the calculation \
    and don't call reken.)
    """
  }

  // MARK: herkenning

  /// Wiskunde die meer is dan een som: vergelijkingen met een letter, afgeleiden, integralen, limieten, kansen, bewijzen,
  /// matrices, goniometrie, logaritmen, reeksen. "Wat is 15% van 240" valt erbuiten (dat doet de tool reken exact).
  static let wiskundewoorden = try! NSRegularExpression(pattern: #"\b(vergelijking\w*|ongelijkheid\w*|los\b.{0,40}\bop\b|oplossing\w*|afgeleide\w*|differentie\w*|integra\w*|primitieve|limiet\w*|asymptoot|extreme? waarden?|maximum van|minimum van|kansberekening|kans (dat|op)|verwachtingswaarde|standaardafwijking|bewijs|bewijzen|toon aan|matrix|matrices|determinant|vector\w*|sinus|cosinus|tangens|goniometr\w*|logaritme\w*|exponenti\w*|wortel uit|abc-formule|kwadratische?|parabool|discriminant|stelsel|rekenkundige rij|meetkundige rij|reeks|faculteit|combinaties|permutaties|binomia\w*|volgordes|op hoeveel (manieren|verschillende)|hoeveel mogelijkheden|delers?|deelbaar|rest als|gehele getallen|natuurlijke getallen|rijtjes|kans op|zonder terugleggen|met terugleggen|divisors?|divisible|remainder|integers|priemgetal\w*|ggd|kgv|modulo|stelling van|pythagoras|equation\w*|inequalit\w*|solve|derivative\w*|differentiate|integral\w*|antiderivative|limit|probability|expected value|prove|proof|show that|eigenvalue\w*|trigonometr\w*|logarithm\w*|quadratic|polynomial|factori[sz]e|series|factorial|prime\w*|gleichung\w*|ableitung|integral|wahrscheinlichkeit|beweis\w*)\b"#, options: [.caseInsensitive])
  /// Formules: een letter met een getal of macht (3x, x^2, x²), f(x), sin(, log(, √, ∫, ∑, π.
  static let formule = try! NSRegularExpression(pattern: #"(\d\s*\^\s*\d|\|\s*[a-z]|\d\s*/\s*\(|\.\.\.\s*\+|\d\s*[a-z]\b|\b[a-z]\s*(\^|²|³)|\b[a-z]\s*=\s*[-\d(]|[-+*/]\s*[a-z]\b\s*[-+*/=)]|\bf\s*\(\s*x\s*\)|\b(sin|cos|tan|log|ln|exp|sqrt)\s*\(|[√∫∑∏π∞≤≥≠]|\\frac|\\int|\\sum)"#, options: [.caseInsensitive])

  static func isWiskunde(_ t: String) -> Bool {
    let r = NSRange(t.startIndex..., in: t)
    if wiskundewoorden.firstMatch(in: t, range: r) != nil {
      // "Los dit probleem met mijn huisbaas op" is geen wiskunde: bij losse woorden als "los op" ook een getal of formule.
      let sterk = t.range(of: #"\b(los\b.{0,40}\bop|oplossing\w*|bewijs|bewijzen|reeks|series|limit|prove|proof|prime\w*|kans op|integers)\b"#, options: [.regularExpression, .caseInsensitive]) == nil
      return sterk || Rekenen.heeftGetal(t) || formule.firstMatch(in: t, range: r) != nil
        || t.range(of: #"\b(getal\w*|even|oneven|priem\w*|driehoek\w*|cirkel\w*|hoek\w*|number\w*|integer\w*|triangle\w*|zahl\w*)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }
    // Een formule met een letter en een =, of een macht: "3x + 5 = 11", "x^2 - 4".
    return formule.firstMatch(in: t, range: r) != nil && (t.contains("=") || t.contains("^") || t.contains("²") || t.contains("<") || t.contains(">") || t.contains("...") || t.range(of: #"\\[a-z]+"#, options: .regularExpression) != nil)
  }

  /// Zoals Router.moeilijk (melo-mac branch router, melo-ios Gedeeld/Router.swift): recht, contracten, geld met regels, een
  /// brief aan een instantie, een vergelijking tussen opties, of een lange vraag met een vraag erin.
  static let zwaar = try! NSRegularExpression(pattern: #"\b(recht(en)?|wet(telijk)?|juridisch\w*|advocaat|rechter|rechtbank|ontslag\w*|op staande voet|proeftijd|arbeidscontract|cao|borg|huurcontract|huurverhoging|verhuurder|huurder|huisbaas|contract\w*|clausule\w*|voorwaarden|opzeg\w*|bezwaar\w*|boete\w*|aansprakelijk\w*|schadeclaim|letselschade|verzekeraar|garantie|consumentenrecht|retourrecht|erfenis|testament|belastingaangifte|toeslag\w*|uitkering|bijstand|incasso|deurwaarder|schuldeiser|verschil tussen|voor- en nadelen|afweg\w*|strategie|plan van aanpak|hypothe\w*|waarom|leg uit|uitleggen|analyse\w*|law|legal|lawyer|court|fired|dismiss\w*|lease|landlord|tenant|deposit|clause\w*|complaint|claim|warranty|inheritance|tax return|compare|difference between|pros and cons|trade-?offs?|mortgage|explain|why|analy[sz]e|gesetz\w*|anwalt|gericht|kündigung\w*|vermieter|mieter|kaution|vertrag\w*|klausel\w*|widerspruch|einspruch|haftung|erbschaft|steuererklärung|unterschied zwischen|vor- und nachteile|warum|erkläre?)\b"#, options: [.caseInsensitive])
  static let brief = try! NSRegularExpression(pattern: #"\b(brief|klacht|bezwaarschrift|motivatiebrief|sollicitatiebrief|formele mail|letter|complaint|cover letter|beschwerde|anschreiben)\b"#, options: [.caseInsensitive])

  static func moeilijk(_ t: String) -> Bool {
    guard t.count >= 12 else { return false }
    let r = NSRange(t.startIndex..., in: t)
    if zwaar.firstMatch(in: t, range: r) != nil { return true }
    if brief.firstMatch(in: t, range: r) != nil, t.count > 40 { return true }
    if t.count > 280, t.contains("?") { return true }
    return false
  }
}

/// Houdt bij welke specialist net antwoordde, zodat het etiket in de invoer meebeweegt.
@MainActor final class Kiezer: ObservableObject {
  static let gedeeld = Kiezer()
  @Published var laatste: Specialisten.Rol?
}

// MARK: - Instellingen → AI

/// De keuze in gewone woorden, met per specialist wat er op deze Mac staat, wat ophalen kost en een knop om het weg te halen.
struct SpecialistenKeuze: View {
  @ObservedObject private var gemma = Gemma.gedeeld
  @ObservedObject private var phi = Gemma.wiskunde
  @ObservedObject private var herkenner = Gemma.herkenner
  @ObservedObject private var wacht = Gemma.wacht
  @AppStorage("meloAI") private var keuze = MeloAI.automatisch.rawValue
  var body: some View {
    InstRij(titel: "AI", uitleg: uitleg) {
      Picker("", selection: Binding(get: { MeloAI(rawValue: keuze) ?? .automatisch }, set: kies)) {
        ForEach(MeloAI.allCases, id: \.self) { Text(SpecialistenKeuze.naam($0)).tag($0) }
      }
      .labelsHidden().fixedSize()
    }
    // Allebei in één keer (10 nov: "kunnen we phi en gemma tegelijk downloaden voor mac?"): ze halen naast elkaar op.
    if !gemma.opgehaald && !phi.opgehaald, !bezig(gemma), !bezig(phi) {
      InstRij(titel: L("Alle specialisten", "All specialists"), uitleg: L("Gemma en Phi samen ophalen, \(LokaalModel.samen) in totaal. Daarna draait alles op deze Mac.",
                                                                     "Download Gemma and Phi together, \(LokaalModel.samen) in total. After that everything runs on this Mac.")) {
        Button(L("Haal allebei op", "Download both")) { gemma.haalOp(); phi.haalOp() }
      }
    }
    ModelRij(model: gemma, rol: L("Moeilijk redeneren", "Hard reasoning"),
             wat: L("Recht, contracten, brieven en afwegingen, in goed Nederlands.", "Law, contracts, letters and trade-offs, in good Dutch."))
    ModelRij(model: phi, rol: L("Wiskunde", "Math"),
             wat: L("Vergelijkingen, afgeleiden, kansen en bewijzen, stap voor stap. Melo legt het daarna uit in jouw taal.",
                    "Equations, derivatives, probability and proofs, step by step. Melo then explains it in your language."))
    // Altijd aan (10 nov), wel zichtbaar: wat het is, van wie, hoe groot, en dat het op deze Mac draait.
    HulpRij(model: herkenner, rol: L("Herkennen", "Recognising"),
            wat: L("Ziet waar je vraag over gaat, zodat Automatisch de juiste specialist kiest.", "Sees what your question is about, so Automatic picks the right specialist."))
    HulpRij(model: wacht, rol: L("Veiligheid", "Safety"),
            wat: L("Leest mee of je vraag over niet meer willen leven gaat, ook in andere woorden of talen; dan zet Melo de hulplijn erbij. Weigert niets.",
                   "Checks whether your question is about not wanting to live, in any words or language; then Melo adds the helpline. Refuses nothing."))
  }

  private func bezig(_ m: Gemma) -> Bool { if case .ophalen = m.staat { return true }; return false }

  static func naam(_ ai: MeloAI) -> String {
    switch ai {
    case .automatisch: return L("Automatisch", "Automatic")
    case .apple: return L("Alledaagse dingen", "Everyday things")
    case .gemma: return L("Moeilijk redeneren", "Hard reasoning")
    case .wiskunde: return L("Wiskunde", "Math")
    }
  }

  private func kies(_ ai: MeloAI) {
    keuze = ai.rawValue
    // Een vaste keuze voor een specialist die er nog niet staat: ophalen (je koos hem net zelf, met de grootte ernaast).
    if ai == .gemma { gemma.haalOp() }
    if ai == .wiskunde { phi.haalOp() }
    if ai != .apple { if gemma.opgehaald { gemma.laad() }; if phi.opgehaald { phi.laad() } }
  }

  private var uitleg: String {
    switch MeloAI(rawValue: keuze) ?? .automatisch {
    case .automatisch: return L("Melo kiest per vraag wat het best past. Specialisten die je niet ophaalt, slaat Melo over. Alles draait op deze Mac.",
                                "Melo picks what fits each question. Specialists you don't download are skipped. Everything runs on this Mac.")
    case .apple: return L("Altijd de AI van Apple: snel, staat al op deze Mac.", "Always Apple’s AI: fast, already on this Mac.")
    case .gemma: return L("Altijd Gemma 4 van Google, op deze Mac. Trager, maar sterker bij moeilijke vragen.", "Always Google’s Gemma 4, on this Mac. Slower, but stronger on hard questions.")
    case .wiskunde: return L("Phi-4 van Microsoft rekent elke som uit, Melo legt het uit. Voor de rest antwoordt Melo zoals altijd.",
                             "Microsoft’s Phi-4 works out every problem, Melo explains it. Everything else Melo answers as usual.")
    }
  }
}

/// Een hulpje dat altijd aan staat: geen knop, wel wat het is en hoe het ervoor staat.
private struct HulpRij: View {
  @ObservedObject var model: Gemma
  let rol: String, wat: String
  var body: some View {
    let m = model.model
    InstRij(titel: rol, uitleg: wat + " \(m.naam) \(L("van", "by")) \(m.maker), \(L("licentie", "licence")) \(m.licentie), \(m.grootte). " + L("Altijd aan, op deze Mac.", "Always on, on this Mac.")) {
      switch model.staat {
      case .ophalen(let d): ProgressView(value: d).frame(width: 90)
      case .klaar: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
      case .laden: ProgressView().controlSize(.small)
      case .fout: Button(L("Opnieuw", "Retry")) { model.haalOp() }
      case .nietOpgehaald: Button(L("Ophalen", "Download")) { model.haalOp() }
      }
    }
  }
}

/// Eén specialist: naam, wat hij kan, en ophalen / bezig / weghalen, met maker, licentie en grootte erbij.
private struct ModelRij: View {
  @ObservedObject var model: Gemma
  let rol: String, wat: String
  var body: some View {
    InstRij(titel: rol, uitleg: wat + " " + stand) {
      switch model.staat {
      case .ophalen(let d):
        ProgressView(value: d).frame(width: 90).help(L("Ophalen… \(Int(d * 100))%", "Downloading… \(Int(d * 100))%"))
      case .nietOpgehaald, .fout:
        Button(L("Ophalen (\(model.grootte))", "Download (\(model.grootte))")) { model.haalOp() }
      case .klaar, .laden:
        Button(L("Haal weg", "Remove"), role: .destructive) { model.wis() }
      }
    }
  }
  private var stand: String {
    let m = model.model
    let wie = "\(m.naam) \(L("van", "by")) \(m.maker), \(L("licentie", "licence")) \(m.licentie)."
    switch model.staat {
    case .nietOpgehaald: return wie + " " + L("Een paar minuten ophalen; daarna werkt het op deze Mac en gaat er niets naar buiten.",
                                              "A few minutes to download; after that it works on this Mac and nothing leaves it.")
    case .ophalen: return wie + " " + L("Wordt opgehaald. Tot het er is, slaat Melo deze specialist over.", "Downloading. Until it’s ready, Melo skips this specialist.")
    case .laden: return wie + " " + L("Staat op deze Mac.", "On this Mac.")
    case .klaar: return wie + " " + L("Staat op deze Mac, klaar.", "On this Mac, ready.")
    case .fout(let f): return f
    }
  }
}
#endif
