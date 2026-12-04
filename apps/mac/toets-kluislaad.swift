// Toets punt 5 (2 dec 2026): met Melo Cloud of je eigen AI laadt Melo op de Mac geen MLX-model en warmt niets voor (dat gaf een
// crash in loadWeights). Wie "op deze Mac" koos, houdt voorverwarmen en laden. Aparte toetsschrijver (docs/testen/TOETS-EERST.md),
// alleen vanuit de opdracht. Gebouwd met de echte Chat (toets-lijst.sh), -D TOETS. Laadt nooit een model, geen netwerk, geen
// venster, geen echte gegevens. De keuze in UserDefaults wordt bewaard en teruggezet. Zaad in de uitslag (WILLEKEUR_ZAAD=<zaad>).
// Met -denkplek toestel (TOETS-bouw) toetst hij ook de keuze via het argument.
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func kijk(_ ok: Bool, _ naam: String, _ extra: String = "") {
  if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam) \(extra)") }
}

enum Soort: CaseIterable { case cloud, eigenTinfoil, eigenServer, toestel }

@MainActor func zet(_ s: Soort, model: String = "m", poort: Int = 11434) {
  switch s {
  case .cloud: DenkplekKeuze.huidig = .meloKluis(model: model)
  case .eigenTinfoil: DenkplekKeuze.huidig = .eigenTinfoil(model: model)
  case .eigenServer: DenkplekKeuze.huidig = .eigenServer(adres: URL(string: "http://127.0.0.1:\(poort)")!, model: model)
  case .toestel: DenkplekKeuze.huidig = .toestel
  }
}
@MainActor func leestTerug(_ s: Soort) -> Bool {
  switch (s, DenkplekKeuze.huidig) {
  case (.cloud, .meloKluis), (.eigenTinfoil, .eigenTinfoil), (.eigenServer, .eigenServer), (.toestel, .toestel): true
  default: false
  }
}

// MARK: - Broncontrole (eigen kleine lezer; geen code van de app)

/// De body van `func naam(` tot de bijbehorende sluitaccolade.
func body(van functie: String, in bron: String) -> String? {
  guard let r = bron.range(of: "func \(functie)(") , let open = bron[r.upperBound...].firstIndex(of: "{") else { return nil }
  var diepte = 0, i = open
  while i < bron.endIndex {
    if bron[i] == "{" { diepte += 1 } else if bron[i] == "}" { diepte -= 1; if diepte == 0 { return String(bron[bron.index(after: open)..<i]) } }
    i = bron.index(after: i)
  }
  return nil
}
/// Zonder commentaar na `//` (zodat een opmerking "magLokaalLaden" niet meetelt).
func zonderCommentaar(_ t: String) -> String {
  t.split(separator: "\n", omittingEmptySubsequences: false).map { r -> String in
    if let k = r.range(of: "//") { return String(r[..<k.lowerBound]) }; return String(r)
  }.joined(separator: "\n")
}
/// Staat er vóór `doel` een poort op Chat.magLokaalLaden die het doel tegenhoudt als hij onwaar is?
/// Goed: `guard Chat.magLokaalLaden … else { return }`, `if !Chat.magLokaalLaden { return }`, of `doel` binnen `if Chat.magLokaalLaden {`.
func bewaakt(_ code: String, doel: String) -> Bool {
  let c = zonderCommentaar(code)
  guard let d = c.range(of: doel) else { return false }
  let voor = String(c[..<d.lowerBound])
  let naam = #"(Chat|Self)\.magLokaalLaden"#
  // guard … else { return } vóór het doel
  if voor.range(of: #"guard\s+"# + naam + #"[^{]*else\s*\{\s*return"#, options: .regularExpression) != nil { return true }
  if voor.range(of: #"if\s+!\s*"# + naam + #"\s*\{\s*return"#, options: .regularExpression) != nil { return true }
  // Binnen een open `if Chat.magLokaalLaden {` (zonder !): zoek de accolades die nog openstaan vóór het doel.
  var open: [String.Index] = []
  var i = voor.startIndex
  while i < voor.endIndex {
    if voor[i] == "{" { open.append(i) } else if voor[i] == "}" { _ = open.popLast() }
    i = voor.index(after: i)
  }
  for o in open {
    let regelBegin = voor[..<o].lastIndex(of: "\n").map { voor.index(after: $0) } ?? voor.startIndex
    let kop = String(voor[regelBegin..<o])
    if kop.range(of: #"if\s+"# + naam + #"\s*$"#, options: .regularExpression) != nil { return true }
    if kop.range(of: #"if\s+"# + naam + #"\s*(&&|,)"#, options: .regularExpression) != nil { return true }
  }
  // Op dezelfde regel: `if Chat.magLokaalLaden { Gemma… }`
  let regel = voor.split(separator: "\n", omittingEmptySubsequences: false).last.map(String.init) ?? ""
  return regel.range(of: #"if\s+"# + naam + #"\s*\{"#, options: .regularExpression) != nil
}

@main struct ToetsKluislaad {
  @MainActor static func main() async {
    let d = UserDefaults.standard
    let oud = [DenkplekKeuze.sleutel, DenkplekKeuze.modelSleutel, DenkplekKeuze.serverSleutel].map { ($0, d.object(forKey: $0)) }
    func herstel() { for (k, v) in oud { if let v { d.set(v, forKey: k) } else { d.removeObject(forKey: k) } }; AltijdKluis.toets = false }
    let viaArgument = CommandLine.arguments.contains("-denkplek")

    print("Eerst de lezer zelf (verzonnen stukjes code)")
    kijk(!bewaakt("{ if !busy { session.prewarm() } }", doel: "session.prewarm()"), "zonder poort: niet bewaakt")
    kijk(bewaakt("{ guard Chat.magLokaalLaden else { return }\n if !busy { session.prewarm() } }", doel: "session.prewarm()"), "guard: bewaakt")
    kijk(bewaakt("{ if !Chat.magLokaalLaden { return }\n session.prewarm() }", doel: "session.prewarm()"), "if ! … return: bewaakt")
    kijk(bewaakt("if Chat.magLokaalLaden {\n  Gemma.gedeeld.start()\n}", doel: "Gemma.gedeeld.start()"), "binnen if: bewaakt")
    kijk(!bewaakt("if !Chat.magLokaalLaden {\n  Gemma.gedeeld.start()\n}", doel: "Gemma.gedeeld.start()"), "binnen if ! (omgekeerd): niet bewaakt")
    kijk(!bewaakt("if Chat.magLokaalLaden { x() }\nGemma.gedeeld.start()", doel: "Gemma.gedeeld.start()"), "if al dicht vóór het doel: niet bewaakt")
    kijk(!bewaakt("// guard Chat.magLokaalLaden else { return }\nsession.prewarm()", doel: "session.prewarm()"), "alleen in commentaar: niet bewaakt")

    print("\nBroncontrole Melo.swift: voorverwarm()")
    let melo = (try? String(contentsOfFile: "Melo.swift", encoding: .utf8)) ?? ""
    kijk(!melo.isEmpty, "Melo.swift gelezen")
    let vv = body(van: "voorverwarm", in: melo) ?? ""
    kijk(vv.contains("session.prewarm()"), "voorverwarm() roept nog steeds session.prewarm() aan (voor wie op deze Mac koos)")
    kijk(bewaakt(vv, doel: "session.prewarm()"), "voorverwarm(): poort op Chat.magLokaalLaden vóór session.prewarm()")
    if vv.contains("Task.detached") { kijk(bewaakt(vv, doel: "Task.detached"), "voorverwarm(): ook de herkenner (Task.detached) achter de poort") }
    kijk(zonderCommentaar(melo).range(of: #"nonisolated\s+static\s+(var|let)\s+magLokaalLaden"#, options: .regularExpression) != nil,
         "Chat.magLokaalLaden is nonisolated en statisch")

    print("\nBroncontrole App.swift: de opstartregel van Gemma")
    let app = (try? String(contentsOfFile: "App.swift", encoding: .utf8)) ?? ""
    kijk(!app.isEmpty, "App.swift gelezen")
    for doel in ["Gemma.gedeeld.start()", "Gemma.wiskunde.start()", "Gemma.herkenner.start()", "Gemma.wacht.start()"] {
      kijk(app.contains(doel), "\(doel) staat er nog (wie op deze Mac koos, laadt nog)")
      kijk(bewaakt(app, doel: doel), "\(doel) alleen als Chat.magLokaalLaden")
    }

    print("\nGedrag van Chat.magLokaalLaden")
    if viaArgument {
      // -denkplek toestel: wat er ook in UserDefaults staat, het argument wint (TOETS-bouw).
      AltijdKluis.toets = true
      d.set("kluis", forKey: DenkplekKeuze.sleutel)
      kijk(Chat.magLokaalLaden, "-denkplek toestel, toets aan: magLokaalLaden waar")
      herstel()
      print("\nkluislaad (argument): \(goed) goed, \(fout) fout")
      exit(fout == 0 ? 0 : 1)
    }
    AltijdKluis.toets = true
    zet(.cloud); kijk(leestTerug(.cloud) && !Chat.magLokaalLaden, "Melo Cloud: niet lokaal laden")
    zet(.eigenTinfoil); kijk(leestTerug(.eigenTinfoil) && !Chat.magLokaalLaden, "eigen Tinfoil-sleutel: niet lokaal laden")
    zet(.eigenServer, model: "llama-proef"); kijk(leestTerug(.eigenServer) && !Chat.magLokaalLaden, "eigen server: niet lokaal laden")
    zet(.toestel); kijk(leestTerug(.toestel) && Chat.magLokaalLaden, "op deze Mac gekozen: wel lokaal laden")
    AltijdKluis.toets = false
    zet(.cloud); kijk(Chat.magLokaalLaden, "toets uit (losse toets): wel lokaal laden, zoals vroeger")
    // Randgevallen
    AltijdKluis.toets = true
    for k in [DenkplekKeuze.sleutel, DenkplekKeuze.modelSleutel, DenkplekKeuze.serverSleutel] { d.removeObject(forKey: k) }
    kijk(!Chat.magLokaalLaden, "niets bewaard (standaard Melo Cloud): niet lokaal laden")
    d.set("", forKey: DenkplekKeuze.sleutel)
    kijk(!Chat.magLokaalLaden, "lege keuze bewaard: niet lokaal laden (nooit minder privé)")
    d.set("TOESTEL", forKey: DenkplekKeuze.sleutel)
    kijk(!Chat.magLokaalLaden, "\"TOESTEL\" in hoofdletters is geen geldige keuze: niet lokaal laden")
    zet(.toestel); let a = Chat.magLokaalLaden; zet(.cloud); let b = Chat.magLokaalLaden; zet(.toestel); let c = Chat.magLokaalLaden
    kijk(a && !b && c, "toestel → Cloud → toestel: telkens opnieuw berekend")
    kijk(Chat.magLokaalLaden == !AltijdKluis.aan, "magLokaalLaden == !AltijdKluis.aan")

    print("\nEigenschap met willekeurige invoer")
    var w = Willekeur()
    w.eigenschap("magLokaalLaden alleen bij 'op deze Mac' of met de schakelaar uit") { g in
      let s = g.kies(Soort.allCases), t = g.ja(0.75)
      let model = g.tekst("abcdefghijklmnopqrstuvwxyz0123456789-.", 1...40)
      AltijdKluis.toets = t
      zet(s, model: model, poort: g.geheel(1...65535))
      guard leestTerug(s) else { return "opzet: \(s) niet teruggelezen (model \(model))" }
      let moet = !t || s == .toestel   // mijn eigen regel uit de opdracht
      return Chat.magLokaalLaden == moet ? nil : "\(s), toets \(t), model \(model): magLokaalLaden \(Chat.magLokaalLaden), verwacht \(moet)"
    }
    let wf = w.klaar("kluislaad-willekeur")
    herstel()
    print("\nkluislaad: \(goed) goed, \(fout) fout")
    exit(fout == 0 && wf == 0 ? 0 : 1)
  }
}
