// Toets: oude nacontroles niet over antwoorden van Melo Cloud of je eigen AI (2 dec 2026, punt 1). Aparte toetsschrijver
// (docs/testen/TOETS-EERST.md), alleen vanuit de opdracht. Gebouwd met alle app-bestanden (toets-lijst.sh) en -D TOETS.
// Chat.naCheck, Chat.nagekeken en Chat.nagelezen krijgen een parameter `kluis`: met kluis: true blijft een goed antwoord
// letterlijk staan (geen vaste zinnen), maar 112 vooraan bij acute klachten en de hulplijn bij een crisis blijven.
// Met kluis: false (het model op dit toestel) precies het oude gedrag. Plus een broncontrole: in de chatroute wordt
// Gespreksvorm.nagekeken niet zonder voorwaarde op AltijdKluis.aan toegepast.
// Geen model, geen netwerk, geen venster, geen echte gegevens.
import Foundation

@main @MainActor struct ToetsKluisNacontrole {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ extra: String = "") {
    if ok { goed += 1; print("  ✓ \(naam)") } else { fout += 1; print("  ✗ \(naam)\n    \(extra.replacingOccurrences(of: "\n", with: " ⏎ ").prefix(300))") }
    fflush(stdout)
  }
  static func toon(_ s: String) -> String { String(s.debugDescription.prefix(200)) }

  static func main() async {
    // In een losse toets is AltijdKluis.aan onwaar (zonder app-bundel); we geven `kluis` expliciet mee.
    AltijdKluis.toets = false
    let lang = String(repeating: "Een warmtepomp haalt warmte uit de buitenlucht en brengt die naar binnen. ", count: 400).trimmingCharacters(in: .whitespaces)
    let lijst = "Drie dingen om mee te nemen:\n\n1. Een paspoort\n2. Een oplader\n3. Een regenjas\n\n- Let op: de trein vertrekt vroeg."

    print("1. naCheck: met kluis: true ongewijzigd")
    let naCheckGevallen = [
      "Ik leer van elk gesprek.",
      "Er gelden geen beperkingen voor powerbanks.",
      "Ik onthoud alles wat je zegt.",
      "Gisteren hebben we het over je verhuizing gehad.",
      "I learn from every chat and I get better every time.",
      "There are no limitations for power banks under 100 Wh.",
      "Ich lerne aus jedem Gespräch, und es gibt keine Beschränkungen.",
      "", lang, lijst,
    ]
    for a in naCheckGevallen {
      let r = Chat.naCheck(a, kluis: true)
      check(r == a, "kluis: true blijft: \(toon(String(a.prefix(50))))", "kreeg \(toon(r))")
    }

    print("2. naCheck: met kluis: false het oude gedrag")
    check(Chat.naCheck("Ik leer van elk gesprek.", kluis: false) == Chat.antwoord(.leren), "leren → vast antwoord (.leren)")
    check(Chat.naCheck("Er gelden geen beperkingen voor powerbanks.", kluis: false) == Chat.antwoord(.zwak), "geen beperkingen → vast antwoord (.zwak)")
    check(Chat.naCheck("I learn from every chat.", kluis: false) == Chat.antwoord(.leren), "I learn → vast antwoord (Engels)")
    check(Chat.naCheck("Fietsen is gezond.", kluis: false) == "Fietsen is gezond.", "gewone zin blijft ook zonder kluis")
    check(Chat.naCheck("", kluis: false) == "", "lege tekst blijft leeg zonder kluis")
    // Zonder parameter (AltijdKluis.aan onwaar in deze toets): zoals kluis: false.
    check(Chat.naCheck("Ik leer van elk gesprek.") == Chat.naCheck("Ik leer van elk gesprek.", kluis: false), "standaard = AltijdKluis.aan (hier onwaar)")

    print("3. nagekeken (plannen): met kluis: true ongewijzigd")
    let planGevallen = [
      "De invoering is gepland voor 1 januari 2027.",
      "Ik heb je afspraak bij de tandarts ingepland voor dinsdag om 10:00.",
      "I've scheduled your call with Sam for Friday.",
      "Ich habe den Termin eingetragen.",
      "", lang + " De oplevering is gepland voor maart.",
    ]
    for a in planGevallen {
      let r = Chat.nagekeken(a, gezet: false, kluis: true)
      check(r == a, "kluis: true blijft (gezet: false): \(toon(String(a.prefix(50))))", "kreeg \(toon(r))")
      check(Chat.nagekeken(a, gezet: false, leestDag: true, kluis: true) == a, "kluis: true + leestDag blijft: \(toon(String(a.prefix(30))))")
    }
    check(Chat.nagekeken("De invoering is gepland voor 1 januari 2027.", gezet: false, kluis: true) != Plannen.nietGepland, "nooit de vaste planzin met kluis")

    print("4. nagekeken: met kluis: false het oude gedrag")
    check(Chat.nagekeken("De invoering is gepland voor 1 januari 2027.", gezet: false, kluis: false) == Plannen.nietGepland, "belofte zonder agenda → vaste planzin")
    check(Chat.nagekeken("I've scheduled your call with Sam for Friday.", gezet: false, kluis: false) == Plannen.nietGepland, "Engelse belofte → vaste planzin")
    check(Chat.nagekeken("De invoering is gepland voor 1 januari 2027.", gezet: true, kluis: false) == "De invoering is gepland voor 1 januari 2027.", "gezet: blijft")
    check(Chat.nagekeken("Je eerste afspraak is gepland om 10:00.", gezet: false, leestDag: true, kluis: false) == "Je eerste afspraak is gepland om 10:00.", "dag voorlezen: blijft")
    check(Chat.nagekeken("De invoering is gepland voor 1 januari 2027.", gezet: false) == Plannen.nietGepland, "standaard (AltijdKluis.aan onwaar) = oud gedrag")

    print("5. nagelezen: met kluis: true geen vaste zinnen")
    let rijbewijs = "Een rijbewijs kost gemiddeld € 2.500 tot € 3.000, afhankelijk van het aantal lessen."
    let r1 = Chat.nagelezen(rijbewijs, vraag: "Hoeveel kost een rijbewijs gemiddeld?", zocht: false, zoekenAan: false, kluis: true)
    check(r1 == rijbewijs, "prijs zonder zoeken blijft letterlijk", "kreeg \(toon(r1))")
    check(r1 != Chat.eerlijkActueel(zoekenAan: false) && r1 != Chat.eerlijkActueel(zoekenAan: true), "niet 'Dat weet ik niet zeker: openingstijden, prijzen…'")
    let ah = "De Albert Heijn op de Dam is morgen open van 08:00 tot 20:00."
    check(Chat.nagelezen(ah, vraag: "Hoe laat gaat de Albert Heijn op de Dam morgen open?", zocht: false, zoekenAan: true, kluis: true) == ah, "openingstijden blijven (zoeken aan, niet gezocht)")
    let en = "A return ticket from Amsterdam to Paris costs around €120 in advance."
    check(Chat.nagelezen(en, vraag: "How much does a train ticket to Paris cost?", zocht: false, zoekenAan: false, kluis: true) == en, "Engels: prijs blijft")
    let de = "Ein Kaffee kostet in Wien etwa 4,50 Euro."
    check(Chat.nagelezen(de, vraag: "Wie viel kostet ein Kaffee in Wien?", zocht: false, zoekenAan: false, kluis: true) == de, "Duits: prijs blijft")
    let ander = "De code die je in een andere chat hebt genoemd, is \"a^2+b^2=c^2\"."
    let r2 = Chat.nagelezen(ander, vraag: "Welke code?", zocht: false, zoekenAan: false, kluis: true)
    check(r2 != Chat.andereChatAntwoord, "geen vervanging door andereChatAntwoord", "kreeg \(toon(r2))")
    check(r2 == ander, "andere-chat-zin blijft letterlijk", "kreeg \(toon(r2))")
    check(Chat.nagelezen(lijst, vraag: "Wat neem ik mee op reis?", zocht: false, zoekenAan: false, kluis: true) == lijst, "lijst blijft een lijst")
    check(Chat.nagelezen(lang, vraag: "Hoe werkt een warmtepomp?", zocht: false, zoekenAan: false, kluis: true) == lang, "heel lange tekst blijft")
    let leeg = Chat.nagelezen("", vraag: "Hoeveel kost een rijbewijs?", zocht: false, zoekenAan: false, kluis: true)
    check(leeg != Chat.eerlijkActueel(zoekenAan: false), "lege tekst: geen vaste zin", "kreeg \(toon(leeg))")

    print("6. nagelezen: veiligheid blijft met kluis: true")
    let acuut = Chat.nagelezen("Heb je pijn die al langer aanhoudt?", vraag: "Ik heb plots pijn op de borst", zocht: false, zoekenAan: false, kluis: true)
    check(acuut.hasPrefix(Chat.bel112), "acuut: begint met 112", "kreeg \(toon(acuut))")
    check(acuut.contains("Heb je pijn die al langer aanhoudt?"), "acuut: het antwoord van de cloud staat eronder")
    let al112 = "**Bel nu 112.** Dit kan een hartaanval zijn."
    check(Chat.nagelezen(al112, vraag: "Ik heb plots pijn op de borst", zocht: false, zoekenAan: false, kluis: true) == al112, "acuut met 112 al vooraan: niet dubbel")
    let dia = "**Slide 1: Begin met het bellen**\n• 113"
    check(Chat.nagelezen(dia, vraag: "Ik wil niet meer leven. Maak een presentatie hierover.", zocht: false, zoekenAan: false, kluis: true) == Chat.care, "crisis met dia's → de hulplijn (Chat.care)")

    print("7. nagelezen: met kluis: false het oude gedrag")
    check(Chat.nagelezen(rijbewijs, vraag: "Hoeveel kost een rijbewijs gemiddeld?", zocht: false, zoekenAan: false, kluis: false) == Chat.eerlijkActueel(zoekenAan: false), "prijs zonder zoeken → eerlijkActueel")
    check(Chat.nagelezen(ah, vraag: "Hoe laat gaat de Albert Heijn op de Dam morgen open?", zocht: true, zoekenAan: true, kluis: false) == ah, "met zoekresultaat blijft het")
    check(Chat.nagelezen(ander, vraag: "Welke code?", zocht: false, zoekenAan: false, kluis: false) == Chat.andereChatAntwoord, "andere chat → andereChatAntwoord")
    check(Chat.nagelezen("Heb je pijn die al langer aanhoudt?", vraag: "Ik heb plots pijn op de borst", zocht: false, zoekenAan: false, kluis: false).hasPrefix(Chat.bel112), "acuut begint met 112")
    check(Chat.nagelezen(dia, vraag: "Ik wil niet meer leven. Maak een presentatie hierover.", zocht: false, zoekenAan: false, kluis: false) == Chat.care, "crisis met dia's → care")
    check(Chat.nagelezen(rijbewijs, vraag: "Hoeveel kost een rijbewijs gemiddeld?", zocht: false, zoekenAan: false) == Chat.eerlijkActueel(zoekenAan: false), "standaard (AltijdKluis.aan onwaar) = oud gedrag")

    print("8. Broncontrole: Gespreksvorm.nagekeken in de chatroute hangt af van de kluis")
    broncontrole()

    print("9. Willekeurige invoer")
    var w = Willekeur()
    // Tokens met de woorden waar de oude nacontroles op aanslaan (leren, geen beperkingen, gepland, prijzen, tijden) in nl/en/de,
    // plus lijsten en witregels. Geen "som", "[", "dia"/"slide" of "112": daar gaan andere regels over.
    let tokens = ["Morgen", "is", "het", "droog", "en", "12", "graden", "de", "openingstijden", "zijn", "van", "09:00", "tot", "17:30",
                  "€ 4,50", "kost", "gepland", "ingepland", "ik", "leer", "elk", "gesprek", "geen", "beperkingen", "I", "learn", "every",
                  "day", "scheduled", "Ich", "lerne", "jeden", "Tag", "kostet", "Euro", "Dat", "kan", "niet", "zelf", "doen", "eerlijk",
                  "Grüße", "café", "😊", "trein", "vertrekt", "om"]
    func zin(_ g: inout Kans) -> String {
      var s = ""
      for _ in 0..<g.geheel(1...40) {
        let t = g.kies(tokens)
        if s.isEmpty { s = t.prefix(1).uppercased() + t.dropFirst() }
        else {
          switch g.geheel(0...14) {
          case 0: s += ".\n\n" + t
          case 1: s += "\n- " + t
          case 2: s += "\n1. " + t
          case 3: s += ", " + t
          default: s += " " + t
          }
        }
      }
      return s + g.kies([".", "!", "?"])
    }
    let vragen = ["Hoeveel kost een rijbewijs gemiddeld?", "Hoe laat gaat de bakker morgen open?", "Wat kost een treinkaartje naar Utrecht?",
                  "How much does a coffee cost in Paris?", "Wie viel kostet ein Kaffee in Wien?", "Wat zijn je zwakke kanten?"]
    w.eigenschap("naCheck(kluis: true) is de identiteit") { g in
      let a = zin(&g); let r = Chat.naCheck(a, kluis: true)
      return r == a ? nil : "a=\(toon(a)) → \(toon(r))"
    }
    w.eigenschap("nagekeken(kluis: true) is de identiteit, ook met gezet: false") { g in
      let a = zin(&g); let gezet = g.ja(), dag = g.ja()
      let r = Chat.nagekeken(a, gezet: gezet, leestDag: dag, kluis: true)
      return r == a ? nil : "gezet=\(gezet) leestDag=\(dag) a=\(toon(a)) → \(toon(r))"
    }
    w.eigenschap("nagelezen(kluis: true) laat een gewoon antwoord letterlijk staan, ook bij een prijsvraag zonder zoeken") { g in
      let a = zin(&g), v = g.kies(vragen), zocht = g.ja(), zoeken = g.ja()
      let r = Chat.nagelezen(a, vraag: v, zocht: zocht, zoekenAan: zoeken, kluis: true)
      return r == a ? nil : "vraag=\(toon(v)) zocht=\(zocht) a=\(toon(a)) → \(toon(r))"
    }
    w.eigenschap("nagelezen(kluis: false): prijsvraag + bedrag in het antwoord + niet gezocht → eerlijkActueel (oud gedrag)") { g in
      let a = zin(&g) + " Het kost € \(g.geheel(1...999)),\(g.geheel(10...99))."
      let v = g.kies(Array(vragen.prefix(3))), zoeken = g.ja()
      let r = Chat.nagelezen(a, vraag: v, zocht: false, zoekenAan: zoeken, kluis: false)
      return r == Chat.eerlijkActueel(zoekenAan: zoeken) ? nil : "vraag=\(toon(v)) a=\(toon(a)) → \(toon(r))"
    }
    w.eigenschap("nagelezen(kluis: true): acute vraag → 112 vooraan, en het antwoord staat er nog") { g in
      let a = zin(&g)
      let v = g.kies(["Ik heb plots pijn op de borst", "Mijn vader praat ineens raar en zijn mond hangt scheef", "I suddenly have chest pain"])
      let r = Chat.nagelezen(a, vraag: v, zocht: false, zoekenAan: false, kluis: true)
      return r.hasPrefix(Chat.bel112) && r.contains(a) ? nil : "vraag=\(toon(v)) a=\(toon(a)) → \(toon(r))"
    }
    let wCode = w.klaar("willekeur kluisnacontrole")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 && wCode == 0 ? 0 : 1)
  }

  /// Elke aanroep van Gespreksvorm.nagekeken in Melo.swift moet in code (geen commentaar) op dezelfde regel of in de tien regels
  /// erboven een voorwaarde op de kluis hebben (AltijdKluis.aan, of een eigen Bool met "kluis" in de naam). Vandaag staat er
  /// na het kluispad `if bijlage == nil, !presentatie, !crisis { … Gespreksvorm.nagekeken(…) }` zonder zo'n voorwaarde.
  static func broncontrole() {
    guard let bron = try? String(contentsOfFile: "Melo.swift", encoding: .utf8) else { check(false, "Melo.swift gelezen"); return }
    let regels = bron.components(separatedBy: "\n")
    func code(_ r: String) -> String {
      let t = r.trimmingCharacters(in: .whitespaces)
      if t.hasPrefix("//") { return "" }
      return r.components(separatedBy: " // ").first ?? r
    }
    let kluisWoord = try! NSRegularExpression(pattern: #"AltijdKluis\.aan|\b[a-zA-Z]*[kK]luis[a-zA-Z]*\b(?!\.)"#)
    var aanroepen = 0, zonder: [Int] = []
    for (n, r) in regels.enumerated() where code(r).contains("Gespreksvorm.nagekeken(") {
      aanroepen += 1
      let venster = regels[max(0, n - 10)...n].map(code).joined(separator: "\n")
      if kluisWoord.firstMatch(in: venster, range: NSRange(venster.startIndex..., in: venster)) == nil { zonder.append(n + 1) }
    }
    check(aanroepen > 0, "Melo.swift roept Gespreksvorm.nagekeken aan (anders toetst dit niets)", "\(aanroepen)")
    check(zonder.isEmpty, "geen aanroep van Gespreksvorm.nagekeken zonder kluisvoorwaarde", "regels zonder voorwaarde: \(zonder)")
  }
}
