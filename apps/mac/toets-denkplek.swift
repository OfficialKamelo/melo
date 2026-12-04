// Toets voor Denkplek + EigenServer. Draaien: ./toets-denkplek.sh (op de Mac, geen netwerk, geen echte gegevens).
import Foundation

typealias TaakModel = @Sendable (_ instructies: String, _ bericht: String) async -> String

var fouten = 0
func kijk(_ ok: Bool, _ wat: String) { print(ok ? "✓ \(wat)" : "✗ \(wat)"); if !ok { fouten += 1 } }

final class Melder: @unchecked Sendable { var zinnen: [String] = [] }

struct NepLijn: KluisLijn {
  let fout: Error?
  func controleer() async throws -> KluisBewijs { KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", gelijkAanPin: true) }
  func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String { if let fout { throw fout }; return "kluis:\(model)" }
}

@main struct Toets {
  static func main() async {
    let toestel: TaakModel = { _, _ in "toestel" }

    // Opslag: onbekend of half = standaard, nooit minder privé.
    kijk(DenkplekKeuze.lees(nil, model: nil, server: nil) == .standaard, "leeg = Melo Kluis")
    kijk(DenkplekKeuze.lees("onzin", model: "x", server: nil) == .standaard, "onbekend = Melo Kluis met standaardmodel")
    kijk(DenkplekKeuze.lees("kluis", model: "gemma4-31b", server: nil, niveau: .pro) == .meloKluis(model: "deepseek-v4-1-flash"), "Pro: Melo Kluis = DeepSeek V4.1 Flash")
    kijk(DenkplekKeuze.lees("kluis", model: "kimi-k3-1-pro", server: nil, niveau: .pro) == .meloKluis(model: "deepseek-v4-1-flash"), "Pro kan niet zelf Kimi kiezen")
    kijk(DenkplekKeuze.lees("kluis", model: nil, server: nil, niveau: .max) == .meloKluis(model: "deepseek-v4-1-flash"), "Max: gewone stappen DeepSeek")
    kijk(KluisNiveau.max.sterk() == "kimi-k3-1-pro" && KluisNiveau.pro.sterk() == "kimi-k3-1-pro" && KluisNiveau.gezin.sterk(ouder: false) == nil && KluisNiveau.gezin.sterk(ouder: true) == "kimi-k3-1-pro", "Kimi voor moeilijke stappen bij elk abonnement, niet voor kinderen")
    kijk(KluisNiveau.gezinplus.sterk(ouder: true) == "kimi-k3-1-pro" && KluisNiveau.gezinplus.sterk(ouder: false) == nil, "Gezin Plus: Kimi voor ouders, niet voor kinderen")
    kijk(KluisNiveau.gezinplus.sterk() == nil, "Gezin Plus zonder rol: als kind")
    kijk(DenkplekKeuze.lees("eigenTinfoil", model: "deepseek-v4-1-flash", server: nil, niveau: .max) == .eigenTinfoil(model: "deepseek-v4-1-flash"), "eigen sleutel: je eigen keuze")
    kijk(KluisNiveau.huidig == .pro && Denkplek.standaard == .meloKluis(model: "deepseek-v4-1-flash"), "zonder abonnementsgegevens: Pro")
    kijk(DenkplekKeuze.lees("eigenServer", model: "m", server: nil) == .standaard, "halve eigen server = standaard")
    kijk(DenkplekKeuze.lees("eigenTinfoil", model: "kimi-k3-1-pro", server: nil) == .eigenTinfoil(model: "kimi-k3-1-pro"), "eigen Tinfoil met model")
    kijk(DenkplekKeuze.lees("toestel", model: nil, server: nil) == .toestel, "toestel")
    kijk(Denkplek.toestel.gaatNaarKluis == false && Denkplek.standaard.gaatNaarKluis, "alleen kluis gaat het internet op")

    // Bewijs.
    let nu = Date()
    let goed = KluisBewijs(gecontroleerd: nu.addingTimeInterval(-60), geslaagd: true, vingerafdruk: String(repeating: "a3f9", count: 16), gelijkAanPin: true)
    kijk(goed.vers(nu: nu), "verse controle mag")
    kijk(!KluisBewijs(gecontroleerd: nu.addingTimeInterval(-4000), geslaagd: true, vingerafdruk: "a", gelijkAanPin: true).vers(nu: nu), "oude controle mag niet")
    kijk(!KluisBewijs(gecontroleerd: nu, geslaagd: true, vingerafdruk: "a", gelijkAanPin: false).vers(nu: nu), "andere vingerafdruk mag niet")
    kijk(!KluisBewijs(gecontroleerd: nu.addingTimeInterval(60), geslaagd: true, vingerafdruk: "a", gelijkAanPin: true).vers(nu: nu), "controle in de toekomst mag niet")
    kijk(goed.kort == "a3f9 a3f9 a3f9 a3f9 … a3f9", "korte vingerafdruk")

    // Naar een TaakModel.
    let m = Melder()
    let meld: @Sendable (String) -> Void = { m.zinnen.append($0) }
    var a = await DenkplekModel.maak(.standaard, kluis: NepLijn(fout: nil), eigen: nil, server: nil, toestel: toestel, meld: meld)("i", "b")
    kijk(a == "kluis:deepseek-v4-1-flash", "kluis antwoordt")
    a = await DenkplekModel.maak(.standaard, kluis: NepLijn(fout: KluisWeigering.controleMislukt), eigen: nil, server: nil, toestel: toestel, meld: meld)("i", "b")
    kijk(a == "" && m.zinnen.last == KluisWeigering.controleMislukt.zin, "mislukte controle: niets, en Melo zegt het")
    a = await DenkplekModel.maak(.standaard, kluis: NepLijn(fout: KluisWeigering.tegoedOp), eigen: nil, server: nil, toestel: toestel, meld: meld)("i", "b")
    kijk(a == "toestel" && m.zinnen.last == KluisWeigering.tegoedOp.zin, "tegoed op: toestel, en Melo zegt het")
    a = await DenkplekModel.maak(.eigenTinfoil(model: "kimi-k3-1-pro"), kluis: NepLijn(fout: nil), eigen: nil, server: nil, toestel: toestel, meld: meld)("i", "b")
    kijk(a == "", "eigen Tinfoil zonder sleutel: nooit stil via de kluis van Kamelo")

    // Eigen server: adressen.
    kijk(EigenServer.adres("localhost:11434")?.absoluteString == "http://localhost:11434/v1", "adres aanvullen")
    kijk(EigenServer.adres("http://localhost:8080/v1/")?.absoluteString == "http://localhost:8080/v1", "slash weg")
    kijk(EigenServer.adres("http://192.168.1.5:8000")?.absoluteString == "http://192.168.1.5:8000/v1", "eigen netwerk mag http")
    kijk(EigenServer.adres("http://voorbeeld.com/v1") == nil, "internet zonder https mag niet")
    kijk(EigenServer.adres("https://a:b@voorbeeld.com") == nil, "geen naam in het adres")
    kijk(EigenServer.adres("ftp://localhost") == nil && EigenServer.adres("  ") == nil, "rare adressen weg")

    // Eigen server: modellen en antwoord lezen.
    let lijst = #"{"data":[{"id":"gpt-oss:20b","capabilities":["completion","tools"]},{"id":"tiny","capabilities":["completion"]},{"id":"qwen","max_model_len":32768}]}"#
    let ms = EigenServer.leesModellen(Data(lijst.utf8))
    kijk(ms.count == 3 && ms[0].tools == true && ms[1].tools == false && ms[2].tools == nil, "modellen lezen")
    kijk(!ms[2].genoegContext && ms[0].genoegContext, "context onder 65.536 = waarschuwing")
    kijk(EigenServer.leesAntwoord(Data(#"{"choices":[{"message":{"content":" OK "}}]}"#.utf8)) == "OK", "antwoord lezen")
    kijk(EigenServer.leesAntwoord(Data(#"{"choices":[]}"#.utf8)) == nil, "leeg antwoord = nil")

    // De zin over de kluis (DenkplekMelder): één keer per antwoord; "Melo Kluis zit in Pro" één keer ooit (28 nov).
    UserDefaults.standard.removeObject(forKey: "denkplek.eenKeerGezegd")
    let md = DenkplekMelder()
    md.meld("a")
    kijk(md.neem() == "a" && md.neem() == nil, "melding één keer")
    md.meld(KluisWeigering.geenPro.zin, eenKeer: true); _ = md.neem()
    md.meld(KluisWeigering.geenPro.zin, eenKeer: true)
    kijk(md.neem() == nil, "geen Pro: maar één keer gezegd")
    UserDefaults.standard.removeObject(forKey: "denkplek.eenKeerGezegd")
    kijk(!KluisWeigering.sleutelFout.naarToestel && !KluisWeigering.controleMislukt.naarToestel && KluisWeigering.geenPro.naarToestel,
         "foute sleutel of mislukte controle: niet stil naar het toestel")
    a = await DenkplekModel.maak(.eigenTinfoil(model: "kimi-k3-1-pro"), kluis: nil, eigen: NepLijn(fout: KluisWeigering.sleutelFout), server: nil, toestel: toestel, meld: meld)("i", "b")
    kijk(a == "" && m.zinnen.last == KluisWeigering.sleutelFout.zin, "foute eigen sleutel: niets, en Melo zegt het")
    a = await DenkplekModel.maak(.standaard, kluis: NepLijn(fout: KluisWeigering.geenPro), eigen: nil, server: nil, toestel: toestel, meld: meld)("i", "b")
    kijk(a == "toestel", "geen Pro: het toestel antwoordt")

    // Max: Kimi alleen voor moeilijke stappen, of als DeepSeek leeg terugkwam.
    final class Telt: @unchecked Sendable { var modellen: [String] = [] }
    let t = Telt()
    struct KiesLijn: KluisLijn {
      let t: Telt; let leegVoor: String?
      func controleer() async throws -> KluisBewijs { KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", gelijkAanPin: true) }
      func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String { t.modellen.append(model); return model == leegVoor ? "" : "ok:\(model)" }
    }
    let ds = "deepseek-v4-1-flash", kimi = "kimi-k3-1-pro"
    a = await DenkplekModel.maak(.meloKluis(model: ds), kluis: KiesLijn(t: t, leegVoor: nil), eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)("i", "Zet morgen om 9 uur tandarts in mijn agenda")
    kijk(a == "ok:\(ds)" && t.modellen == [ds], "Max, gewone stap: DeepSeek")
    t.modellen = []
    a = await DenkplekModel.maak(.meloKluis(model: ds), kluis: KiesLijn(t: t, leegVoor: nil), eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)("i", "Zoek de factuur van Vos en daarna mail je hem een herinnering")
    kijk(a == "ok:\(ds)" && t.modellen == [ds], "Max, opdracht met stappen: ook DeepSeek (2 dec: altijd DeepSeek, geen Kimi)")
    t.modellen = []
    a = await DenkplekModel.maak(.meloKluis(model: ds), kluis: KiesLijn(t: t, leegVoor: ds), eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)("i", "Wat staat er morgen?")
    kijk(t.modellen == [ds] && !a.contains(kimi), "Max: DeepSeek leeg, geen stille Kimi (2 dec)")
    t.modellen = []
    a = await DenkplekModel.maak(.meloKluis(model: ds), kluis: KiesLijn(t: t, leegVoor: nil), eigen: nil, server: nil, sterk: nil, toestel: toestel, meld: meld)("i", "Zoek de factuur en daarna mail je hem")
    kijk(t.modellen == [ds], "kind in een gezin: altijd DeepSeek, ook bij stappen")
    t.modellen = []
    // Sinds 30 nov: makkelijk gaat in Melo Kluis naar de kluis, niet meer naar het toestel. Sinds 2 dec ("dit moet sws naar
    // deepseek"): ook dan DeepSeek V4.1 Flash, nooit GPT-OSS. makkelijkModel blijft bestaan voor een latere knop.
    let gpt = KluisNiveau.makkelijkModel
    kijk(gpt == "gpt-oss-120b", "makkelijk model = GPT-OSS 120B")
    a = await DenkplekModel.maak(.meloKluis(model: ds), kluis: KiesLijn(t: t, leegVoor: nil), eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)("i", "Vat deze mail kort samen")
    kijk(a == "ok:\(ds)" && t.modellen == [ds], "makkelijk (samenvatten): DeepSeek in de kluis, niet het toestel en niet GPT-OSS")
    t.modellen = []
    a = await DenkplekModel.maak(.meloKluis(model: ds), kluis: KiesLijn(t: t, leegVoor: gpt), eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)("i", "Vat deze mail kort samen")
    kijk(a == "ok:\(ds)" && t.modellen == [ds], "makkelijk: GPT-OSS wordt niet gevraagd, meteen DeepSeek")
    t.modellen = []
    a = await DenkplekModel.maak(.meloKluis(model: ds), kluis: KiesLijn(t: t, leegVoor: nil), eigen: nil, server: nil, sterk: nil, toestel: toestel, meld: meld)("i", "Vat deze mail kort samen")
    kijk(a == "ok:\(ds)" && t.modellen == [ds], "makkelijk zonder Kimi (kind): ook DeepSeek")
    t.modellen = []
    a = await DenkplekModel.maak(.eigenTinfoil(model: ds), kluis: nil, eigen: KiesLijn(t: t, leegVoor: nil), server: nil, sterk: kimi, toestel: toestel, meld: meld)("i", "Vat deze mail kort samen")
    kijk(a == "ok:\(ds)" && t.modellen == [ds], "eigen Tinfoil: makkelijk blijft je eigen model, geen GPT-OSS")
    t.modellen = []
    kijk(!DenkplekModel.makkelijk("i", "Vat de mail samen en daarna stuur je hem door"), "samenvatten met stappen is niet makkelijk")
    kijk(DenkplekModel.moeilijk(String(repeating: "x", count: 13_000), "kort"), "lange context = moeilijk")
    struct KimiOpLijn: KluisLijn {
      let t: Telt
      func controleer() async throws -> KluisBewijs { KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", gelijkAanPin: true) }
      func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String { t.modellen.append(model); if model == "kimi-k3-1-pro" { throw KluisWeigering.kimiOp }; return "ok:\(model)" }
    }
    t.modellen = []
    a = await DenkplekModel.maak(.meloKluis(model: ds), kluis: KimiOpLijn(t: t), eigen: nil, server: nil, sterk: kimi, toestel: toestel, meld: meld)("i", "Zoek de factuur en daarna mail je hem")
    kijk(a == "ok:\(ds)" && t.modellen == [ds], "stappen: meteen DeepSeek, Kimi wordt niet gevraagd")

    // AltijdKluis.chatModel: sinds 2 dec altijd DeepSeek V4.1 Flash, wat de vraag ook is (was: moeilijk → Kimi, kort → GPT-OSS).
    let stappenvraag = "Zoek de factuur en daarna mail je hem"
    kijk(AltijdKluis.chatModel(stappenvraag, standaard: ds, sterk: kimi) == ds, "chatModel: stappen → DeepSeek")
    kijk(AltijdKluis.chatModel(stappenvraag, standaard: ds, sterk: nil) == ds, "chatModel: stappen zonder Kimi → standaard")
    kijk(AltijdKluis.chatModel("Wat is de hoofdstad van Frankrijk?", standaard: ds, sterk: kimi) == ds, "chatModel: korte vraag → DeepSeek")
    kijk(AltijdKluis.chatModel("", standaard: ds, sterk: kimi) == ds, "chatModel: lege vraag → DeepSeek")
    kijk(AltijdKluis.chatModel(String(repeating: "a", count: 1_500), standaard: ds, sterk: kimi) == ds, "chatModel: precies 1.500 tekens → DeepSeek")
    kijk(AltijdKluis.chatModel(String(repeating: "a", count: 1_501), standaard: ds, sterk: kimi) == ds, "chatModel: 1.501 tekens → standaard")
    kijk(AltijdKluis.chatModel(String(repeating: "a", count: 12_001), standaard: ds, sterk: kimi) == ds, "chatModel: lange context → DeepSeek")
    kijk(AltijdKluis.chatModel(String(repeating: "a", count: 12_001), standaard: ds, sterk: nil) == ds, "chatModel: lange context zonder Kimi → standaard")
    kijk(AltijdKluis.chatModel("Doe dit:\n1. a\n2. b\n3. c", standaard: ds, sterk: kimi) == ds, "chatModel: lijst van drie punten → DeepSeek")
    kijk(AltijdKluis.chatModel("Kort:\n1. a\n2. b", standaard: ds, sterk: kimi) == ds, "chatModel: lijst van twee punten → DeepSeek")
    kijk(AltijdKluis.chatModel("Wat is 2+2?", standaard: "eigen-model", sterk: nil) == ds, "chatModel: kort → DeepSeek, ook als het standaardmodel anders is")
    kijk(AltijdKluis.chatModel("Wat is 2+2?", standaard: ds) == ds && AltijdKluis.chatModel(stappenvraag, standaard: ds) == ds, "chatModel zonder sterk: ook met Kimi in Pro altijd DeepSeek")

    // AltijdKluis.antwoord(route:) met chatModel.
    final class Fout: @unchecked Sendable { var model: String?; var fout: Error? }
    struct ChatLijn: KluisLijn {
      let t: Telt; let leegVoor: String?; let fout: Fout
      func controleer() async throws -> KluisBewijs { KluisBewijs(gecontroleerd: Date(), geslaagd: true, vingerafdruk: "ab", gelijkAanPin: true) }
      func vraag(_ b: [ChatBericht], model: String, maxTokens: Int) async throws -> String {
        t.modellen.append(model)
        if model == fout.model, let f = fout.fout { throw f }
        return model == leegVoor ? "  \n" : "ok:\(model)"
      }
    }
    func chat(_ plek: Denkplek, _ vraag: String, leegVoor: String? = nil, gooit: (String, Error)? = nil, kluis: Bool = true, eigen: Bool = false) async -> (String?, [String], Error?) {
      t.modellen = []
      let f = Fout(); f.model = gooit?.0; f.fout = gooit?.1
      let lijn = ChatLijn(t: t, leegVoor: leegVoor, fout: f)
      do {
        let a = try await AltijdKluis.antwoord(route: plek, systeem: "s", vraag: vraag, kluis: kluis ? lijn : nil, eigen: eigen ? lijn : nil, server: nil)
        return (a, t.modellen, nil)
      } catch { return (nil, t.modellen, error) }
    }
    var c = await chat(.meloKluis(model: ds), "Wat is de hoofdstad van Frankrijk?")
    kijk(c.0 == "ok:\(ds)" && c.1 == [ds], "chat kort: DeepSeek")
    c = await chat(.meloKluis(model: ds), "Wat is de hoofdstad van Frankrijk?", leegVoor: gpt)
    kijk(c.0 == "ok:\(ds)" && c.1 == [ds], "chat: GPT-OSS wordt niet gevraagd → één vraag aan DeepSeek")
    c = await chat(.meloKluis(model: ds), stappenvraag)
    kijk(c.0 == "ok:\(ds)" && c.1 == [ds], "chat moeilijk: DeepSeek")
    c = await chat(.meloKluis(model: ds), stappenvraag, gooit: (kimi, KluisWeigering.kimiOp))
    kijk(c.0 == "ok:\(ds)" && c.1 == [ds], "chat: Kimi wordt niet gevraagd (Kimi op speelt niet)")
    c = await chat(.meloKluis(model: ds), stappenvraag, leegVoor: kimi)
    kijk(c.0 == "ok:\(ds)" && c.1 == [ds], "chat: Kimi wordt niet gevraagd (Kimi leeg speelt niet)")
    c = await chat(.meloKluis(model: ds), String(repeating: "woord ", count: 300))
    kijk(c.0 == "ok:\(ds)" && c.1 == [ds], "chat lang (1.800 tekens) zonder stappen: alleen het standaardmodel")
    c = await chat(.meloKluis(model: gpt), "Wat is 2+2?")
    kijk(c.0 == "ok:\(ds)" && c.1 == [ds], "chat: bewaard model GPT-OSS → toch één vraag aan DeepSeek")
    c = await chat(.toestel, "Wat is 2+2?")
    kijk(c.0 == "ok:\(ds)" && c.1 == [ds], "chat met plek toestel: toch de kluis, DeepSeek")
    c = await chat(.eigenTinfoil(model: kimi), "Wat is 2+2?", kluis: false, eigen: true)
    kijk(c.0 == "ok:\(kimi)" && c.1 == [kimi], "chat eigen Tinfoil: altijd je eigen model, geen routing")
    c = await chat(.meloKluis(model: ds), "Wat is 2+2?", kluis: false)
    kijk(c.0 == nil && (c.2 as? KluisWeigering) == .nietGecontroleerd, "chat zonder kluislijn: fout nietGecontroleerd")
    c = await chat(.meloKluis(model: ds), "Wat is 2+2?", gooit: (ds, KluisWeigering.tegoedOp))
    kijk(c.0 == nil && c.1 == [ds] && (c.2 as? KluisWeigering) == .tegoedOp, "chat: een weigering bij DeepSeek gaat door als fout (geen stille terugval, geen tweede vraag)")
    c = await chat(.meloKluis(model: ds), "Wat is 2+2?", gooit: (gpt, KluisWeigering.kimiOp))
    kijk(c.0 == "ok:\(ds)" && c.1 == [ds], "chat: GPT-OSS wordt nooit gevraagd, ook niet als hij zou weigeren")

    print(fouten == 0 ? "Alles goed." : "\(fouten) fout(en).")
    exit(fouten == 0 ? 0 : 1)
  }
}
