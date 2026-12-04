// Toets: elke AI-klus volgt de keuze uit de onboarding (2 dec 2026, besluit Robin). Aparte toetsschrijver
// (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht. Koos je Melo Cloud, je eigen Tinfoil-sleutel of je eigen server, dan
// gaat elke klus via die lijn; koos je het model op dit toestel, dan alles via het toestel. Nooit mengen, geen stille terugval.
// Gebouwd met de echte AltijdKluis.swift, Denkplek.swift, DenkplekMelder.swift, EigenServer.swift en Talen.swift; zelfde bestand
// op de Mac en de iPhone (toets-klusroute.sh kiest App/ of de hoofdmap). Geen netwerk (nep-lijn en nep-toestel in het geheugen,
// met tellers), geen echte gegevens, geen venster, geen Keychain. Willekeurige invoer: zaad in de uitslag.
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
}

struct LijnFout: Error {}

/// Nep-lijn (de kluis of je eigen AI): telt elke aanroep en onthoudt systeem en vraag.
final class NepLijn: @unchecked Sendable {
  private let slot = NSLock()
  private var _vragen: [(String, String)] = []
  var antwoord: Result<String, LijnFout>
  init(_ a: Result<String, LijnFout> = .success("lijn-antwoord")) { antwoord = a }
  var vragen: [(String, String)] { slot.withLock { _vragen } }
  var n: Int { slot.withLock { _vragen.count } }
  var lijn: @Sendable (String, String) async throws -> String {
    { [self] s, v in
      let a = slot.withLock { _vragen.append((s, v)); return antwoord }
      return try a.get()
    }
  }
}

/// Nep-toestel (het model op dit toestel): telt elke aanroep.
final class NepToestel: @unchecked Sendable {
  private let slot = NSLock()
  private var _n = 0
  var antwoord: String?
  init(_ a: String? = "toestel-antwoord") { antwoord = a }
  var n: Int { slot.withLock { _n } }
  func vraag() async -> String? { slot.withLock { _n += 1; return antwoord } }
}

// MARK: - De keuze uit de onboarding (UserDefaults, zie DenkplekKeuze)

let cloudKeuzes = ["kluis", "eigenTinfoil", "eigenServer"]
let metStandaard: [String?] = ["kluis", "eigenTinfoil", "eigenServer", nil]
func zetKeuze(_ k: String?) {
  let d = UserDefaults.standard
  for s in ["denkplek", "denkplek.model", "denkplek.server"] { d.removeObject(forKey: s) }
  switch k {
  case "kluis": d.set("kluis", forKey: "denkplek"); d.set("deepseek-v4-1-flash", forKey: "denkplek.model")
  case "eigenTinfoil": d.set("eigenTinfoil", forKey: "denkplek"); d.set("kimi-k3-1-pro", forKey: "denkplek.model")
  case "eigenServer": d.set("eigenServer", forKey: "denkplek"); d.set("llama-voorbeeld", forKey: "denkplek.model")
                      d.set("https://ai.voorbeeld.test", forKey: "denkplek.server")
  case "toestel": d.set("toestel", forKey: "denkplek")
  default: break
  }
}
/// Klopt de opzet van de toets zelf? (De keuze moet echt gelezen worden zoals bedoeld.)
func keuzeKlopt(_ k: String?) -> Bool {
  switch (k, DenkplekKeuze.huidig) {
  case ("kluis", .meloKluis), ("eigenTinfoil", .eigenTinfoil), ("eigenServer", .eigenServer), ("toestel", .toestel), (nil, .meloKluis): return true
  default: return false
  }
}

// MARK: - Eigen hulp (niet de code van de app)

/// Eigen trim: alleen spatie, tab, regeleinde.
func trimEigen(_ s: String) -> String {
  let wit: Set<Character> = [" ", "\t", "\n", "\r", "\r\n"]
  var a = Array(s)
  while let f = a.first, wit.contains(f) { a.removeFirst() }
  while let l = a.last, wit.contains(l) { a.removeLast() }
  return String(a)
}
func dictGelijk(_ a: [String: Any]?, _ b: [String: Any]) -> Bool {
  guard let a else { return false }
  return NSDictionary(dictionary: a).isEqual(to: b)
}

@main struct ToetsKlusroute {
  static func main() async {
    let oudeKeuze = UserDefaults.standard.string(forKey: "denkplek")
    AltijdKluis.toets = true
    AltijdKluis.lijn = nil
    var w = Willekeur()
    var asyncFouten: [(String, String?)] = []   // eigenschappen met async controle: (naam, eerste fout)

    // MARK: 1. Klusroute.lijn volgt de keuze
    print("1. Klusroute.lijn")
    do {
      for k in metStandaard {
        zetKeuze(k)
        let naam = k ?? "geen keuze (standaard Melo Cloud)"
        kijk(keuzeKlopt(k), "opzet: keuze \(naam) wordt gelezen", "\(DenkplekKeuze.huidig)")
        kijk(AltijdKluis.aan, "\(naam): AltijdKluis.aan")
        AltijdKluis.lijn = nil
        kijk(Klusroute.lijn != nil, "\(naam), AltijdKluis.lijn nog nil: Klusroute.lijn is er toch")
        if let l = Klusroute.lijn {
          do { _ = try await l("S", "V"); kijk(false, "\(naam), geen AltijdKluis.lijn: aanroepen gooit een fout") }
          catch { kijk(true, "\(naam), geen AltijdKluis.lijn: aanroepen gooit een fout (nooit het toestel)") }
        }
        let nep = NepLijn(.success("Antwoord van \(naam)"))
        AltijdKluis.lijn = nep.lijn
        if let l = Klusroute.lijn {
          let a = try? await l("Systeem \(naam)", "Vraag \(naam)")
          kijk(a == "Antwoord van \(naam)", "\(naam): geeft door wat AltijdKluis.lijn geeft", a.debugDescription)
          kijk(nep.n == 1 && nep.vragen.first?.0 == "Systeem \(naam)" && nep.vragen.first?.1 == "Vraag \(naam)",
               "\(naam): AltijdKluis.lijn kreeg precies één keer dezelfde systeem en vraag", "\(nep.vragen)")
        } else { kijk(false, "\(naam): Klusroute.lijn is er met AltijdKluis.lijn") }
        let kapot = NepLijn(.failure(LijnFout()))
        AltijdKluis.lijn = kapot.lijn
        if let l = Klusroute.lijn {
          do { _ = try await l("S", "V"); kijk(false, "\(naam): een fout van de lijn komt door") }
          catch { kijk(kapot.n == 1, "\(naam): een fout van de lijn komt door", "n=\(kapot.n)") }
        }
      }
      zetKeuze("toestel")
      kijk(keuzeKlopt("toestel"), "opzet: keuze toestel wordt gelezen")
      kijk(!AltijdKluis.aan, "toestel: AltijdKluis.aan is false")
      AltijdKluis.lijn = nil
      kijk(Klusroute.lijn == nil, "toestel, geen AltijdKluis.lijn: Klusroute.lijn is nil")
      let nep = NepLijn()
      AltijdKluis.lijn = nep.lijn
      kijk(Klusroute.lijn == nil, "toestel, ook met een AltijdKluis.lijn: Klusroute.lijn is nil")
      kijk(nep.n == 0, "toestel: de lijn werd niet gevraagd")
      AltijdKluis.lijn = nil
    }

    // MARK: 2. Klusroute.tekst: nooit mengen, geen stille terugval
    print("2. Klusroute.tekst")
    do {
      for k in metStandaard {
        zetKeuze(k)
        let naam = k ?? "geen keuze"
        // Gewoon antwoord, met witruimte eromheen.
        var nep = NepLijn(.success("  \n Werk \t\n"))
        AltijdKluis.lijn = nep.lijn
        var toestel = NepToestel()
        var a = await Klusroute.tekst(systeem: "Kies een map.", vraag: "Factuur van de kapper", toestel: toestel.vraag)
        kijk(a == "Werk", "\(naam): antwoord van de lijn, zonder witruimte eromheen", a.debugDescription)
        kijk(nep.n == 1, "\(naam): de lijn precies één keer gevraagd", "n=\(nep.n)")
        kijk(nep.vragen.first?.0 == "Kies een map." && nep.vragen.first?.1 == "Factuur van de kapper", "\(naam): met deze systeem en vraag", "\(nep.vragen)")
        kijk(toestel.n == 0, "\(naam): het toestel NOOIT gevraagd", "n=\(toestel.n)")
        // Leeg of alleen witruimte.
        for leeg in ["", "   ", "\n\n", " \t\r\n "] {
          nep = NepLijn(.success(leeg)); AltijdKluis.lijn = nep.lijn; toestel = NepToestel()
          a = await Klusroute.tekst(systeem: "S", vraag: "V", toestel: toestel.vraag)
          kijk(a == nil && nep.n == 1 && toestel.n == 0, "\(naam): lijn geeft \(leeg.debugDescription): nil, geen toestel", "\(a.debugDescription) lijn=\(nep.n) toestel=\(toestel.n)")
        }
        // Fout van de lijn: nil, en ook dan geen toestel.
        nep = NepLijn(.failure(LijnFout())); AltijdKluis.lijn = nep.lijn; toestel = NepToestel()
        a = await Klusroute.tekst(systeem: "S", vraag: "V", toestel: toestel.vraag)
        kijk(a == nil && nep.n == 1, "\(naam): fout van de lijn: nil", "\(a.debugDescription) lijn=\(nep.n)")
        kijk(toestel.n == 0, "\(naam): fout van de lijn: toch NIET het toestel", "toestel=\(toestel.n)")
        // Nog geen lijn gezet: nil, geen toestel.
        AltijdKluis.lijn = nil; toestel = NepToestel()
        a = await Klusroute.tekst(systeem: "S", vraag: "V", toestel: toestel.vraag)
        kijk(a == nil && toestel.n == 0, "\(naam): AltijdKluis.lijn nog nil: nil, geen toestel", "\(a.debugDescription) toestel=\(toestel.n)")
      }
      // Heel lang en andere talen (via Melo Cloud).
      zetKeuze("kluis")
      let lang = String(repeating: "lang antwoord ", count: 10_000) + "einde"
      var nep = NepLijn(.success("\n" + lang + "\n")); AltijdKluis.lijn = nep.lijn
      var toestel = NepToestel()
      var a = await Klusroute.tekst(systeem: "S", vraag: String(repeating: "v", count: 200_000), toestel: toestel.vraag)
      kijk(a == lang && toestel.n == 0, "heel lang antwoord: heel, getrimd", "lengte \(a?.count ?? -1)")
      kijk(nep.vragen.first?.1.count == 200_000, "heel lange vraag: heel doorgegeven")
      for t in ["Gezondheid", "Health", "Gesundheit", "Santé", "Salud", "健康 👍🏽"] {
        nep = NepLijn(.success(" \(t) ")); AltijdKluis.lijn = nep.lijn; toestel = NepToestel()
        a = await Klusroute.tekst(systeem: "S", vraag: t, toestel: toestel.vraag)
        kijk(a == t && toestel.n == 0, "taal/tekens: \(t)", a.debugDescription)
      }
      // Keuze toestel: precies één keer het toestel, de lijn nooit.
      zetKeuze("toestel")
      nep = NepLijn(.success("van de lijn")); AltijdKluis.lijn = nep.lijn
      toestel = NepToestel("  Gezondheid\n")
      a = await Klusroute.tekst(systeem: "S", vraag: "V", toestel: toestel.vraag)
      kijk(a == "Gezondheid", "toestel: antwoord van het toestel, getrimd", a.debugDescription)
      kijk(toestel.n == 1, "toestel: precies één keer gevraagd", "n=\(toestel.n)")
      kijk(nep.n == 0, "toestel: de lijn NOOIT gevraagd, ook al staat hij", "n=\(nep.n)")
      for (naam, t) in [("nil", nil), ("leeg", ""), ("witruimte", " \n\t ")] as [(String, String?)] {
        toestel = NepToestel(t)
        a = await Klusroute.tekst(systeem: "S", vraag: "V", toestel: toestel.vraag)
        kijk(a == nil && toestel.n == 1 && nep.n == 0, "toestel geeft \(naam): nil, geen lijn", "\(a.debugDescription) toestel=\(toestel.n) lijn=\(nep.n)")
      }
      AltijdKluis.lijn = nil
      toestel = NepToestel("Werk")
      a = await Klusroute.tekst(systeem: "S", vraag: "V", toestel: toestel.vraag)
      kijk(a == "Werk" && toestel.n == 1, "toestel zonder AltijdKluis.lijn: gewoon het toestel")

      // Eigenschap: willekeurige keuze, lijn-gedrag en antwoorden. Verwachting: eigen trim en eigen regel.
      let aantal = max(50, w.aantal / 2)
      var eerste: String? = nil
      for i in 1...aantal {
        let k: String? = w.kans.kies(["kluis", "eigenTinfoil", "eigenServer", "toestel", nil] as [String?])
        let lijnGezet = w.kans.ja(0.85)
        let lijnFaalt = w.kans.ja(0.2)
        let kern = w.kans.ja(0.15) ? "" : w.kans.tekst("abcxyzéëßçñ€12 .,!?Ü", 1...30)
        let lijnTekst = w.kans.tekst(" \n\t\r", 0...3) + kern + w.kans.tekst(" \n\t", 0...3)
        let toestelTekst: String? = w.kans.ja(0.15) ? nil : w.kans.tekst(" \n", 0...2) + w.kans.tekst("klmnoöp 9", 0...12) + w.kans.tekst(" \n", 0...2)
        zetKeuze(k)
        let nep = NepLijn(lijnFaalt ? .failure(LijnFout()) : .success(lijnTekst))
        AltijdKluis.lijn = lijnGezet ? nep.lijn : nil
        let toestel = NepToestel(toestelTekst)
        let sys = "sys\(i)", vr = "vraag\(i)"
        let r = await Klusroute.tekst(systeem: sys, vraag: vr, toestel: toestel.vraag)
        let viaToestel = k == "toestel"
        let verwacht: String?
        if viaToestel { verwacht = toestelTekst.map(trimEigen).flatMap { $0.isEmpty ? nil : $0 } }
        else if !lijnGezet || lijnFaalt { verwacht = nil }
        else { let t = trimEigen(lijnTekst); verwacht = t.isEmpty ? nil : t }
        let lijnN = viaToestel || !lijnGezet ? 0 : 1, toestelN = viaToestel ? 1 : 0
        if r != verwacht || nep.n != lijnN || toestel.n != toestelN
            || (lijnN == 1 && (nep.vragen.first?.0 != sys || nep.vragen.first?.1 != vr)) {
          eerste = "poging \(i): keuze \(k ?? "-"), lijn \(lijnGezet ? (lijnFaalt ? "faalt" : lijnTekst.debugDescription) : "nil"), toestel \(toestelTekst.debugDescription) → \(r.debugDescription) (verwacht \(verwacht.debugDescription)), lijn \(nep.n)× (verwacht \(lijnN)), toestel \(toestel.n)× (verwacht \(toestelN))"
          break
        }
      }
      asyncFouten.append(("tekst: nooit mengen, één keer de gekozen kant, eigen trim (\(aantal)×)", eerste))
      AltijdKluis.lijn = nil
    }

    // MARK: 3. Klusroute.woord
    print("3. Klusroute.woord")
    do {
      let mappen = ["werk", "gezondheid", "geld", "reizen"]
      let gevallen: [(String, [String], String?, String)] = [
        ("Gezondheid.", mappen, "gezondheid", "punt erachter, hoofdletter"),
        ("GELD", mappen, "geld", "hoofdletters"),
        ("geldzaken", mappen, nil, "geldzaken is niet geld (heel woord)"),
        ("Dit hoort bij geldzaken, niet bij werk", mappen, "werk", "geldzaken overgeslagen, daarna werk"),
        ("Ik denk: werk", mappen, "werk", "aan het eind"),
        ("**Reizen**", mappen, "reizen", "markdown eromheen"),
        ("\"werk\"", mappen, "werk", "aanhalingstekens"),
        ("Het is geld, geen gezondheid", ["gezondheid", "geld"], "geld", "vroegste in het antwoord, niet eerste in de lijst"),
        ("gezondheid of geld", ["geld", "gezondheid"], "gezondheid", "vroegste in het antwoord"),
        ("huiswerk", mappen, nil, "huiswerk is niet werk"),
        ("werken", mappen, nil, "werken is niet werk"),
        ("Geen idee", mappen, nil, "geen enkele"),
        ("", mappen, nil, "leeg antwoord"),
        ("   \n ", mappen, nil, "alleen witruimte"),
        ("werk", [], nil, "lege opties"),
        ("école", ["ecole", "werk"], "ecole", "accent in het antwoord"),
        ("ECOLE", ["École", "werk"], "École", "accent in de optie: de optie zoals geschreven"),
        ("Cafe", ["café"], "café", "café zonder accent"),
        ("Gesundheit", ["Gesundheit", "Arbeit"], "Gesundheit", "Duits"),
        ("ARBEIT!", ["Gesundheit", "Arbeit"], "Arbeit", "Duits, hoofdletters"),
        ("Santé", ["sante", "travail"], "sante", "Frans"),
        ("Salud y dinero", ["dinero", "salud"], "salud", "Spaans, vroegste"),
        ("Work.", ["Work", "Health"], "Work", "Engels"),
        ("geldzaken", ["geld", "geldzaken"], "geldzaken", "het hele woord, niet het stukje"),
        ("Map: Reizen\nReden: vakantie", mappen, "reizen", "op een eigen regel"),
      ]
      for (antw, opt, verwacht, wat) in gevallen {
        let r = Klusroute.woord(antw, uit: opt)
        kijk(r == verwacht, "woord: \(wat)", "\(antw.debugDescription) uit \(opt) → \(r.debugDescription), verwacht \(verwacht.debugDescription)")
      }
      let lang = String(repeating: "bla ", count: 50_000) + "Reizen"
      kijk(Klusroute.woord(lang, uit: mappen) == "reizen", "woord: heel lang, helemaal aan het eind")

      // Eigenschap: antwoord uit stukjes waarvan ik weet welke optie ze zijn (eigen tabel, geen code van de app).
      let opties = ["geld", "werk", "gezondheid", "ecole", "reizen"]
      let stukjes: [(String, String?)] = [
        ("geld", "geld"), ("GELD", "geld"), ("Geld", "geld"), ("werk", "werk"), ("WERK", "werk"), ("Werk", "werk"),
        ("gezondheid", "gezondheid"), ("Gezondheid", "gezondheid"), ("école", "ecole"), ("ÉCOLE", "ecole"), ("Ecole", "ecole"),
        ("reizen", "reizen"), ("Reizen", "reizen"),
        ("geldzaken", nil), ("huiswerk", nil), ("werken", nil), ("reis", nil), ("zondheid", nil), ("ecoles", nil), ("de", nil),
        ("map", nil), ("Melo", nil), ("kiest", nil), ("ongeld", nil), ("reizende", nil), ("x", nil), ("42", nil)]
      let tussen = [" ", ", ", ". ", "\n", " — ", "! ", ": ", " (", ") ", "? ", "\t", " *", "* "]
      w.eigenschap("woord: de optie die als heel woord het vroegst staat") { g in
        var antw = g.ja(0.3) ? g.kies(tussen) : ""
        var verwacht: String? = nil
        for _ in 0..<g.geheel(0...8) {
          let (s, o) = g.kies(stukjes)
          if verwacht == nil, let o { verwacht = o }
          antw += s + g.kies(tussen)
        }
        let r = Klusroute.woord(antw, uit: opties)
        return r == verwacht ? nil : "\(antw.debugDescription) → \(r.debugDescription), verwacht \(verwacht.debugDescription)"
      }
    }

    // MARK: 4. Klusroute.getal
    print("4. Klusroute.getal")
    do {
      let gevallen: [(String, Int?, String)] = [
        ("Map 7 past het best", 7, "voorbeeld uit de opdracht"),
        ("cijfer: 10/10", 10, "eerste van twee"),
        ("-3", -3, "negatief"),
        ("De temperatuur is -12 graden, morgen 4", -12, "negatief in een zin"),
        ("0", 0, "nul"),
        ("Score 0 van 5", 0, "nul eerst"),
        ("007", 7, "voorloopnullen"),
        ("geen cijfers hier", nil, "geen cijfers"),
        ("", nil, "leeg"),
        ("  \n", nil, "alleen witruimte"),
        ("-", nil, "alleen een minteken"),
        ("Ich wähle 4", 4, "Duits"),
        ("Je choisis le numéro 12.", 12, "Frans"),
        ("Elijo la 9", 9, "Spaans"),
        ("I pick 3", 3, "Engels"),
        ("Ik kies nummer 2 omdat 5 te groot is", 2, "eerste getal"),
        ("**8**", 8, "markdown"),
        ("99999999999999999999999", nil, "past niet in Int"),
        ("\(Int.max)", Int.max, "precies Int.max"),
        ("\(Int.min)", Int.min, "precies Int.min"),
      ]
      for (t, verwacht, wat) in gevallen {
        let r = Klusroute.getal(t)
        kijk(r == verwacht, "getal: \(wat)", "\(t.debugDescription) → \(r.map(String.init) ?? "nil"), verwacht \(verwacht.map(String.init) ?? "nil")")
      }
      kijk(Klusroute.getal(String(repeating: "woord ", count: 50_000) + "17 en 3") == 17, "getal: heel lange tekst, getal aan het eind")

      w.eigenschap("getal: het eerste hele getal na tekst zonder cijfers") { g in
        let n = g.geheel(-1_000_000...1_000_000)
        let voor = g.tekst("abcdefghijklmnopqrstuvwxyz éëüñç:,.", 0...30) + " "
        let na = g.kies(["", " ", ".", "/10", " en daarna 99", " of -5", ", map 3", "%"])
        let t = voor + String(n) + na
        let r = Klusroute.getal(t)
        return r == n ? nil : "\(t.debugDescription) → \(r.map(String.init) ?? "nil"), verwacht \(n)"
      }
      w.eigenschap("getal: zonder cijfers altijd nil") { g in
        let t = g.tekst("abcdeéüñ -+.,:/ \n", 0...40)
        let r = Klusroute.getal(t)
        return r == nil ? nil : "\(t.debugDescription) → \(r!)"
      }
    }

    // MARK: 5. Klusroute.ja
    print("5. Klusroute.ja")
    do {
      let jaGevallen = ["yes", "Yes", "YES", "Yes.", "yes, that's right", "Ja", "ja!", "JA", "Ja, dat klopt", "oui", "Oui, bien sûr",
                        "sí", "Sí.", "SÍ", "si", "Si", "\"Yes\"", "'ja'", "**Ja**", "  \n yes", "¡Sí!", "* yes", "\"**Oui**\"", "...ja"]
      for t in jaGevallen { kijk(Klusroute.ja(t), "ja: \(t.debugDescription) → true") }
      let neeGevallen = ["No", "no", "nee", "Nee, ja", "nein", "Non", "", "   ", "yesterday", "Yesterday was fine", "jaar",
                         "jawel", "Sinds gisteren", "simpel", "ouiii", "Not yes", "Maybe yes", "\"No\"", "**Nee**", "?", "yess", "sim"]
      for t in neeGevallen { kijk(!Klusroute.ja(t), "ja: \(t.debugDescription) → false") }
      kijk(Klusroute.ja("Yes " + String(repeating: "x ", count: 50_000)), "ja: heel lang, begint met Yes")
      kijk(!Klusroute.ja(String(repeating: "x ", count: 50_000) + "yes"), "ja: heel lang, yes pas aan het eind → false")

      // Eigenschap: rommel vooraan, een woord, dan iets dat het woord afsluit. Eigen tabel.
      let jaWoorden = ["yes", "ja", "oui", "sí", "si"]
      let neeWoorden = ["no", "nee", "nein", "non", "yesterday", "jaar", "jawel", "sinds", "simpel", "ouistiti", "yesno", "misschien", "maybe"]
      let voor = [" ", "\n", "\"", "'", "*", "¡", ".", "!", "\t"]
      w.eigenschap("ja: begint met yes/ja/oui/sí/si na rommel vooraan") { g in
        let isJa = g.ja()
        var woord = isJa ? g.kies(jaWoorden) : g.kies(neeWoorden)
        switch g.geheel(0...2) { case 0: woord = woord.uppercased(); case 1: woord = woord.prefix(1).uppercased() + woord.dropFirst(); default: break }
        var t = ""
        for _ in 0..<g.geheel(0...4) { t += g.kies(voor) }
        t += woord + g.kies(["", ".", ",", "!", " ", "*", "\"", " dat klopt", ", ok", "\n"])
        if g.ja(0.3) { t += g.kies([" yes", " ja", " nee", " no"]) }
        let r = Klusroute.ja(t)
        return r == isJa ? nil : "\(t.debugDescription) → \(r), verwacht \(isJa)"
      }
    }

    // MARK: 6. Klusroute.json
    print("6. Klusroute.json")
    do {
      kijk(dictGelijk(Klusroute.json("```json\n{\"map\": \"Werk\"}\n```"), ["map": "Werk"]), "json: met ```json eromheen")
      kijk(dictGelijk(Klusroute.json("```\n{\"map\": \"Werk\"}\n```"), ["map": "Werk"]), "json: met ``` zonder taal")
      kijk(dictGelijk(Klusroute.json("Hier is het: {\"titel\": \"Tandarts\", \"dag\": 3} Groet, Melo"), ["titel": "Tandarts", "dag": 3]), "json: tekst ervoor en erna")
      kijk(dictGelijk(Klusroute.json("{\"a\": {\"b\": [1, 2, {\"c\": true}]}}"), ["a": ["b": [1, 2, ["c": true]]]]), "json: genest object")
      kijk(dictGelijk(Klusroute.json("{\"t\": \"een } en een {\"}"), ["t": "een } en een {"]), "json: accolades in een tekst")
      kijk(dictGelijk(Klusroute.json("{\"a\": 1} en {\"b\": 2}"), ["a": 1]), "json: het eerste object")
      kijk(dictGelijk(Klusroute.json("{\"stad\": \"Zürich\", \"prijs\": \"€5\", \"groet\": \"¡Hola!\", \"fr\": \"Ça va\"}"),
                      ["stad": "Zürich", "prijs": "€5", "groet": "¡Hola!", "fr": "Ça va"]), "json: andere talen en tekens")
      kijk(dictGelijk(Klusroute.json("{}"), [:]), "json: leeg object")
      kijk(dictGelijk(Klusroute.json("{\"n\": -3, \"z\": 0}"), ["n": -3, "z": 0]), "json: negatief en 0")
      for (t, wat) in [("[1, 2, 3]", "een lijst telt niet"), ("[]", "lege lijst"), ("{kapot", "kapot"), ("{\"a\": 1", "niet afgesloten"),
                       ("{\"a\": }", "kapotte waarde"), ("", "leeg"), ("geen json hier", "geen object"), ("\"tekst\"", "alleen een tekst"),
                       ("42", "alleen een getal"), ("```json\n```", "leeg codeblok"), ("{'a': 1}", "enkele aanhalingstekens")] {
        kijk(Klusroute.json(t) == nil, "json: \(wat) → nil", t.debugDescription)
      }
      var groot: [String: Any] = [:]
      for i in 0..<5_000 { groot["sleutel\(i)"] = "waarde \(i)" }
      let grootTekst = String(data: try! JSONSerialization.data(withJSONObject: groot), encoding: .utf8)!
      kijk(dictGelijk(Klusroute.json("Antwoord:\n```json\n" + grootTekst + "\n```\nKlaar."), groot), "json: heel groot object")

      w.eigenschap("json: een willekeurig object, ingepakt, komt heel terug") { g in
        var o: [String: Any] = [:]
        for _ in 0..<g.geheel(0...6) {
          let k = g.tekst("abcdeé_XYZ\" {}[]", 1...8)
          switch g.geheel(0...3) {
          case 0: o[k] = g.tekst("abc défg\"\\{}[],:\n€", 0...15)
          case 1: o[k] = g.geheel(-100_000...100_000)
          case 2: o[k] = g.ja()
          default: o[k] = ["x": g.geheel(0...9)]
          }
        }
        let kern = String(data: try! JSONSerialization.data(withJSONObject: o), encoding: .utf8)!
        let voor = g.ja(0.5) ? g.tekst("Hier is het antwoord: ", 0...22) : ""
        let na = g.ja(0.5) ? g.tekst(" Groetjes, Melo.", 0...16) : ""
        let t = g.ja(0.5) ? voor + "\n```json\n" + kern + "\n```\n" + na : voor + kern + na
        let r = Klusroute.json(t)
        return dictGelijk(r, o) ? nil : "\(t.debugDescription) → \(r.map { "\($0)" } ?? "nil")"
      }
      w.eigenschap("json: een lijst of tekst zonder object is nil") { g in
        let lijst = (0..<g.geheel(0...5)).map { _ in g.geheel(-9...9) }
        let t = g.ja() ? String(data: try! JSONSerialization.data(withJSONObject: lijst), encoding: .utf8)! : g.tekst("abc ,.:\"123\n", 0...30)
        let r = Klusroute.json(t)
        return r == nil ? nil : "\(t.debugDescription) → \(r!)"
      }
    }

    // Async eigenschappen: met het zaad in de uitslag.
    for (naam, eerste) in asyncFouten { w.eigenschap(naam, aantal: 1) { _ in eerste } }

    AltijdKluis.lijn = nil
    AltijdKluis.toets = false
    zetKeuze(nil)
    if let oudeKeuze { UserDefaults.standard.set(oudeKeuze, forKey: "denkplek") }
    let w2 = w.klaar("klusroute (willekeur)")
    print(fout == 0 ? "✓ klusroute \(goed)/0 (zaad \(w.zaad))" : "klusroute \(goed) goed, \(fout) fout (zaad \(w.zaad))")
    exit(fout == 0 && w2 == 0 ? 0 : 1)
  }
}
