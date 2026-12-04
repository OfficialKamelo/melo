// Toets Uitleg (30 nov 2026): visuele antwoorden bij huiswerk en leervragen (Uitleg.swift).
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md), zonder de app-code aan te passen.
// - isLeervraag: huiswerk in nl/en/de = true; taken voor de assistent (ook met een leerwoord erin) en kletsvragen = false.
// - Grensgevallen die nu vreemd uitvallen staan vast met hun HUIDIGE uitkomst en worden apart gemeld (⚠). Verandert de code,
//   dan valt zo'n toets om en zie je dat het gedrag veranderd is.
// - lees: elk onderdeel met zijn grenzen, labels in nl/en/de, **vet**, opsommingstekens, "STAP 2:", hoofdletters door elkaar; nil-gevallen.
// - Willekeurige invoer (vast zaad, ZAAD=… voor een ander): willekeurige teksten en gemuteerde goede antwoorden; een crash breekt de toets af.
// - instructies(taal:) bevat elk label en de taalnaam.
// Compileren: toets-uitleg.sh (Uitleg.swift + Interactief.swift + een stub voor L).
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
nonisolated(unsafe) var grens: [String] = []
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }
/// Een grensgeval: legt de huidige uitkomst vast (telt als goed zolang die gelijk blijft) en meldt het.
func grensgeval(_ vraag: String, _ nu: Bool, _ waarom: String) {
  let echt = Uitleg.isLeervraag(vraag)
  check(echt == nu, "grensgeval veranderd: \"\(vraag)\" gaf \(echt), vastgelegd \(nu)")
  grens.append("isLeervraag(\"\(vraag)\") = \(echt): \(waarom)")
}
func grensLees(_ ok: Bool, _ wat: String) {
  check(ok, "grensgeval lees veranderd: \(wat)")
  grens.append("lees: \(wat)")
}

/// SplitMix64: vaste reeks per zaad, zodat een fout altijd terugkomt.
struct Zaadreeks { var s: UInt64
  mutating func volgende() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
  mutating func tot(_ n: Int) -> Int { n <= 0 ? 0 : Int(volgende() % UInt64(n)) }
  mutating func kies<T>(_ a: [T]) -> T { a[tot(a.count)] }
  mutating func kans(_ p: Int) -> Bool { tot(100) < p }
}

// MARK: isLeervraag

func isLeervraagToetsen() {
  // Eisen uit de opdracht van de maker (30 nov): huiswerk in nl/en/de = true.
  let ja = [
    // nl
    "Hoe reken ik breuken uit?", "Ik snap breuken niet", "Leg uit hoe fotosynthese werkt",
    "Kun je de grammatica van de voltooide tijd uitleggen?", "Hoe bereken ik de oppervlakte van een cirkel?", "3x + 5 = 20",
    "Los op: 2x - 4 = 10", "Ik moet mijn huiswerk voor wiskunde maken", "Help met mijn opdracht over de Romeinen",
    "Wat is het verschil tussen een virus en een bacterie?", "Hoe komt het dat de zee zout is?", "Vervoeg het werkwoord lopen",
    "Ik heb morgen een proefwerk geschiedenis", "Hoe werkt een vulkaan?", "Hoe bereken ik 15 procent van 80?",
    "Ontleed deze zin: de hond blaft", "LEG UIT WAT EEN BREUK IS", "Wat is 7 × 8 = ?", "12 / 4 = ?", "Ik snap het niet, breuken",
    "Kun je mij scheikunde uitleggen, ik begrijp ik niet hoe atomen werken", "Help met mijn boekverslag", "Mijn werkstuk over bijen",
    "Leg uit hoe een tabel werkt in wiskunde", "Leg uit wat het Marshallplan was", "Leg uit hoe het bestuur van Nederland werkt",
    "Leg uit waar het boek over gaat voor mijn boekverslag", "Leg uit hoe een app werkt", "Zet in volgorde: 1/2, 1/3, 1/4 (breuken)",
    "Wat is x als x = 4 + 3?",
    // en
    "Can you help me with my homework?", "Explain photosynthesis to me", "How do I solve 3x + 5 = 20?",
    "Solve this equation for x", "I don't understand fractions", "I don’t understand fractions",
    "Calculate the area of a triangle with base 4 and height 3", "I have a math quiz tomorrow", "Calculate 20 percent of 50",
    "Explain the grammar of the past tense", "help with my physics assignment", "Explain the book Animal Farm for my homework",
    "What is a label in biology? Explain", "Explain the school schedule of ancient Rome",
    // de
    "Kannst du mir bei der Hausaufgabe helfen?", "Kannst du mir bei den Hausaufgaben helfen?", "Erklär mir die Photosynthese",
    "Berechne 15 Prozent von 200", "Ich verstehe Brüche nicht, wie geht ein Bruch?", "Löse die Gleichung 2x + 3 = 11", "Hilfe bei Mathe bitte",
  ]
  for v in ja { check(Uitleg.isLeervraag(v), "leervraag hoort true: \"\(v)\"") }
  // Procenten staan in de opdracht van Robin; na het weghalen van "procent" (30 nov) vallen deze om. Blijven eisen.
  for v in ["Wat is 15 procent van 80?", "What is 20 percent of 50?", "Was sind 15 Prozent von 80?"] { check(Uitleg.isLeervraag(v), "procentenvraag hoort true: \"\(v)\"") }

  // Sommen zonder "=" (vraagSom, 30 nov): eisen.
  for v in ["Wat is 15% van 80?", "Hoeveel is 7 x 8?", "Hoeveel is 2+2?", "Wat is 7 keer 8?", "Hoeveel is 10 min 3?", "Wat is 12 / 4?",
            "Hoeveel is 3,5 maal 2?", "What is 20% of 50?", "How much is 12 times 3?", "What is 2.5 + 1.5?", "what is 9 minus 4",
            "Was ist 7 x 8?", "Wieviel ist 3+4?", "Was ist 15 % von 80?", "HOEVEEL IS 6 × 7"] {
    check(Uitleg.isLeervraag(v), "som zonder = hoort true: \"\(v)\"")
  }
  for v in ["Ik ga 10-12 weg", "Ik ben 10-12 weg", "Hoeveel is 3 euro?", "Wat is het 10-daagse weer?", "Er is 20% korting van 50 euro",
            "Je hebt 15 % van je tegoed gebruikt", "Wat is 7?", "Bel 112 als het misgaat", "Aanbieding: 2 + 1 gratis, wat is 2+1?"] {
    check(!Uitleg.isLeervraag(v), "geen som hoort false: \"\(v)\"")
  }

  // Taken voor de assistent = false, ook met een leerwoord erin.
  let taak = [
    "Zet een afspraak in mijn agenda morgen om 3 uur", "Stuur een mail naar de juf", "Herinner me eraan om 8 uur",
    "Reserveer een tafel bij de Italiaan", "Stuur een WhatsApp naar mama", "Zet mijn huiswerk in de agenda",
    "Stuur mijn opdracht naar de docent", "Herinner me aan mijn toets wiskunde vrijdag", "Zet de proefwerkweek in mijn agenda",
    "Mail de leraar dat ik mijn huiswerk af heb", "Stuur via WhatsApp de uitleg van breuken naar Sam",
    "Zet een herinnering voor mijn proefwerk", "Remind me to do my homework at 7", "Send my essay assignment to the teacher",
    "Schedule my math exam study session", "Add my exam to my calendar", "Book a table for 4 tonight", "Reserveer een studieruimte op school",
    "Boek een bijles wiskunde", "Bel de school over mijn toets", "Mail me de uitleg van breuken", "Er is 20 procent korting bij de AH",
    "Aanbieding: 3 halen 2 betalen = 1 gratis",
  ]
  for v in taak { check(!Uitleg.isLeervraag(v), "taak hoort false: \"\(v)\"") }

  let klets = ["Hoe gaat het?", "Wat is het weer morgen?", "Hoi Melo", "Wie heeft er gewonnen gisteren?", "Hello how are you",
               "Wie geht's?", "Wat zullen we eten vanavond?", "Goedemorgen", "", "   ", "?", "3+4", "x=1",
               "Bedankt voor alles en tot morgen", "Hoe laat gaat de school dicht vandaag?", "Ik snap het, dankjewel",
               "Give me an example of a quick dinner", "How does the weather look tomorrow?", "Is er een inbreuk op mijn privacy?",
               "Wie won de Tour de France in 1999? Geschiedenis is leuk", "wifi-wachtwoord=abc123 next", "Open https://site.nl/pagina?id=5"]
  for v in klets { check(!Uitleg.isLeervraag(v), "klets hoort false: \"\(v)\"") }

  // Grensgevallen die nu nog vreemd uitvallen: vastgelegd zoals het nu is.
  grensgeval("Welke toets op het toetsenbord is de enter?", true, "\"toets\" als heel woord (toetsenbord-toets) telt als leervraag")
  grensgeval("Leg uit hoe e-mail werkt voor mijn opdracht", false, "\"e-mail\" blokkeert een leervraag over e-mail")
  grensgeval("Explain how email works for my assignment", false, "\"email\" blokkeert een leervraag over e-mail")
  grensgeval("How does gravity work?", false, "\"how does\" is weg: een Engelse uitlegvraag zonder leerwoord valt af")
  grensgeval("Waarom is de lucht blauw?", false, "een waarom-vraag zonder leerwoord valt af")
  grensgeval("Wie viel ist 7 mal 8?", false, "vraagSom kent \"wie viel\" (los) en \"mal\" niet, alleen \"wieviel\" en x/×/*")
  grensgeval("Was ist 7 mal 8?", false, "vraagSom kent \"mal\" niet als rekenwoord")
  grensgeval("Wat is 06-12345678 voor een nummer?", true, "vraagSom: een telefoonnummer na \"wat is\" telt als som (06 - 12345678)")
  grensgeval("Wat is 2025-2026 voor een schooljaar?", true, "vraagSom: een jaartal-bereik na \"wat is\" telt als som")
  grensgeval("Ik heb 50% van 80 euro gespaard", true, "vraagSom: \"% van <getal>\" telt ook zonder vraag")
  grensgeval("3x+5=20", false, "korter dan 8 tekens: een korte som valt af")
  grensgeval("Explain", false, "korter dan 8 tekens")
  grensgeval("Plan mijn huiswerk voor deze week", true, "\"plan\" staat niet meer in nietLeren: een plantaak wordt een leervraag")
  grensgeval("Schedule a study session for my math exam", true, "alleen \"schedule my\" blokkeert, \"schedule a\" niet")
  grensgeval("Book me a tutor for maths", true, "\"book me\" blokkeert niet (wel \"boek me\" en \"book a\")")
  grensgeval("Zet mijn toets vrijdag erin", true, "\"zet in\" is weg: een zet-taak zonder agendawoord wordt een leervraag")
  grensgeval("App me de uitleg van breuken", false, "\"app me\" blokkeert, goed; maar \"App mijn huiswerk naar Sam\" niet:")
  grensgeval("App mijn huiswerk naar Sam", true, "\"app mijn\" is geen taakwoord")
  grensgeval("Text Sam my homework answers", true, "\"text\" (sms) is geen taakwoord")
  grensgeval("Ik heb een som gemaakt in Excel", true, "\"som\" als heel woord telt altijd")
  grensgeval("Bel me als je klaar bent met de uitleg", false, "\"bel\" blokkeert, terecht")
  grensgeval("Kijk op site.nl/a?b=1+2", true, "een link zonder :// en zonder ?id= telt als som (b=1+2)")
  grensgeval("Mijn code is A-7=ok", true, "een code met letter-cijfer-= telt als som")
  grensgeval("Ik ga 10-12 = weg", true, "een tijdvak met = telt als som")
  grensgeval("Was ist 3 + 4 = ?", true, "rekenregel werkt, ook in het Duits zonder leerwoord")
}

// MARK: lees

let goedAntwoord = """
KERN: Een breuk is een deel van een geheel.
STAP: Kijk naar het getal onder de streep: in hoeveel stukken is het geheel verdeeld.
STAP: Kijk naar het getal boven de streep: hoeveel stukken heb je.
STAP: Deel boven door onder om het als kommagetal te schrijven.
SCHEMA: geheel -> in stukken delen → stukken tellen -> breuk
VOORBEELD: Een pizza in 8 stukken, jij eet er 3.
VOORBEELD: Dat is 3/8 van de pizza.
3 gedeeld door 8 is 0,375.
TABEL: breuk | kommagetal
TABEL: 1/2 | 0,5
TABEL: 1/4 | 0,25 | extra
ZELF: Hoeveel is 2/8 als kommagetal?
ANTWOORD: 0,25
"""

func leesToetsen() {
  guard let d = Uitleg.lees(goedAntwoord) else { check(false, "goed antwoord gaf nil"); return }
  check(d.kern == "Een breuk is een deel van een geheel.", "kern")
  check(d.stappen.count == 3, "drie stappen (\(d.stappen.count))")
  check(d.stappen.first?.hasPrefix("Kijk naar het getal onder") == true, "eerste stap")
  check(d.schema == ["geheel", "in stukken delen", "stukken tellen", "breuk"], "schema split op -> en → (\(d.schema))")
  check(d.voorbeeld == ["Een pizza in 8 stukken, jij eet er 3.", "Dat is 3/8 van de pizza.", "3 gedeeld door 8 is 0,375."],
        "voorbeeld met doorlopende regel zonder label (\(d.voorbeeld))")
  check(d.tabel.count == 3, "drie tabelrijen")
  check(Set(d.tabel.map(\.count)) == [3], "rijen even breed (\(d.tabel.map(\.count)))")
  check(d.tabel[0] == ["breuk", "kommagetal", ""], "korte rij aangevuld met lege cel")
  check(d.zelf == "Hoeveel is 2/8 als kommagetal?" && d.antwoord == "0,25", "zelf + antwoord")
  let tekst = Uitleg.leesbaar(d)
  check(tekst.contains(d.kern) && d.stappen.allSatisfy { tekst.contains($0) }, "leesbaar bevat kern en stappen")
  check(tekst.contains("1. Kijk") && tekst.contains("3. Deel"), "leesbaar nummert stappen")
  check(tekst.contains("geheel → in stukken delen"), "leesbaar schema met →")
  check(tekst.contains("1/2 | 0,5"), "leesbaar tabel")
  check(tekst.contains(d.zelf) && tekst.contains(d.antwoord), "leesbaar zelf + antwoord")

  // Labels in en/de, vet, opsommingstekens, genummerde stappen, hoofdletters door elkaar.
  let en = "**Core:** Plants make food from light.\n- **Step 1:** Leaves catch sunlight.\n* Step 2: They take in water and CO2.\n• STEP 3: They make sugar.\nDiagram: light → leaf → sugar\nExample: a plant on a windowsill grows\nTable: in | out\nTable: CO2 | O2\nTry it: What do plants give off?\nAnswer: Oxygen"
  if let e = Uitleg.lees(en) {
    check(e.kern == "Plants make food from light." && e.stappen.count == 3, "Engels: kern + 3 stappen (\(e.stappen))")
    check(e.stappen[0] == "Leaves catch sunlight.", "Engels: vet en '-' weg")
    check(e.schema == ["light", "leaf", "sugar"] && e.voorbeeld.count == 1 && e.tabel.count == 2, "Engels: schema/voorbeeld/tabel")
    check(e.zelf == "What do plants give off?" && e.antwoord == "Oxygen", "Engels: try it + answer")
  } else { check(false, "Engels antwoord gaf nil") }

  let de = "## Kurz: Ein Bruch ist ein Teil.\nSchritt: Nenner anschauen.\nSCHRITT 2: Zähler anschauen.\nBeispiel: 3/8 Pizza\nTabelle: Bruch | Dezimal\nSelbst: Was ist 1/2?\nLösung: 0,5"
  if let g = Uitleg.lees(de) {
    check(g.kern == "Ein Bruch ist ein Teil." && g.stappen == ["Nenner anschauen.", "Zähler anschauen."], "Duits: kern + stappen")
    check(g.zelf == "Was ist 1/2?" && g.antwoord == "0,5", "Duits: Selbst + Lösung")
    check(g.tabel.count == 1 && g.voorbeeld == ["3/8 Pizza"], "Duits: tabel + beispiel")
  } else { check(false, "Duits antwoord gaf nil") }

  let mix = "kErN: x is 5\nsTaP: trek 5 af\nStap 2: deel door 3\n> stap: klaar\nVoorbeeld：3x + 5 = 20"
  if let m = Uitleg.lees(mix) {
    check(m.kern == "x is 5" && m.stappen.count == 3, "hoofdletters door elkaar en '>' (\(m.stappen))")
    check(m.voorbeeld == ["3x + 5 = 20"], "dubbele punt in volle breedte (：)")
  } else { check(false, "gemengde hoofdletters gaf nil") }

  // Stap die doorloopt op de volgende regel.
  if let s = Uitleg.lees("KERN: k\nSTAP: eerste\nloopt door\nSTAP: tweede") {
    check(s.stappen == ["eerste loopt door", "tweede"], "doorlopende stap (\(s.stappen))")
  } else { check(false, "doorlopende stap gaf nil") }

  // Grenzen: stappen max 8, voorbeeld max 12, tabel max 10 rijen en 5 kolommen, schema max 6.
  var groot = "KERN: veel\n"
  for i in 1...15 { groot += "STAP: stap \(i)\n" }
  groot += "SCHEMA: " + (1...9).map { "d\($0)" }.joined(separator: " -> ") + "\n"
  for i in 1...20 { groot += "VOORBEELD: regel \(i)\n" }
  for i in 1...15 { groot += "TABEL: " + (1...8).map { "c\(i)-\($0)" }.joined(separator: " | ") + "\n" }
  if let g = Uitleg.lees(groot) {
    check(g.stappen.count == 8, "max 8 stappen (\(g.stappen.count))")
    check(g.schema.count == 6, "max 6 schemadelen (\(g.schema.count))")
    check(g.voorbeeld.count == 12, "max 12 voorbeeldregels (\(g.voorbeeld.count))")
    check(g.tabel.count == 10 && g.tabel.allSatisfy { $0.count == 5 }, "tabel max 10×5")
  } else { check(false, "groot antwoord gaf nil") }

  // Zelf leeg als antwoord ontbreekt.
  if let z = Uitleg.lees("KERN: k\nSTAP: a\nSTAP: b\nZELF: probeer dit") { check(z.zelf.isEmpty && z.antwoord.isEmpty, "zelf leeg zonder antwoord") }
  else { check(false, "zonder antwoord gaf nil") }
  // Schema met één deel telt niet; tabelrij met één cel telt niet.
  if let z = Uitleg.lees("KERN: k\nSTAP: a\nSTAP: b\nSCHEMA: alleen\nTABEL: eencel") { check(z.schema.isEmpty && z.tabel.isEmpty, "schema/tabel te klein = leeg") }

  // nil-gevallen.
  let nils: [(String, String)] = [
    ("", "leeg"), ("   \n\n", "alleen wit"),
    ("STAP: a\nKERN: k\nSTAP: b", "KERN niet op de eerste regel"),
    ("Hier is de uitleg.\nKERN: k\nSTAP: a\nSTAP: b", "inleiding voor KERN"),
    ("KERN: k\nSTAP: alleen een", "maar één stap"),
    ("KERN: k\nSTAP:\nSTAP: b", "lege stap telt niet"),
    ("KERN:\nSTAP: a\nSTAP: b", "lege kern"),
    ("KERN: k", "geen stappen"),
    ("## Breuken\n\nEen breuk is een deel.\n\n- Stap een\n- Stap twee", "gewone markdown"),
    ("1. Kijk onder de streep\n2. Kijk boven de streep\n3. Deel", "genummerde lijst"),
    ("De kern: een breuk is een deel van een geheel. Stap: kijk onder de streep.", "Kern: midden in een zin"),
    ("Het is morgen 12 graden.", "gewone zin"),
    ("| a | b |\n|---|---|\n| 1 | 2 |", "markdown-tabel"),
  ]
  for (t, n) in nils { check(Uitleg.lees(t) == nil, "nil hoort: \(n)") }

  // Grensgevallen in lees (huidig gedrag vastgelegd).
  if let g = Uitleg.lees("KERN: k\nSTAP: a\nSTAP: b\nVOORBEELD: begin\nStap 1: 3x = 15\nAntwoord: x = 5") {
    grensLees(g.stappen.count == 3 && g.antwoord == "x = 5" && g.voorbeeld == ["begin"],
              "een voorbeeldregel \"Stap 1: …\" of \"Antwoord: …\" wordt een stap/het antwoord in plaats van een voorbeeldregel")
  } else { check(false, "grens voorbeeld-label gaf nil") }
  if let g = Uitleg.lees("KERN: k\nSTAPPEN: a\nSTEPHEN: b") {
    grensLees(g.stappen == ["a", "b"], "elk label dat met STAP/STEP begint (\"STAPPEN:\", \"STEPHEN:\") telt als stap")
  } else { check(false, "grens STAPPEN gaf nil") }
  if let g = Uitleg.lees("KERN: k\nSTAP: a\nSTAP: b\nSCHEMA: a --> b") {
    grensLees(g.schema == ["a -", "b"], "schema \"a --> b\" laat \"a -\" staan")
  }
  if let g = Uitleg.lees("KERN: k\nSTAP: a\nSTAP: b\nSCHEMA: a => b => c") {
    grensLees(g.schema.isEmpty, "schema met => wordt niet gesplitst (leeg)")
  }
  if let g = Uitleg.lees("KERN: k\nSTAP: a\nSTAP: b\nTABEL: a || c") {
    grensLees(g.tabel == [["a", "c"]], "lege cel tussen || valt weg (kolommen schuiven op)")
  }
  if let g = Uitleg.lees("KERN: k\nSTAP: a\nSTAP: b\nANTWOORD: 5") {
    grensLees(g.zelf.isEmpty && g.antwoord == "5", "antwoord zonder zelf blijft staan (leesbaar toont het niet)")
  }
  if let g = Uitleg.lees("KERN: k\nSTAP: a\nSTAP: b\nSCHEMA: x\nSCHEMA: p -> q") {
    grensLees(g.schema == ["p", "q"], "een tweede SCHEMA-regel telt als de eerste te klein was")
  }
  if let g = Uitleg.lees("KERN: k\nSTAP: a\nSTAP: b\nTABEL: x | y\nlosse regel") {
    grensLees(g.voorbeeld.isEmpty && g.stappen == ["a", "b"], "regel zonder label na TABEL/SCHEMA/ZELF valt stil weg")
  }
  if let g = Uitleg.lees("KERN: k\nKERN: tweede\nSTAP: a\nSTAP: b") {
    check(g.kern == "k", "eerste kern wint")
  }
}

// MARK: willekeurige invoer

func voldoet(_ d: Uitleg.Ding, _ bron: String) -> Bool {
  var ok = true
  func eis(_ b: Bool, _ w: String) { if !b { ok = false; print("✗ grens geschonden (\(w)) bij invoer: \(bron.debugDescription.prefix(300))") } }
  eis(!d.kern.isEmpty, "kern leeg")
  eis((2...8).contains(d.stappen.count), "stappen \(d.stappen.count)")
  eis(d.stappen.allSatisfy { !$0.isEmpty }, "lege stap")
  eis(d.schema.isEmpty || (2...6).contains(d.schema.count), "schema \(d.schema.count)")
  eis(d.schema.allSatisfy { !$0.isEmpty && !$0.contains("→") && !$0.contains("->") }, "schemadeel met pijl of leeg")
  eis(d.voorbeeld.count <= 12, "voorbeeld \(d.voorbeeld.count)")
  eis(d.tabel.count <= 10, "tabelrijen \(d.tabel.count)")
  eis(Set(d.tabel.map(\.count)).count <= 1, "rijen niet even breed")
  eis(d.tabel.allSatisfy { (2...5).contains($0.count) }, "kolommen buiten 2...5")
  eis(!d.antwoord.isEmpty || d.zelf.isEmpty, "zelf zonder antwoord")
  let t = Uitleg.leesbaar(d)
  eis(t.contains(d.kern) && d.stappen.allSatisfy { t.contains($0) }, "leesbaar mist kern of stap")
  return ok
}

func willekeurig(zaad: UInt64) {
  var r = Zaadreeks(s: zaad)
  let labels = ["KERN", "STAP", "Stap 2", "SCHEMA", "VOORBEELD", "TABEL", "ZELF", "ANTWOORD", "Core", "Step", "Schritt 3", "Diagram",
                "Example", "Table", "Try it", "Answer", "Kurz", "Beispiel", "Tabelle", "Selbst", "Lösung", "kern", "stappen", "Kern ", "X"]
  let stukjes = ["a", "->", "→", " | ", "|", ":", "：", "**", "- ", "* ", "• ", "# ", "> ", "\n", "\r\n", " ", "\t", "3x + 5 = 20",
                 "breuk", "🙂", "é", "ß", "\u{0}", "\u{200B}", "-->", "||", "=", "1/2", "STAP:", "KERN:", "   ", "\u{2028}", "x"]
  var aantal = 0, gelezen = 0, ok = 0, leer = 0
  // 1. Helemaal willekeurige teksten.
  for _ in 0..<4000 {
    var s = ""
    for _ in 0..<r.tot(40) {
      if r.kans(20) { s += r.kies(labels) + r.kies([":", "：", " :", ""]) } else { s += r.kies(stukjes) }
    }
    aantal += 1
    if Uitleg.isLeervraag(s) { leer += 1 }
    _ = Uitleg.instructies(taal: String(s.prefix(5)))
    if let d = Uitleg.lees(s) { gelezen += 1; if voldoet(d, s) { ok += 1 } }
  }
  // 2. Willekeurige regels met labels (vaak geldig).
  for _ in 0..<4000 {
    var regels = ["\(r.kies(["", "**", "- ", "# "]))\(r.kies(["KERN", "kern", "Core", "Kurz"])):\(r.kies(["**", ""])) \(r.kies(["k", "", "x is 5"]))"]
    for _ in 0..<r.tot(30) {
      let w = (0..<r.tot(8)).map { _ in r.kies(stukjes) }.joined()
      regels.append(r.kans(75) ? "\(r.kies(["", "- ", "* ", "**"]))\(r.kies(labels)):\(r.kans(20) ? "**" : "") \(w)" : w)
    }
    let s = regels.joined(separator: r.kies(["\n", "\r\n", "\n\n"]))
    aantal += 1
    if let d = Uitleg.lees(s) { gelezen += 1; if voldoet(d, s) { ok += 1 } }
  }
  // 3. Gemuteerde goede antwoorden.
  let basis = Array(goedAntwoord)
  for _ in 0..<4000 {
    var t = basis
    for _ in 0..<(1 + r.tot(12)) {
      switch r.tot(5) {
      case 0 where !t.isEmpty: t.remove(at: r.tot(t.count))
      case 1: t.insert(contentsOf: Array(r.kies(stukjes)), at: r.tot(t.count + 1))
      case 2 where !t.isEmpty: let i = r.tot(t.count); t[i] = r.kies(Array("\n:|->→*# aZ0"))
      case 3:  // regels door elkaar
        var rs = String(t).components(separatedBy: "\n"); if rs.count > 1 { rs.swapAt(r.tot(rs.count), r.tot(rs.count)) }; t = Array(rs.joined(separator: "\n"))
      default:  // een regel dubbel
        var rs = String(t).components(separatedBy: "\n"); let i = r.tot(rs.count); for _ in 0..<r.tot(20) { rs.insert(rs[i], at: i) }; t = Array(rs.joined(separator: "\n"))
      }
    }
    let s = String(t)
    aantal += 1
    if let d = Uitleg.lees(s) { gelezen += 1; if voldoet(d, s) { ok += 1 } }
  }
  check(ok == gelezen, "willekeurig: \(gelezen - ok) van \(gelezen) gelezen antwoorden schonden een grens")
  check(gelezen > 2000, "willekeurig: genoeg gelezen antwoorden om iets te zeggen (\(gelezen))")
  print("willekeurig (zaad \(zaad)): \(aantal) teksten, \(gelezen) als kaart gelezen, alle binnen de grenzen: \(ok == gelezen); \(leer) als leervraag gezien")

  // isLeervraag op willekeurige zinnen: nooit crashen, en een taakwoord ervoor maakt het altijd false.
  let woorden = Uitleg.woorden.map { $0.replacingOccurrences(of: "*", with: "en") } + ["de", "het", "een", "ik", "jij", "morgen", "3", "+", "=", "x", "?", "🙂", "ß", "İ"]
  var taakFout = 0
  for _ in 0..<5000 {
    let zin = (0..<r.tot(12)).map { _ in r.kies(woorden) }.joined(separator: " ")
    _ = Uitleg.isLeervraag(zin)
    let taak = r.kies(["stuur ", "herinner me ", "zet in mijn agenda ", "reserveer ", "whatsapp ", "remind me ", "send ", "schedule my "]) + zin
    if Uitleg.isLeervraag(taak) { taakFout += 1; if taakFout < 4 { print("✗ taak als leervraag: \(taak)") } }
  }
  check(taakFout == 0, "willekeurig: taakwoord + leerwoorden blijft false (\(taakFout) fout)")
}

// MARK: instructies

func oefenToetsen() {
  for v in ["Explain the difference between artificial intelligence, machine learning and deep learning. Give practical examples of each.",
            "Wat is het verschil tussen een virus en een bacterie?", "Hoe komt het dat de lucht blauw is?", "Erklär mir die Photosynthese"] {
    check(!Uitleg.wilOefenen(v), "geen oefenvraag bij: \(v)")
  }
  for v in ["Overhoor me over de Franse revolutie", "Ik heb morgen een toets over breuken", "Quiz me on the periodic table",
            "Help me oefenen met werkwoorden", "Ich habe morgen eine Prüfung in Mathe"] {
    check(Uitleg.wilOefenen(v), "wel een oefenvraag bij: \(v)")
  }
}

func instructieToetsen() {
  for (code, naam) in [("nl", "Dutch"), ("en", "English"), ("de", "German"), ("fr", "French")] {
    let t = Uitleg.instructies(taal: code)
    for l in ["KERN:", "STAP:", "SCHEMA:", "VOORBEELD:", "TABEL:"] { check(t.contains(l), "instructies(\(code)) mist \(l)") }
    // 2 dec ("nu maakt ie overal een soort toets van"): een oefenvraag alleen als je wilt oefenen.
    check(!t.contains("ZELF:") && !t.contains("ANTWOORD:"), "instructies(\(code)) zonder oefenen: geen oefenvraag")
    let o = Uitleg.instructies(taal: code, oefenen: true)
    for l in ["ZELF:", "ANTWOORD:"] { check(o.contains(l), "instructies(\(code), oefenen) mist \(l)") }
    check(t.contains(naam), "instructies(\(code)) mist taalnaam \(naam)")
    check(t.contains("->"), "instructies(\(code)) toont de pijl ->")
  }
  // Wat de instructies voorschrijven moet lees ook kunnen lezen: de voorbeeldregels zelf.
  let t = Uitleg.instructies(taal: "nl")
  let regels = t.components(separatedBy: "\n").filter { $0.hasPrefix("KERN:") || $0.hasPrefix("STAP:") }
  check(Uitleg.lees(regels.joined(separator: "\n")) != nil, "de KERN/STAP-regels uit de instructies zijn leesbaar")
}

@main struct Toets {
  static func main() {
    let zaad = UInt64(ProcessInfo.processInfo.environment["ZAAD"] ?? "") ?? 20261130
    isLeervraagToetsen()
    oefenToetsen()
    leesToetsen()
    instructieToetsen()
    willekeurig(zaad: zaad)
    if !grens.isEmpty {
      print("\n⚠ Grensgevallen (vastgelegd zoals ze nu uitvallen, niet als fout geteld):")
      for g in grens { print("  ⚠ \(g)") }
    }
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
