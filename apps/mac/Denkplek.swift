// Denkplek (28 nov 2026): waar Melo denkt. Ontwerp: docs/roadmap/ROADMAP.md §3, mockup scherm 5.
// Eén plek voor de keuze, zoals TaakModelKeuze. Alles in deze lijst is privé (besluit 28 nov 11:46):
//   - meloKluis    (standaard) open modellen in een Tinfoil-kluis, via de relay van Kamelo (alleen Pro). Groen "Versleuteld".
//   - eigenTinfoil zelfde kluis, met de eigen Tinfoil-sleutel van de gebruiker. Groen "Versleuteld".
//   - eigenServer  Ollama, LM Studio, llama.cpp of vLLM (OpenAI-compatibel), alleen Mac. "Op je Mac".
//   - toestel      het ingebouwde model (Gemma 4 E4B of Apple). "Op je toestel".
// OpenAI, Anthropic, Gemini en OpenRouter staan er bewust niet in: die kunnen de vraag lezen.
// Regel: naar de kluis gaat alleen iets als de kluis net gecontroleerd is (KluisBewijs.vers). Anders niets, en Melo zegt dat.
import Foundation

enum Denkplek: Equatable, Sendable {
  case meloKluis(model: String)
  case eigenTinfoil(model: String)
  case eigenServer(adres: URL, model: String)
  case toestel

  /// Het model komt uit het abonnement, niet uit een keuzelijst (28 nov: "voor kleinere abonnementen gwn deepseek die laatste
  /// nieuwe en dan ... een hoger abonnement voor kimi pro"). Pro: DeepSeek V4.1 Flash (552B, snel, tools, beeld, 1M context).
  /// Het hogere abonnement: Kimi K3.1 Pro (2,8T). De relay dwingt dit af (KLUIS_NIVEAUS in zoek-relay/kluis.js).
  static let standaardModel = KluisNiveau.pro.model
  /// Kimi denkt altijd na en die denktokens tellen mee in max_tokens (docs.tinfoil.sh/guides/reasoning); DeepSeek denkt alleen als
  /// je het vraagt. Allebei op "low": genoeg voor een taakstap, zonder elke stap duur te maken. De relay knipt af op 4000.
  static let kluisMaxTokens = 4000
  static let kluisDenken = "low"
  static let standaard = Denkplek.meloKluis(model: standaardModel)

  enum Privacy: String, Sendable { case versleuteld, opToestel }

  var privacy: Privacy {
    switch self {
    case .meloKluis, .eigenTinfoil: .versleuteld
    case .eigenServer, .toestel: .opToestel
    }
  }

  /// Het label in de lijst en bovenaan het gesprek.
  var label: String {
    switch privacy {
    case .versleuteld: L("Versleuteld", "Encrypted", "Verschlüsselt")
    case .opToestel: L("Op je toestel", "On your device", "Auf deinem Gerät")
    }
  }

  /// Gaat er iets het internet op? Alleen naar een Tinfoil-kluis, versleuteld.
  var gaatNaarKluis: Bool { privacy == .versleuteld }
}

/// De modellen in de kluis: één per abonnement (KluisNiveau). Alleen modellen die tools kunnen gebruiken.
struct KluisModel: Equatable, Sendable, Identifiable {
  let id: String
  let naam: String
  let regel: String

  static let alle: [KluisModel] = [
    .init(id: "gpt-oss-120b", naam: L("Melo Cloud Snel", "Melo Cloud Fast", "Melo Cloud Schnell"), regel: L("Snel, voor makkelijke vragen", "Fast, for easy questions", "Schnell, für einfache Fragen")),
    .init(id: "deepseek-v4-1-flash", naam: "Melo Cloud", regel: L("Snel en sterk, voor elke dag", "Fast and strong, for every day", "Schnell und stark, für jeden Tag")),
    .init(id: "kimi-k3-1-pro", naam: L("Melo Cloud Sterk", "Melo Cloud Strong", "Melo Cloud Stark"), regel: L("Het sterkste model, voor moeilijke taken", "The strongest model, for hard tasks", "Das stärkste Modell, für schwierige Aufgaben")),
  ]
  static func met(_ id: String) -> KluisModel? { alle.first { $0.id == id } }
}

// MARK: - Opslag (één plek)

enum DenkplekKeuze {
  static let sleutel = "denkplek"
  static let modelSleutel = "denkplek.model"
  static let serverSleutel = "denkplek.server"

  static var huidig: Denkplek {
    get {
      let d = UserDefaults.standard
#if DEBUG || TOETS
      let a = ProcessInfo.processInfo.arguments
      if let i = a.firstIndex(of: "-denkplek"), i + 1 < a.count { return lees(a[i + 1], model: d.string(forKey: modelSleutel), server: d.string(forKey: serverSleutel)) }
#endif
      return lees(d.string(forKey: sleutel), model: d.string(forKey: modelSleutel), server: d.string(forKey: serverSleutel))
    }
    set {
      let d = UserDefaults.standard
      switch newValue {
      case .meloKluis(let m): d.set("kluis", forKey: sleutel); d.set(m, forKey: modelSleutel)
      case .eigenTinfoil(let m): d.set("eigenTinfoil", forKey: sleutel); d.set(m, forKey: modelSleutel)
      case .eigenServer(let u, let m): d.set("eigenServer", forKey: sleutel); d.set(m, forKey: modelSleutel); d.set(u.absoluteString, forKey: serverSleutel)
      case .toestel: d.set("toestel", forKey: sleutel)
      }
    }
  }

  /// Leest de opgeslagen keuze. Onbekend of half: de standaard (Melo Kluis), nooit iets minder privés.
  /// Melo Kluis: het model van je abonnement, wat er ook opgeslagen staat. Je eigen Tinfoil-sleutel: het model dat je koos.
  static func lees(_ soort: String?, model: String?, server: String?, niveau: KluisNiveau = .huidig) -> Denkplek {
    let kluisModel = model.flatMap { KluisModel.met($0)?.id } ?? Denkplek.standaardModel
    switch soort {
    case "eigenTinfoil": return .eigenTinfoil(model: kluisModel)
    case "eigenServer":
      guard let s = server, let u = EigenServer.adres(s), let m = model, !m.isEmpty else { return .standaard }
      return .eigenServer(adres: u, model: m)
    case "toestel": return .toestel
    default: return .meloKluis(model: niveau.model)
    }
  }
}

/// Welk abonnement deze gebruiker heeft, voor Melo Kluis (28 nov). Komt straks uit het Pro-bewijs (wa.kamelo.eu / betalen, veld `n`,
/// bij Gezin Plus ook `r` = ouder of kind); tot dan Pro. Prijskaart (nog niet aangenomen): Pro €9,99, Max €24,99, Gezin €49,99 (29 nov, 6 personen, de zesde gratis),
/// Gezin Plus €29,99. Drie stappen voor iedereen: makkelijk = het model op deze Mac (kost niets, telt niet mee), gewoon = DeepSeek
/// V4.1 Flash, moeilijk = Kimi K3.1 Pro (DenkplekModel.makkelijk/moeilijk). Abonnementen verschillen alleen in tegoed. De relay dwingt dit af (KLUIS_NIVEAUS in zoek-relay/kluis.js).
enum KluisNiveau: String, Sendable, CaseIterable {
  case pro, max, gezin, gezinplus
  static let sleutel = "kluisNiveau", rolSleutel = "kluisRol"
  /// Werknaam voor het App Store-product van Max (bestaat nog niet in App Store Connect).
  static let maxProduct = "eu.kamelo.melo.max.maand"
  static let basisModel = "deepseek-v4-1-flash", sterkModel = "kimi-k3-1-pro"
  /// Makkelijk (30 nov, routing zoals de relay het kent: KLUIS_NIVEAUS in zoek-relay/kluis.js): GPT-OSS 120B in de kluis, niet
  /// meer het model op dit toestel (geen Melo Free, geen stille terugval).
  static let makkelijkModel = "gpt-oss-120b"

  static var huidig: KluisNiveau {
#if DEBUG || TOETS
    let a = ProcessInfo.processInfo.arguments
    if let i = a.firstIndex(of: "-kluisNiveau"), i + 1 < a.count, let n = KluisNiveau(rawValue: a[i + 1]) { return n }
#endif
    return UserDefaults.standard.string(forKey: sleutel).flatMap(KluisNiveau.init) ?? .pro
  }
  /// Bij Gezin Plus: is dit een ouder? (Kimi alleen voor ouders.) Zonder gegevens: kind, nooit meer dan betaald is.
  static var ouder: Bool { UserDefaults.standard.string(forKey: rolSleutel) == "ouder" }

  /// Het model voor gewone stappen: voor iedereen DeepSeek.
  var model: String { Self.basisModel }
  /// Het model voor moeilijke stappen, of nil als het abonnement dat niet heeft.
  /// Sinds 28 nov ("voor makkelijke dingen ... kleine modellen, maar voor moeilijke taken de beste ai natuurlijk"): elk
  /// betaald abonnement krijgt Kimi voor moeilijke stappen; kinderen in een gezin blijven op DeepSeek. Wat verschilt is het tegoed.
  func sterk(ouder: Bool = KluisNiveau.ouder) -> String? {
    switch self {
    case .pro, .max: Self.sterkModel
    case .gezin, .gezinplus: ouder ? Self.sterkModel : nil
    }
  }
}

// MARK: - Bewijs van de kluis

/// Het resultaat van de laatste controle van de kluis, voor het groene label en het bewijsblad (mockup scherm 7).
/// Wordt gevuld door de Tinfoil-laag (KluisLijn); deze struct kent de SDK niet, zodat hij te toetsen is.
struct KluisBewijs: Equatable, Sendable {
  let gecontroleerd: Date
  let geslaagd: Bool
  /// De vingerafdruk van de kluis (meting), als hex.
  let vingerafdruk: String
  /// De kluis draait wat Melo vertrouwt: een ondertekende release van de router van Tinfoil, of de vastgepinde meting als
  /// die er is (-kluisPinProef). Heette tot 2 dec gelijkAanPin.
  let vertrouwd: Bool
  /// Voor het bewijsblad: welke kluis (host) en welke code (repo + versie). Leeg als onbekend.
  var kluis: String = ""
  var code: String = ""

  init(gecontroleerd: Date, geslaagd: Bool, vingerafdruk: String, vertrouwd: Bool, kluis: String = "", code: String = "") {
    self.gecontroleerd = gecontroleerd; self.geslaagd = geslaagd; self.vingerafdruk = vingerafdruk; self.vertrouwd = vertrouwd
    self.kluis = kluis; self.code = code
  }
  /// De oude naam, voor bestaande toetsen en voorbeelden.
  init(gecontroleerd: Date, geslaagd: Bool, vingerafdruk: String, gelijkAanPin: Bool, kluis: String = "", code: String = "") {
    self.init(gecontroleerd: gecontroleerd, geslaagd: geslaagd, vingerafdruk: vingerafdruk, vertrouwd: gelijkAanPin, kluis: kluis, code: code)
  }

  /// Hoe lang een controle geldig blijft. Tinfoil-voorbeeld: freshnessMaxAge 3600 s.
  static let geldig: TimeInterval = 3600

  /// Mag er nu iets naar de kluis? Alleen na een geslaagde, verse controle met de juiste vingerafdruk (eis 1, Ritik).
  func vers(nu: Date = Date()) -> Bool {
    geslaagd && vertrouwd && nu.timeIntervalSince(gecontroleerd) >= 0 && nu.timeIntervalSince(gecontroleerd) < Self.geldig
  }

  /// Kort voor op het blad: "a3f9 61c2 08be 4d7e … 9b10".
  var kort: String {
    let h = vingerafdruk.lowercased().filter(\.isHexDigit)
    guard h.count > 20 else { return h }
    let voor = stride(from: 0, to: 16, by: 4).map { i -> String in
      let a = h.index(h.startIndex, offsetBy: i); return String(h[a..<h.index(a, offsetBy: 4)])
    }
    return voor.joined(separator: " ") + " … " + String(h.suffix(4))
  }
}

/// Waarom Melo iets niet naar de kluis stuurde. De zin is wat de gebruiker ziet.
enum KluisWeigering: Error, Equatable, Sendable {
  case nietGecontroleerd, controleMislukt, tegoedOp, geenPro, onbereikbaar
  /// Je eigen Tinfoil-sleutel klopt niet (28 nov): niets verstuurd, niet stil naar het toestel.
  case sleutelFout
  /// De moeilijke stappen met Kimi zijn op voor vandaag (relay 429): Melo vraagt het stil aan DeepSeek.
  case kimiOp
  /// 2 dec (review): het model gaf status 200 zonder tekst (bv. een denkend model dat alle tokens opmaakte). Geen storing:
  /// Melo vraagt het dan aan het standaardmodel.
  case leeg
  /// De TestFlight-proef zit vol (relay 403 "vol") of is voorbij (402 "proef-voorbij"); bewaard door KluisToegang.zorg
  /// (Zoekbewijs.proefReden). Niet "geen Pro".
  case proefVol, proefVoorbij
  /// Het model zit niet in je abonnement (relay 403 "model-niet-in-abonnement"): Melo vraagt het aan het standaardmodel.
  case modelNietInAbonnement
  /// 413: de vraag is te groot voor de kluis.
  case teGroot
  /// 429 (niet kimi-dag-op) of 503 "teller-druk": even te druk.
  case teDruk
  /// 502 "kluis": Tinfoil zelf gaf een fout.
  case storing
  /// 504 "kluis-traag": de kluis gaf na 110 s geen antwoord. Niet vanzelf opnieuw: de vraag kostte al tegoed.
  case traag

  var zin: String {
    // Met Melo Cloud (AltijdKluis.aan) werkt Melo nooit op het toestel: dan nooit "Ik werk nu op je toestel" (review 2 dec,
    // ook in de takenmotor op de Mac).
    AltijdKluis.aan ? AltijdKluis.zin(self) : basisZin
  }

  /// De zin zonder Melo Cloud (de oude route met het toestel als terugval).
  var basisZin: String {
    switch self {
    case .nietGecontroleerd, .controleMislukt:
      L("Ik kon de kluis niet controleren. Daarom heb ik niets verstuurd.",
        "I couldn’t verify the vault, so I didn’t send anything.",
        "Ich konnte den Tresor nicht prüfen. Deshalb habe ich nichts gesendet.")
    case .tegoedOp:
      L("Je kluis-tegoed is op deze maand. Ik werk nu op je toestel.",
        "Your vault allowance is used up this month. I’m working on your device now.",
        "Dein Tresor-Guthaben ist diesen Monat aufgebraucht. Ich arbeite jetzt auf deinem Gerät.")
    case .geenPro:
      L("Melo Kluis zit in Pro. Ik werk nu op je toestel.",
        "Melo Vault is part of Pro. I’m working on your device now.",
        "Melo-Tresor gehört zu Pro. Ich arbeite jetzt auf deinem Gerät.")
    case .proefVol:
      L("De TestFlight-proef is vol. Ik werk nu op je toestel.",
        "The TestFlight trial is full. I’m working on your device now.",
        "Die TestFlight-Testphase ist voll. Ich arbeite jetzt auf deinem Gerät.")
    case .proefVoorbij:
      L("Je 7 dagen Pro van TestFlight zijn voorbij. Ik werk nu op je toestel.",
        "Your 7 days of Pro from TestFlight are over. I’m working on your device now.",
        "Deine 7 Tage Pro aus TestFlight sind vorbei. Ich arbeite jetzt auf deinem Gerät.")
    case .kimiOp, .modelNietInAbonnement:
      L("Vandaag zijn je moeilijke taken op. Ik doe dit met het gewone model.",
        "You’ve used today’s hard tasks. I’m doing this with the regular model.",
        "Deine schwierigen Aufgaben für heute sind aufgebraucht. Ich mache das mit dem normalen Modell.")
    case .sleutelFout:
      L("Je Tinfoil-sleutel werkt niet. Ik heb niets verstuurd.",
        "Your Tinfoil key doesn’t work, so I didn’t send anything.",
        "Dein Tinfoil-Schlüssel funktioniert nicht. Ich habe nichts gesendet.")
    case .teGroot:
      L("Deze vraag is te groot voor de kluis. Ik heb niets verstuurd.",
        "This question is too large for the vault, so I didn’t send anything.",
        "Diese Frage ist zu groß für den Tresor. Ich habe nichts gesendet.")
    case .leeg:
      L("Het model gaf geen antwoord. Probeer het nog eens.",
        "The model didn’t answer. Please try again.",
        "Das Modell hat nicht geantwortet. Versuch es noch einmal.")
    case .onbereikbaar, .teDruk, .storing, .traag:
      L("De kluis is nu niet bereikbaar. Ik werk op je toestel.",
        "The vault can’t be reached right now. I’m working on your device.",
        "Der Tresor ist gerade nicht erreichbar. Ich arbeite auf deinem Gerät.")
    }
  }

  /// Valt Melo terug op het toestel? Alleen zonder Melo Cloud (DenkplekModel.maak geeft dan een leeg model als toestel).
  /// Bij een mislukte controle niet stil: dan stopt de taak en zegt Melo het.
  var naarToestel: Bool { [.tegoedOp, .geenPro, .proefVol, .proefVoorbij, .onbereikbaar, .teDruk, .storing, .traag].contains(self) }

  /// Met een verse lijn opnieuw proberen (review 2 dec): de kluis was niet bereikbaar of Tinfoil gaf een storing. Sinds 2 dec
  /// ruimer: zie stilOpnieuw (KluisPoging). Nooit bij 401/402/403: daar helpt opnieuw vragen niet.
  var verseLijn: Bool { self == .onbereikbaar || self == .storing }

  /// Waarom de TestFlight-proef niet (meer) gaf ("vol" of "proef-voorbij"); de app zet dit (Zoekbewijs.proefReden, gevuld
  /// door KluisToegang).
  nonisolated(unsafe) static var proefReden: @Sendable () -> String? = { nil }

  /// De reden in een fout van de relay: platte JSON {"fout":"…"}.
  static func foutCode(_ d: Data) -> String? {
    ((try? JSONSerialization.jsonObject(with: d)) as? [String: Any])?["fout"] as? String
  }

  /// Een status (met de `fout` van de relay) als weigering; nil bij 2xx. Via de relay komen 401, 402, 403 en 429 alleen van
  /// de relay zelf; een fout van Tinfoil wordt 502 {"fout":"kluis"} (zoek-relay/kluis.js).
  static func van(status: Int, fout: String?, eigen: Bool) -> KluisWeigering? {
    if (200..<300).contains(status) { return nil }
    if eigen {
      switch status {
      case 401, 402, 403: return .sleutelFout
      case 413: return .teGroot
      case 429: return .teDruk
      default: return .onbereikbaar
      }
    }
    switch (status, fout) {
    case (401, _):
      switch proefReden() { case "vol": return .proefVol; case "proef-voorbij": return .proefVoorbij; default: return .geenPro }
    case (402, _): return .tegoedOp
    case (403, "model-niet-in-abonnement"): return .modelNietInAbonnement
    case (403, _): return .geenPro
    case (413, _): return .teGroot
    case (429, "kimi-dag-op"): return .kimiOp
    case (429, _), (503, "teller-druk"): return .teDruk
    case (502, "kluis"): return .storing
    case (504, "kluis-traag"): return .traag
    default: return .onbereikbaar
    }
  }
}

/// Het antwoord van de kluis lezen (2 dec, review): leeg is geen storing.
/// Zoeken op het web in de kluis (3 dec: "gebruik gwn die tinfoil"): Tinfoil web_search_options. Het model zoekt zelf,
/// in de kluis, via Exa (die ziet alleen het adres van de kluis). $0,05 per vraag waarin gezocht werd; de relay rekent het mee
/// (kop X-Melo-Zoekt, zoek-relay/kluis.js). `opWeb` zet het aan voor één vraag; `bronnen` vangt de url_citation-adressen op,
/// zodat de linkcontrole alleen die bronnen klikbaar laat (een webpagina kan het model een andere link laten noemen).
enum KluisZoeken {
  final class Bronnen: @unchecked Sendable {
    private let slot = NSLock()
    private var lijst: [String] = []
    init() {}
    var urls: [String] { slot.withLock { lijst } }
    func voeg(_ u: [String]) { slot.withLock { lijst += u } }
  }
  @TaskLocal static var opWeb = false
  @TaskLocal static var bronnen: Bronnen? = nil
  /// De adressen uit de url_citation-aantekeningen van een chat/completions-antwoord.
  static func adressen(uit d: Data) -> [String] {
    guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
          let m = (j["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any],
          let a = m["annotations"] as? [[String: Any]] else { return [] }
    return a.compactMap { x in
      guard x["type"] as? String == "url_citation" else { return nil }
      return ((x["url_citation"] as? [String: Any])?["url"] ?? x["url"]) as? String
    }
  }
}

enum KluisAntwoord {
  static var afgekaptZin: String {
    L("(Het antwoord werd te lang en is hier afgekapt. Vraag gerust om de rest.)",
      "(The answer got too long and was cut off here. Feel free to ask for the rest.)",
      "(Die Antwort wurde zu lang und ist hier abgeschnitten. Frag gern nach dem Rest.)")
  }
  /// Gooit `.leeg` bij een antwoord zonder tekst en `.onbereikbaar` als het geen chatantwoord is.
  static func lees(_ d: Data) throws -> String {
    guard let k = EigenServer.leesKeuze(d) else { throw KluisWeigering.onbereikbaar }
    guard !k.tekst.isEmpty else { throw KluisWeigering.leeg }
    return k.afgekapt ? k.tekst + "\n\n" + afgekaptZin : k.tekst
  }
}

/// Eén client voor de kluis, met één opbouw tegelijk (review 2 dec): wie vraagt terwijl hij gebouwd wordt, wacht op dezelfde.
/// Na een fout gooit de lijn hem weg (`weg`), zodat de volgende vraag een verse bouwt in plaats van tot de app sluit te falen.
actor KluisOpbouw<C: AnyObject & Sendable> {
  private let maak: @Sendable () async throws -> C
  private let sluit: @Sendable (C) async -> Void
  private var klaar: C?
  private var bezig: Task<C, Error>?
  private var ronde = 0

  init(maak: @escaping @Sendable () async throws -> C, sluit: @escaping @Sendable (C) async -> Void = { _ in }) {
    self.maak = maak; self.sluit = sluit
  }

  func client() async throws -> C {
    if let klaar { return klaar }
    if let bezig { return try await bezig.value }
    let mijn = ronde
    let t = Task { try await maak() }
    bezig = t
    do {
      let c = try await t.value
      if ronde == mijn { klaar = c; bezig = nil }
      return c
    } catch {
      if ronde == mijn { bezig = nil }
      throw error
    }
  }

  func weg() async {
    ronde += 1
    let oud = klaar
    klaar = nil; bezig = nil
    if let oud { await sluit(oud) }
  }
}

/// Eén vraag aan de kluis zonder dat je een wegvallende router merkt (2 dec: "er moet sowieso geen kapotte verbinding
/// zijn"). Onbereikbaar, een storing of een mislukte controle: stil hooguit twee nieuwe pogingen, elk met een verse router
/// (`weg`) en een korte pauze (0,5 s, dan 1,5 s); pas daarna de zin. Nooit opnieuw bij 401/402/403/413/504, te druk of een
/// foute sleutel, en nooit als de vraag de kluis misschien al bereikte (`Verstuurd`): dan niet dubbel versturen.
/// Geen Pro terwijl er misschien net een bewijs komt: eerst dat bewijs, dan één keer opnieuw.
enum KluisPoging {
  static let pauzes: [Double] = [0.5, 1.5]

  /// De vraag kan al door de kluis verwerkt zijn (de verbinding brak na het versturen): nooit opnieuw. Naar buiten komt `fout`.
  struct Verstuurd: Error {
    let fout: KluisWeigering
    init(_ fout: KluisWeigering) { self.fout = fout }
  }

  /// Kwam de vraag misschien al aan? Alleen bij een fout vóór de verbinding er was (naam, verbinden, TLS, geen internet) zeker niet.
  static func verstuurd(_ code: URLError.Code) -> Bool {
    ![.cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .notConnectedToInternet, .secureConnectionFailed].contains(code)
  }

  static func metHerkansing(vernieuwBewijs: (@Sendable () async -> Void)?, weg: @Sendable () async -> Void,
                            wacht: @Sendable (Double) async -> Void = { try? await Task.sleep(for: .seconds($0)) },
                            poging: @Sendable () async throws -> String) async throws -> String {
    var stil = 0, bewijsVernieuwd = false
    while true {
      do { return try await poging() }
      catch let v as Verstuurd { throw v.fout }
      catch let w as KluisWeigering where w.stilOpnieuw && stil < pauzes.count {
        MeloStappen.gedeeld.meld(MeloStap(.opnieuw))   // Wat Melo doet (2 dec): de stille herkansing is een echte stap
        await weg()
        await wacht(pauzes[stil])
        stil += 1
      } catch KluisWeigering.geenPro where vernieuwBewijs != nil && !bewijsVernieuwd {
        bewijsVernieuwd = true
        await vernieuwBewijs?()
      }
    }
  }
}

extension KluisWeigering {
  /// Stil opnieuw proberen met een verse router (KluisPoging): de verbinding of de controle, niet de vraag zelf.
  var stilOpnieuw: Bool { [.onbereikbaar, .storing, .controleMislukt, .nietGecontroleerd].contains(self) }
}

/// De verbinding warm houden (2 dec): bij de start, als de app naar voren komt, en stil vóór het uur van de controle om is.
enum KluisWarm {
  /// Zoveel seconden vóór het einde van het uur vernieuwt Melo de controle al.
  static let marge: TimeInterval = 300
  static func moetVernieuwen(_ b: KluisBewijs?, nu: Date) -> Bool {
    guard let b, b.geslaagd, b.vertrouwd else { return true }
    let leeftijd = nu.timeIntervalSince(b.gecontroleerd)
    return leeftijd < 0 || leeftijd >= KluisBewijs.geldig - marge
  }
  /// Hoe lang tot de volgende stille vernieuwing: na een mislukte of geen controle een minuut.
  static func wachtTot(_ b: KluisBewijs?, nu: Date) -> TimeInterval {
    guard let b, b.geslaagd else { return 60 }
    return max(0, b.gecontroleerd.addingTimeInterval(KluisBewijs.geldig - marge).timeIntervalSince(nu))
  }
}

/// Volgnummers voor de uitkomsten van de controle (DenkplekLijnen.zie): een oudere uitkomst die later binnenkomt, overschrijft
/// een nieuwere niet.
final class KluisVolgorde: @unchecked Sendable {
  private let slot = NSLock()
  private var volgende = 0, hoogste = 0
  func nummer() -> Int { slot.lock(); defer { slot.unlock() }; volgende += 1; return volgende }
  func mag(_ n: Int) -> Bool {
    slot.lock(); defer { slot.unlock() }
    guard n > hoogste else { return false }
    hoogste = n
    return true
  }
}

/// De versleutelde lijn naar de kluis. De echte versie (KluisLijnTinfoil, App/) gebruikt tinfoil-swift; die moet:
///  1. het bewijs ophalen (via de relay of direct) en OP HET TOESTEL controleren: de hardware en een ondertekende release van
///     de router van Tinfoil (sinds 2 dec geen vaste meting meer; die alleen nog in -kluisPinProef);
///  2. de body versleutelen met EHBP tot de sleutel uit dat bewijs;
///  3. nooit platte tekst versturen, ook niet als de controle faalt (dan `KluisWeigering`).
protocol KluisLijn: Sendable {
  func controleer() async throws -> KluisBewijs
  /// Eén chatbeurt, OpenAI-vorm. Gooit KluisWeigering als er niets verstuurd mocht worden.
  func vraag(_ berichten: [ChatBericht], model: String, maxTokens: Int) async throws -> String
  /// Hetzelfde met een temperatuur (2 dec): 0,6 voor gewone chat, 0 voor plekken die JSON of een vast formaat verwachten.
  func vraag(_ berichten: [ChatBericht], model: String, maxTokens: Int, temperatuur: Double) async throws -> String
}

extension KluisLijn {
  /// Een lijn zonder eigen temperatuur (zoals een nep-lijn in een toets): de gewone vraag.
  func vraag(_ berichten: [ChatBericht], model: String, maxTokens: Int, temperatuur: Double) async throws -> String {
    try await vraag(berichten, model: model, maxTokens: maxTokens)
  }
}

struct ChatBericht: Codable, Equatable, Sendable {
  let role: String
  let content: String
  /// Afbeeldingen bij dit bericht (3 dec, tester: "het beschrijft alleen de herkende tekst, niet de foto"): JPEG's die als
  /// image_url meegaan naar een model dat kan kijken. Leeg = precies het oude formaat (content is gewone tekst), zodat elke
  /// lijn zonder beelden (eigen server, takenmotor) niets merkt. Niet bewaard: alleen voor deze ene vraag.
  var beelden: [Data] = []
  init(role: String, content: String, beelden: [Data] = []) { self.role = role; self.content = content; self.beelden = beelden }
  static func systeem(_ t: String) -> ChatBericht { .init(role: "system", content: t) }
  static func gebruiker(_ t: String) -> ChatBericht { .init(role: "user", content: t) }

  private enum CodingKeys: String, CodingKey { case role, content }
  private struct Deel: Encodable {
    struct Adres: Encodable { let url: String }
    let type: String
    var text: String? = nil
    var image_url: Adres? = nil
  }
  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    role = try c.decode(String.self, forKey: .role)
    content = try c.decode(String.self, forKey: .content)
  }
  func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(role, forKey: .role)
    guard !beelden.isEmpty else { try c.encode(content, forKey: .content); return }
    // OpenAI-vorm (Tinfoil chat/completions): eerst de tekst, dan elke afbeelding als data-URL.
    var delen = c.nestedUnkeyedContainer(forKey: .content)
    try delen.encode(Deel(type: "text", text: content))
    for b in beelden { try delen.encode(Deel(type: "image_url", image_url: .init(url: "data:image/jpeg;base64," + b.base64EncodedString()))) }
  }
}

// MARK: - Naar een TaakModel

enum DenkplekModel {
  /// Een TaakModel (Taakmotor.swift) voor deze denkplek. `toestel` = het model dat nu al gekozen is (Gemma of Apple).
  /// Faalt de kluis met een weigering die terugvalt (tegoed op, geen Pro, onbereikbaar), dan het toestel, en `meld` krijgt de zin.
  /// Faalt de controle, dan "" (de takenmotor vraagt dan terug) en `meld` krijgt de zin. Nooit stil naar een andere plek.
  /// `sterk`: het model voor moeilijke stappen in Melo Kluis (KluisNiveau.sterk), of nil.
  static func maak(_ plek: Denkplek, kluis: KluisLijn?, eigen: KluisLijn?, server: EigenServer?, sterk: String? = KluisNiveau.huidig.sterk(),
                   toestel: @escaping TaakModel, meld: @escaping @Sendable (String) -> Void) -> TaakModel {
    // Altijd via de kluis (29 nov): geen toestel als plek en geen stille terugval; zonder lijn een lege stap met de zin.
    let leeg: TaakModel = { @Sendable _, _ in "" }
    if AltijdKluis.aan, case .toestel = plek { return maak(.standaard, kluis: kluis, eigen: eigen, server: server, sterk: sterk, toestel: leeg, meld: meld) }
    let toestel: TaakModel = AltijdKluis.aan ? leeg : toestel
    switch plek {
    case .toestel: return toestel
    case .eigenServer(_, let model):
      guard let server else { return toestel }
      return { instructies, bericht in
        (try? await server.vraag([.systeem(instructies), .gebruiker(bericht)], model: model, maxTokens: 450)) ?? ""
      }
    case .meloKluis, .eigenTinfoil:
      let lijn: KluisLijn? = { if case .meloKluis = plek { return kluis } else { return eigen } }()
      guard let lijn else { meld(KluisWeigering.nietGecontroleerd.zin); return { _, _ in "" } }
      // 2 dec ("dit moet sws naar deepseek, die is gewoon goed genoeg"): met Melo Cloud elke stap DeepSeek V4.1 Flash,
      // geen GPT-OSS voor makkelijke en geen Kimi voor moeilijke stappen. `sterk` en makkelijk/moeilijk blijven staan voor een
      // latere knop "Denk dieper", maar kiezen nu niets. Je eigen Tinfoil-sleutel houdt je eigen model.
      let model: String = { switch plek { case .eigenTinfoil(let m): m; default: KluisNiveau.basisModel } }()
      let sterk: String? = nil
      return { instructies, bericht in
        let licht: String? = nil
        do {
          let eerst = licht ?? sterk.flatMap { moeilijk(instructies, bericht) ? $0 : nil } ?? model
          // Leeg (status 200 zonder tekst, review 2 dec) telt als een leeg antwoord, niet als storing: dan hieronder DeepSeek.
          let vraag = { (m: String) async throws -> String in
            do { return try await lijn.vraag([.systeem(instructies), .gebruiker(bericht)], model: m, maxTokens: Denkplek.kluisMaxTokens, temperatuur: 0) }
            catch KluisWeigering.leeg { return "" }
          }
          let a: String
          // Kimi op vandaag, of een model dat niet in het abonnement zit: DeepSeek.
          do { a = try await vraag(eerst) } catch let w as KluisWeigering where w == .kimiOp || w == .modelNietInAbonnement { return try await vraag(model) }
          if eerst != model, a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return try await vraag(model) }   // GPT-OSS of Kimi gaf niets: DeepSeek
          if let sterk, eerst != sterk, a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            do { return try await vraag(sterk) } catch let w as KluisWeigering where w == .kimiOp || w == .modelNietInAbonnement { return a }
          }
          return a
        } catch let w as KluisWeigering {
          meld(w.zin)
          return w.naarToestel ? await toestel(instructies, bericht) : ""
        } catch {
          meld(KluisWeigering.onbereikbaar.zin)
          return KluisWeigering.onbereikbaar.naarToestel ? await toestel(instructies, bericht) : ""
        }
      }
    }
  }
}

extension DenkplekModel {
  /// Is dit een moeilijke stap? Dan Kimi (alleen bij Max en Gezin Plus voor ouders). Lange context, of een opdracht met meerdere
  /// stappen. Bewust simpel en goedkoop: een mislukte DeepSeek-poging (leeg antwoord) gaat daarna ook naar Kimi.
  /// Makkelijk: een korte vraag om samen te vatten, kort te antwoorden of te ordenen, zonder meerdere stappen. Dan doet het model
  /// op deze Mac het werk; geeft dat niets, dan alsnog de kluis.
  static func makkelijk(_ instructies: String, _ bericht: String) -> Bool {
    guard bericht.count < 600, instructies.count + bericht.count < 4_000, !moeilijk(instructies, bericht) else { return false }
    let b = bericht.lowercased()
    let woorden = ["vat samen", "samenvat", "samenvatting", "kort antwoord", "antwoord kort", "sorteer", "orden", "ruim op", "tldr",
                   "summarize", "summarise", "summary", "short reply", "sort my", "tidy", "zusammenfass", "sortier"]
    // "vat deze mail kort samen": de woorden staan uit elkaar.
    return woorden.contains(where: b.contains) || (b.hasPrefix("vat ") && b.contains(" samen"))
  }

  static let langeContext = 12_000
  static func moeilijk(_ instructies: String, _ bericht: String) -> Bool {
    if instructies.count + bericht.count > langeContext { return true }
    let b = bericht.lowercased()
    let stappen = ["en daarna", "daarna ", "vervolgens", "en dan ", "eerst ", "and then", "after that", "first ", "und dann", "danach"]
    if stappen.contains(where: b.contains) { return true }
    // Een genummerde lijst van drie of meer punten.
    let regels = b.split(separator: "\n").filter { r in r.trimmingCharacters(in: .whitespaces).first.map { $0.isNumber || $0 == "-" || $0 == "•" } ?? false }
    return regels.count >= 3
  }
}

// MARK: - Altijd via de kluis: de route (29 nov 2026, AltijdKluis.swift)

extension AltijdKluis {
  enum Route: Equatable { case kluis(model: String), eigenTinfoil(model: String), eigenServer(URL, model: String) }

  /// Waar een chatantwoord heen gaat. Er is geen route naar het toestel: wie geen eigen AI koos, gaat naar de kluis.
  static func route(_ plek: Denkplek) -> Route {
    switch plek {
    // 2 dec: Melo Cloud altijd DeepSeek V4.1 Flash, wat er ook bewaard is.
    case .meloKluis: .kluis(model: KluisNiveau.basisModel)
    case .eigenTinfoil(let m): .eigenTinfoil(model: m)
    case .eigenServer(let u, let m): .eigenServer(u, model: m)
    case .toestel: .kluis(model: KluisNiveau.basisModel)
    }
  }

  /// Welk model in de kluis deze chatvraag krijgt. Kort (hooguit 1.500 tekens met het gesprek erbij) en geen meerdere stappen:
  /// GPT-OSS 120B. Moeilijk (lang of met stappen): Kimi als het abonnement dat heeft. Anders het standaardmodel.
  /// Sinds 2 dec ("dit moet sws naar deepseek"): altijd DeepSeek V4.1 Flash. De argumenten blijven voor een latere knop
  /// "Denk dieper" (dan Kimi, `sterk`, alleen als je daar zelf om vraagt).
  static func chatModel(_ vraag: String, standaard: String, sterk: String? = KluisNiveau.huidig.sterk()) -> String {
    KluisNiveau.basisModel
  }

  static let grootContext = 100_000
  /// Eén antwoord via de route. Gooit bij een fout; de chat zet dan `fout` neer.
  /// `getypt`: alleen wat de gebruiker typte (review 2 dec): daarop kiest Melo het model, niet op de hele opgebouwde vraag met
  /// gesprek, zoekresultaten en uitlegformaat (die maakte bijna elke vraag "moeilijk"). `eerder`: het gesprek tot nu toe, met
  /// echte rollen.
  static func antwoord(route plek: Denkplek = DenkplekKeuze.huidig, systeem: String, vraag: String, getypt: String? = nil, eerder: [ChatBericht] = [],
                       beelden: [Data] = [],
                       kluis: KluisLijn?, eigen: KluisLijn?, server: EigenServer?, temperatuur: Double = 0.6) async throws -> String {
    let berichten = [ChatBericht(role: "system", content: systeem)] + eerder + [ChatBericht(role: "user", content: vraag)]
    switch route(plek) {
    case .kluis(let m):
      guard let kluis else { throw KluisWeigering.nietGecontroleerd }
      // Met een foto (3 dec): de foto zelf gaat mee, naar het model van het abonnement (dat kan kijken; GPT-OSS niet). Geen
      // routing naar een ander model. De herkende tekst en wat erop staat blijven in de vraag, als steun.
      // Zoeken in de kluis (3 dec): het model van het abonnement, geen routing (de proef van 3 dec: DeepSeek zoekt).
      if KluisZoeken.opWeb && beelden.isEmpty {
        return try await kluis.vraag(berichten, model: m, maxTokens: Denkplek.kluisMaxTokens, temperatuur: temperatuur)
      }
      if !beelden.isEmpty {
        let metBeeld = Array(berichten.dropLast()) + [ChatBericht(role: "user", content: vraag, beelden: beelden)]
        do {
          let a = try await kluis.vraag(metBeeld, model: m, maxTokens: Denkplek.kluisMaxTokens, temperatuur: temperatuur)
          if !a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return a }
        } catch let w as KluisWeigering where [.leeg, .storing, .teGroot, .modelNietInAbonnement].contains(w) {
          // Weigert de kluis de foto (te groot, een storing, leeg), dan dezelfde vraag zonder foto, zoals vóór 3 dec: met de
          // herkende tekst en labels. Zo wordt een vraag met een foto nooit slechter dan eerst. Geen Pro, tegoed op of een
          // verbinding die wegviel gaan gewoon door naar de chat.
        }
      }
      // Routing (30 nov): een korte, makkelijke vraag naar GPT-OSS 120B, een moeilijke naar Kimi (als het abonnement dat heeft),
      // de rest naar het model van het abonnement (DeepSeek). Geeft het eerste model niets (leeg, Kimi op, niet in het
      // abonnement), dan alsnog DeepSeek.
      // Een heel groot document of gesprek (meer dan `grootContext` tekens) niet naar GPT-OSS (128k context): dan DeepSeek.
      var gekozen = chatModel(getypt ?? vraag, standaard: m)
      if gekozen == KluisNiveau.makkelijkModel, berichten.reduce(0, { $0 + $1.content.count }) > grootContext { gekozen = m }
      if gekozen != m {
        do {
          let a = try await kluis.vraag(berichten, model: gekozen, maxTokens: Denkplek.kluisMaxTokens, temperatuur: temperatuur)
          if !a.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return a }
        } catch let w as KluisWeigering where w == .kimiOp || w == .leeg || w == .modelNietInAbonnement {}
      }
      return try await kluis.vraag(berichten, model: m, maxTokens: Denkplek.kluisMaxTokens, temperatuur: temperatuur)
    case .eigenTinfoil(let m):
      guard let eigen else { throw KluisWeigering.nietGecontroleerd }
      return try await eigen.vraag(berichten, model: m, maxTokens: Denkplek.kluisMaxTokens, temperatuur: temperatuur)
    case .eigenServer(_, let m):
      guard let server else { throw KluisWeigering.nietGecontroleerd }
      return try await server.vraag(berichten, model: m, maxTokens: Denkplek.kluisMaxTokens)
    }
  }
}
