// Toets Kluisvragen (30 nov 2026): wanneer de app eerst zoekt voor de kluis (AltijdKluis.vraagtBenchmark en vraagtWeb).
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md), zonder de app-code aan te passen. Mac en iPhone delen deze toets:
// toets-kluisvragen.sh knipt de twee echte functies uit AltijdKluis.swift (Mac) of App/AltijdKluis.swift (iPhone).
// Sinds 30 nov op hele woorden: vraagtBenchmark = benchmark(s), of een vergelijkwoord + een AI-naam + je/jij/jou/you/melo;
// vraagtWeb = alleen een duidelijke zoek- of nieuwsvraag. Grensgevallen staan vast met hun HUIDIGE uitkomst (⚠).
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
nonisolated(unsafe) var grens: [String] = []
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }
func g(_ f: (String) -> Bool, _ fn: String, _ v: String, _ nu: Bool, _ waarom: String) {
  let echt = f(v); check(echt == nu, "grensgeval \(fn)(\"\(v)\") veranderd: gaf \(echt), vastgelegd \(nu)"); grens.append("\(fn)(\"\(v)\") = \(echt): \(waarom)")
}

@main struct Toets {
  static func main() {
    let bench: [(String, Bool)] = [
      ("hoe goed ben je vergeleken met claude", true), ("Hoe goed ben je vergeleken met ChatGPT?", true), ("benchmarks", true),
      ("Benchmark", true), ("wat zijn je benchmark-scores", true), ("ben je beter dan gemini", true), ("are you better than GPT-5?", true),
      ("how do you compare to claude", true), ("compared to llama, how fast are you", true), ("is chatgpt slimmer dan jij?", true),
      ("is Melo better than ChatGPT", true), ("ben jij smarter dan deepseek", true), ("vergelijk jou eens met mistral", true),
      // niet
      ("wat is het nieuws vandaag", false), ("zoek op wie won", false), ("ik hou van mijn moeder", false), ("hoe laat is het", false),
      ("", false), ("ik wil een vergelijking van twee hypotheken", false),
      // de vreemde gevallen van de vorige versie: nu false
      ("vergelijk deze twee mails", false), ("is deze laptop beter dan mijn oude model", false),
      ("ik heb de huur vergeleken met vorig jaar, dat is niet fair", false), ("ik voel me beter vandaag", false),
      ("hoe gaat het met je training", false), ("is dit detail beter zo?", false),
    ]
    for (v, ja) in bench { check(AltijdKluis.vraagtBenchmark(v) == ja, "vraagtBenchmark(\"\(v)\") hoort \(ja), gaf \(AltijdKluis.vraagtBenchmark(v))") }

    let web: [(String, Bool)] = [
      ("wat is het nieuws vandaag", true), ("zoek op wie won", true), ("wie won de Tour de France", true), ("what's the latest news", true),
      ("zoek even de openingstijden van de Jumbo", true), ("look up the weather", true), ("search for flights", true),
      ("kun je dit opzoeken", true), ("zoek het op", true), ("wat staat er op internet over Melo", true), ("het laatste nieuws over Ajax", true),
      ("wat is de uitslag van PSV - Ajax", true), ("who won the election", true), ("ZOEK OP de hoofdstad van Peru", true),
      // niet
      ("ik hou van mijn moeder", false), ("hoe goed ben je vergeleken met claude", false), ("benchmarks", false), ("hoe laat is het", false),
      ("schrijf een gedicht over de zee", false), ("", false),
      // de vreemde gevallen van de vorige versie: nu false
      ("ik heb recent mijn moeder verloren", false), ("ik voel me down, vind jij dat ik online ben", false), ("ik speel graag google-spelletjes", false),
      ("mijn nieuwste schoenen knellen", false), ("wat is de laatste keer dat ik je iets vroeg", false), ("onlinebankieren lukt niet", false),
      ("the current is strong", false),
      // 3 dec (tester: recente ontwikkelingen niet nagekeken): actuele onderwerpen en jaartallen vanaf 2025 zoeken wel.
      ("what are the latest developments in AI regulation", true), ("wat zijn de ontwikkelingen rond de formatie", true),
      ("wie werd kampioen in 2026", true), ("stand van zaken oorlog Oekraïne", true), ("neueste Entwicklungen bei Apple", true),
      // maar niet bij je eigen spullen of zonder actueel woord
      ("wat is mijn laatste mail van 2026", false), ("vat mijn nieuws notities samen", false),
      ("hoe werkt fotosynthese", false), ("1995 was een goed jaar", false),
      // 3 dec ("Oké en actueel?"): ook een kort vervolg over iets actueels zoekt.
      ("Oké en actueel?", true), ("wat speelt er momenteel in Den Haag", true), ("what's happening right now in Gaza", true),
      ("is dit nog up to date?", true), ("ik ben momenteel moe", false), ("ik ben op dit moment druk", false),
    ]
    for (v, ja) in web { check(AltijdKluis.vraagtWeb(v) == ja, "vraagtWeb(\"\(v)\") hoort \(ja), gaf \(AltijdKluis.vraagtWeb(v))") }
    // Het antwoord zegt dat het niets actueels kon nagaan: dan alsnog zoeken (3 dec).
    for (a, ja) in [("Dat kan ik niet verifiëren: ik heb in deze vraag geen live nieuwsfeed of zoekresultaten.", true),
                    ("I can't verify that without current data.", true), ("Ich kann das nicht überprüfen.", true),
                    ("Ik heb geen actuele informatie over de stand.", true),
                    ("De hoofdstad van Peru is Lima.", false), ("Ik kan je helpen met een plan.", false), ("", false)] {
      check(AltijdKluis.zegtGeenLiveInfo(a) == ja, "zegtGeenLiveInfo(\"\(a)\") hoort \(ja)")
    }

    // Grensgevallen: zo werkt het nu.
    let b = AltijdKluis.vraagtBenchmark, w = AltijdKluis.vraagtWeb
    g(b, "vraagtBenchmark", "kun je jezelf vergelijken met chatgpt", false, "'vergelijken' (het werkwoord) en 'jezelf' staan niet in de woordenlijsten; alleen vergelijk/vergeleken/vergelijking en je/jij/jou")
    g(b, "vraagtBenchmark", "is claude beter dan chatgpt?", false, "twee andere modellen vergelijken zonder je/jij: geen benchmark-zoektocht")
    g(b, "vraagtBenchmark", "how good are you vs claude", false, "'vs' is geen vergelijkwoord")
    g(b, "vraagtBenchmark", "welk ai-model is beter voor mijn huiswerk, wat denk je", true, "'beter' + 'ai' + 'je' (ook als 'je' bij 'wat denk je' hoort)")
    g(b, "vraagtBenchmark", "ik voel me beter, dank je, ai is fijn", true, "'beter' + 'ai' + 'je' in een gewone zin")
    g(w, "vraagtWeb", "ik zoek op mijn kamer naar mijn sleutels", true, "'zoek op ' als gewone zin")
    g(w, "vraagtWeb", "ik zat de hele dag op internet en voel me rot", true, "'op internet' in een persoonlijk verhaal")
    g(w, "vraagtWeb", "wat is het nieuws in jouw leven", true, "'wat is het nieuws' als gewone vraag")
    g(w, "vraagtWeb", "google even wie de premier is", false, "'google' als werkwoord telt niet meer")
    g(w, "vraagtWeb", "wie is nu de premier", false, "een feit van nu zonder zoekwoord: geen zoektocht")
    g(w, "vraagtWeb", "wat is het weer morgen", false, "weer telt niet als zoekvraag")
    g(w, "vraagtWeb", "wer hat gewonnen", false, "Duits kent vraagtWeb niet")

    if !grens.isEmpty { print("\n⚠ grensgevallen (vastgelegd zoals het nu werkt):"); for x in grens { print("  - \(x)") } }
    print("\nKluisvragen: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
