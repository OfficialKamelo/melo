// Toets voor Gedeeld/Gespreksvorm.swift (14 nov 2026, Robin na de toets van 1000: "Gespreksantwoorden korter en menselijker:
// eerst reageren, geen lijst tenzij gevraagd" en "kleine vervolgbeurten niet op het grote model laten wachten"). Zuiver: geen
// model, geen netwerk. sh toets-gespreksvorm.sh
import Foundation

@main struct ToetsGespreksvorm {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)" + (kreeg.isEmpty ? "" : "  → \(kreeg)")) }
  }

  static func main() {
    print("— Klein sociaal vervolg: snelste model")
    for z in ["haha oké, bedankt!", "bedankt", "Dank je wel!", "top", "oké", "cool, thanks", "thank you!", "danke schön", "alles klar", "👍", "🙏", "ok top", "haha", "nice", "super, dank je Melo"] {
      check(Gespreksvorm.isSociaal(z), "sociaal: \"\(z)\"")
    }
    for z in ["Het was zwaarder dan ik dacht", "Hoi Melo! Hoe gaat het?", "bedankt, en hoe zit het met morgen?", "ok, en als het regent?",
              "Wat kan ik vanavond al doen?", "in amsterdam", "Sanne de Vries", "waarom?", "Heb jij tips voor beginners?", "haha oké maar wat bedoel je met de laatste stap"] {
      check(!Gespreksvorm.isSociaal(z), "geen sociaal vervolg: \"\(z)\"")
    }
    check(Gespreksvorm.isSociaal("ja", vorigAntwoord: "Dat is begrijpelijk."), "\"ja\" zonder open vraag: sociaal")
    check(!Gespreksvorm.isSociaal("ja", vorigAntwoord: "Zal ik een slaapschema maken?"), "\"ja\" op een vraag van Melo: een echt antwoord, geen sociaal vervolg")
    check(!Gespreksvorm.isSociaal("nee", vorigAntwoord: "Wil je dat ik het in je agenda zet?"), "\"nee\" op een vraag van Melo: een echt antwoord")

    print("— Om een lijst gevraagd")
    for z in ["Geef me een lijst met ideeën voor een verjaardag", "hoe doe ik dat stap voor stap?", "Heb jij tips voor beginners?", "Kun je alles in een lijstje zetten?",
              "Maak een schema om 10 km te lopen", "Wat heb ik nodig voor lasagne?", "Hoe maak ik een back-up van mijn iPhone?", "Give me a list of ideas",
              "How do I install the app?", "Gib mir eine Liste", "Wie mache ich das Schritt für Schritt?", "What are my options?"] {
      check(Gespreksvorm.wilLijst(z), "lijst gevraagd: \"\(z)\"")
    }
    for z in ["Het was zwaarder dan ik dacht", "Ik slaap al weken maar 4 uur per nacht en ik ben op.", "Hoi Melo! Hoe gaat het?", "En als hij boos blijft?",
              "waarom helpt dat?", "I've only been sleeping 4 hours a night", "Ich schlafe seit Wochen schlecht", "haha oké, bedankt!"] {
      check(!Gespreksvorm.wilLijst(z), "geen lijst gevraagd: \"\(z)\"")
    }

    print("— De aanwijzing")
    check(Gespreksvorm.aanwijzing("Het was zwaarder dan ik dacht", taal: "nl").contains("Reageer eerst"), "nl: eerst reageren")
    check(Gespreksvorm.aanwijzing("It was harder than I thought", taal: "en").contains("First react") && Gespreksvorm.aanwijzing("x", taal: "en").contains("English"), "en: first react, in English")
    check(Gespreksvorm.aanwijzing("Es war schwerer als gedacht", taal: "de").contains("Reagiere zuerst"), "de: zuerst reagieren")
    check(Gespreksvorm.aanwijzing("Geef me een lijst met tips", taal: "nl").isEmpty, "om een lijst gevraagd: geen gespreksaanwijzing")
    check(Gespreksvorm.aanwijzing("Hoi Melo! Hoe gaat het?", taal: "nl").contains("Stel jezelf niet voor"), "geen \"Ik ben Melo, je persoonlijke assistent\"")

    print("— Nafilter: een zware lijst op een gewone beurt wordt zinnen")
    // Zoals G07 beurt 3 in de toets van 1000 (14 nov).
    let g07 = """
    Dat is begrijpelijk, boulderen kan uitdagend zijn!

    **1. Ademhaling verbeteren**

    * Focus op diepe, gecontroleerde ademhaling.
    * Adem in door je neus en uit door je mond.

    **2. Rust nemen**

    * Neem tussen de routes een pauze van een paar minuten.
    * drink genoeg water

    Hoe voelde je je na afloop?
    """
    check(Gespreksvorm.isZwareLijst(g07), "G07 beurt 3 is een zware lijst")
    let z = Gespreksvorm.nagekeken(g07, vraag: "Het was zwaarder dan ik dacht")
    check(!z.contains("**") && !z.contains("\n* ") && !z.contains("1. "), "kopjes, vet en opsommingstekens weg", z)
    check(z.hasPrefix("Dat is begrijpelijk, boulderen kan uitdagend zijn!"), "de reactie blijft vooraan", z)
    check(z.contains("Adem in door je neus en uit door je mond.") && z.contains("Drink genoeg water."), "de punten worden zinnen (hoofdletter, punt)", z)
    check(z.hasSuffix("Hoe voelde je je na afloop?"), "de slotvraag blijft achteraan", z)
    check(z.components(separatedBy: "\n\n").count == 3, "drie alinea's: reactie, hulp, vraag", z)
    check(Gespreksvorm.nagekeken(g07, vraag: "Geef me tips voor beginners") == g07, "om tips gevraagd: de lijst blijft")
    let kort = "Dat snap ik. Neem vanavond een uur voor bed geen scherm meer. Gaat het daarna beter?"
    check(Gespreksvorm.nagekeken(kort, vraag: "Ik slaap al weken maar 4 uur") == kort, "gewone zinnen blijven precies zoals ze zijn")
    let twee = "- een\n- twee\n\nKlaar."
    check(!Gespreksvorm.isZwareLijst(twee), "twee punten is geen zware lijst")
    let en = "That sounds rough.\n\n**Tonight**\n- Put your phone away an hour before bed.\n- Keep the room cool.\n- Try the same bedtime every day."
    let zEn = Gespreksvorm.nagekeken(en, vraag: "I've only been sleeping 4 hours a night")
    check(zEn == "That sounds rough.\n\nPut your phone away an hour before bed. Keep the room cool. Try the same bedtime every day.", "en: ook zinnen", zEn)

    print("— Vast antwoord op een klein sociaal vervolg, zonder model (15 nov)")
    let vorig = "Boulderen is een leuke manier om sterker te worden."
    for (z, taal, moet) in [("haha oké, bedankt!", "nl", "Graag gedaan"), ("bedankt", "nl", "Graag gedaan"), ("Dank je wel!", "nl", "Graag gedaan"),
                            ("thanks!", "nl", "You’re welcome"), ("thank you", "nl", "You’re welcome"), ("danke schön", "nl", "Gern geschehen"),
                            ("vielen dank", "nl", "Gern geschehen"), ("super, dank je Melo", "nl", "Graag gedaan"), ("cool, thanks", "nl", "You’re welcome"),
                            ("top", "nl", "Oké"), ("👍", "nl", "Oké"), ("👍", "en", "Okay"), ("ok", "de", "Okay"), ("alles klar", "nl", "Okay"),
                            ("nice", "nl", "Okay"), ("ja", "nl", "Oké")] {
      let r = Gespreksvorm.vasteReactie(z, vorigAntwoord: vorig, taal: taal) ?? "nil"
      check(r.hasPrefix(moet) && !r.contains("?"), "vast antwoord op \"\(z)\" (\(taal)): \(moet)…, geen vraag terug", r)
    }
    for (z, v) in [("bedankt, en hoe laat is het morgen?", vorig), ("bedankt! kun je het ook in mijn agenda zetten", vorig), ("Het was zwaarder dan ik dacht", vorig),
                   ("ja", "Zal ik een slaapschema maken?"), ("nee", "Wil je dat ik het in je agenda zet? Dat kan ook later."),
                   ("ja", "Dat kan. Wil je het nu? Of straks."), ("waarom?", vorig), ("ok, en als het regent?", vorig), ("Sanne de Vries", vorig)] {
      check(Gespreksvorm.vasteReactie(z, vorigAntwoord: v, taal: "nl") == nil, "naar het model: \"\(z)\" na \"\(v.prefix(30))…\"")
    }
    let drie = Set((0..<6).compactMap { Gespreksvorm.vasteReactie("bedankt", vorigAntwoord: vorig, taal: "nl", keuze: $0) })
    check(drie.count == 3, "wat afwisseling: drie verschillende antwoorden", drie.joined(separator: " | "))
    check(Gespreksvorm.taal(vanSociaal: "danke", anders: "nl") == "de" && Gespreksvorm.taal(vanSociaal: "thanks", anders: "de") == "en"
          && Gespreksvorm.taal(vanSociaal: "top", anders: "en") == "en" && Gespreksvorm.taal(vanSociaal: "dankjewel", anders: "en") == "nl", "taal uit de woorden, anders die van de app")

    print("— Een opdracht gaat voor: geen gespreksaanwijzing, geen nafilter, geen vast antwoord (15 nov)")
    for z in ["Kijk is oude mail in Outlook", "kijk eens in mijn agenda", "zoek de mail van Daan", "check my inbox", "zeig mir meine Mails",
              "bedankt, kun je het in mijn agenda zetten", "Laat mijn afspraken van morgen zien", "Open mijn bestanden", "Kun je mijn mail lezen?",
              "Show me my calendar", "find the file from Tom", "Schau in meinen Kalender", "Such die Mail von Daan", "Zet morgen 9:00 hardlopen",
              "Wanneer gaat mijn trein?", "Wat staat er in mijn agenda?"] {
      check(Gespreksvorm.isOpdracht(z), "opdracht: \"\(z)\"")
      check(Gespreksvorm.aanwijzing(z, taal: "nl").isEmpty, "geen gespreksaanwijzing bij \"\(z)\"")
      check(Gespreksvorm.vasteReactie(z, vorigAntwoord: "Klaar.", taal: "nl") == nil, "geen vast antwoord op \"\(z)\"")
    }
    for z in ["Het was zwaarder dan ik dacht", "Ik slaap al weken maar 4 uur per nacht en ik ben op.", "Hoi Melo! Hoe gaat het?", "Ik heb vandaag voor het eerst boulderen gedaan.",
              "waarom helpt dat?", "Wat kan ik vanavond al doen?", "En als hij boos blijft?", "haha oké, bedankt!", "It was harder than I thought", "Es war schwerer als gedacht"] {
      check(!Gespreksvorm.isOpdracht(z), "geen opdracht: \"\(z)\"")
    }
    let mailLijst = "Dit zijn je oude mails:\n\n- Daan: etentje\n- KPN: factuur\n- NS: reis"
    check(Gespreksvorm.nagekeken(mailLijst, vraag: "Kijk is oude mail in Outlook") == mailLijst, "een lijst mails op een opdracht blijft een lijst")

    print("— Review 15 nov: antwoord op Melo's vraag, toon, emoji, taal")
    let aanbod = "Zal ik een herinnering zetten voor morgen 9:00?"
    for z in ["ok", "prima", "klopt", "sure", "ja", "oké, bedankt", "top", "yes please", "nee", "nee hoor"] {
      check(Gespreksvorm.vasteReactie(z, vorigAntwoord: aanbod, taal: "nl") == nil && !Gespreksvorm.isSociaal(z, vorigAntwoord: aanbod), "na \"\(aanbod.prefix(25))…\": \"\(z)\" gaat naar het gesprek")
    }
    check(!Gespreksvorm.isSociaal("ja", vorigAntwoord: "Zal ik de stappen uitwerken? Dan kun je beginnen."), "vraag midden in het antwoord telt ook")
    check(Gespreksvorm.vasteReactie("bedankt", vorigAntwoord: "Hoe voelde je je na afloop?", taal: "nl")?.hasPrefix("Graag gedaan") == true, "kaal bedankje na een slotvraag: wel het vaste antwoord")
    for z in ["oh nee", "heel erg", "nee hoor", "oh no", "😢", "😭", "ach", "alles goed", "nee", "no", "nein"] {
      check(Gespreksvorm.vasteReactie(z, vorigAntwoord: "Je trein van 8:12 valt uit.", taal: "nl") == nil, "geen vrolijk vast antwoord op \"\(z)\"")
    }
    check(Gespreksvorm.vasteReactie("oké", vorigAntwoord: "Je trein van 8:12 valt uit.", taal: "nl").map { !$0.contains("!") && !$0.hasPrefix("Fijn") } == true, "\"oké\" na slecht nieuws: rustig, geen \"Fijn!\"")
    for z in ["❤️", "👍🏽", "😂", "🙏"] { check(Gespreksvorm.vasteReactie(z, vorigAntwoord: "Klaar.", taal: "nl") != nil, "blije emoji \(z): vast antwoord") }
    check(Gespreksvorm.isSociaal("ik snap het"), "\"ik snap het\" is sociaal")
    check((0..<6).allSatisfy { k in ["bedankt", "top", "thanks", "danke"].allSatisfy { Gespreksvorm.vasteReactie($0, vorigAntwoord: "Klaar.", taal: "nl", keuze: k)?.contains("!") == false } }, "geen uitroeptekens in de vaste antwoorden")
    check(Gespreksvorm.vasteReactie("ok", vorigAntwoord: "Klaar.", taal: "fr") == "Okay." && Gespreksvorm.aanwijzing("Je suis fatigué", taal: "fr").contains("Answer in English"), "andere taal dan nl/en/de: Engels, niet Nederlands")
    check(Gespreksvorm.vasteReactie(String(repeating: "👍", count: 3), vorigAntwoord: nil, taal: "nl", keuze: Int.min + 1) != nil, "keuze kan negatief")

    print("— Review 15 nov: een gevoel is geen opdracht, een opdracht wel")
    for z in ["Ik heb mijn trein gemist en voel me rot", "Ik sta al een uur in de file", "geen contact meer met mijn moeder", "mijn taak als mantelzorger is zwaar",
              "Mijn meeting ging slecht", "Kijk, het zit zo: ik ben moe", "Open gezegd vind ik het lastig", "Look, I just feel tired", "Ich habe meinen Zug verpasst"] {
      check(!Gespreksvorm.isOpdracht(z), "geen opdracht: \"\(z)\"")
    }
    for z in ["Kun je iets opzoeken over de NS?", "kun je even kijken in mijn mail", "Erinnere mich morgen an den Zahnarzt", "Zeige meine Termine", "Suche die Datei von Tom",
              "Lösche die Erinnerung", "can you quickly check my inbox", "Kannst du meine Mails lesen?", "Heb ik nog mail van Daan?"] {
      check(Gespreksvorm.isOpdracht(z), "opdracht: \"\(z)\"")
    }

    print("— Review 15 nov: de nafilter laat sommen, code, tabellen en adressen heel, en gooit niets weg")
    let som = "Zo los je het op:\n\n1. Trek 3 af: 2x = 4\n2. Deel door 2\n3. Controleer: 2·2+3 = 7\n\n**x = 2**"
    check(Gespreksvorm.nagekeken(som, vraag: "Los op: 2x+3=7") == som, "som blijft zoals hij is")
    check(Gespreksvorm.nagekeken(som, vraag: "Wat is het antwoord?") == som, "antwoord met een formule blijft (ook zonder somvraag)")
    let tex = "Dat gaat zo.\n\n- eerst dit\n- dan dat\n- en dan\n\n$$x^2$$"
    check(Gespreksvorm.nagekeken(tex, vraag: "Hoe zit dat?") == tex, "$$ blijft")
    let code = "Dat kan.\n\n```\nlet a = 1\n```\n\n- een\n- twee\n- drie"
    check(Gespreksvorm.nagekeken(code, vraag: "Hoe zit dat?") == code, "code blijft")
    let tabel = "Dit is je week.\n\n| Dag | Tijd |\n|---|---|\n| ma | 9 |\n\n- een\n- twee\n- drie"
    check(Gespreksvorm.nagekeken(tabel, vraag: "En deze week?") == tabel, "tabel blijft")
    let zes = "Lekker!\n\n- pasta\n- tomaten\n- knoflook\n- basilicum\n- parmezaan\n- olijfolie"
    let z6 = Gespreksvorm.nagekeken(zes, vraag: "Wat kan ik vanavond koken met pasta?")
    check(z6.contains("Parmezaan.") && z6.contains("Olijfolie."), "punt 6 en verder vallen niet weg", z6)
    let link = "Kijk hier.\n\n- de site: https://ns.nl/reisplanner\n- de app\n- het loket"
    check(Gespreksvorm.nagekeken(link, vraag: "Waar vind ik dat?").contains("https://ns.nl/reisplanner "), "geen punt achter een adres", Gespreksvorm.nagekeken(link, vraag: "Waar vind ik dat?"))
    let kopEerst = "**Vanavond**\n\n- Leg je telefoon weg.\n- Doe het licht zacht.\n- Drink geen koffie meer.\n\nGaat dat lukken?"
    check(Gespreksvorm.nagekeken(kopEerst, vraag: "Ik slaap slecht") == "Leg je telefoon weg. Doe het licht zacht. Drink geen koffie meer.\n\nGaat dat lukken?", "kop vooraan: de vraag blijft achteraan", Gespreksvorm.nagekeken(kopEerst, vraag: "Ik slaap slecht"))

    print("— Gevoel in een opdracht: warm én doen (15 nov)")
    for (z, taal, moet) in [("Ik heb mijn trein gemist, wat nu?", "nl", "erkent hoe de gebruiker zich voelt"), ("Kut, mijn vlucht is geannuleerd, wat moet ik doen?", "nl", "erkent hoe"),
                            ("I missed my train, can you check the next one?", "en", "acknowledges how the user feels"), ("Ich habe meinen Zug verpasst, kannst du den nächsten suchen?", "de", "anerkennt, wie es")] {
      let a = Gespreksvorm.opdrachtAanwijzing(z, taal: taal)
      check(Gespreksvorm.isOpdracht(z) && a.contains(moet), "\"\(z)\": opdracht, met eerst een korte erkenning", a)
    }
    for z in ["Kijk is oude mail in Outlook", "zoek de mail van Daan", "Wat staat er in mijn agenda?"] {
      check(Gespreksvorm.opdrachtAanwijzing(z, taal: "nl").isEmpty, "\"\(z)\": opdracht zonder gevoel, geen aanwijzing")
    }
    check(Gespreksvorm.opdrachtAanwijzing("Het was zwaarder dan ik dacht", taal: "nl").isEmpty, "een gevoel zonder opdracht: de gespreksaanwijzing, niet deze")

    print("— Kort vervolg op een lijstvraag blijft een lijst (15 nov)")
    let tipsVraag = "Geef me tips voor de 10 km"
    for z in ["en voor kinderen?", "En als het regent?", "and for beginners?", "und für Kinder?", "ook voor ouderen", "voor kinderen?"] {
      check(Gespreksvorm.wilLijst(z, vorigeVraag: tipsVraag), "na \"\(tipsVraag)\": \"\(z)\" blijft een lijst")
      check(Gespreksvorm.aanwijzing(z, taal: "nl", vorigeVraag: tipsVraag).isEmpty, "geen gespreksaanwijzing bij \"\(z)\" na een lijstvraag")
    }
    let lijst2 = "Voor kinderen:\n\n- korter lopen\n- spelletjes\n- veel pauze"
    check(Gespreksvorm.nagekeken(lijst2, vraag: "en voor kinderen?", vorigeVraag: tipsVraag) == lijst2, "de nafilter laat de lijst staan")
    check(!Gespreksvorm.wilLijst("Ik vind het eigenlijk best zwaar allemaal, eerlijk gezegd", vorigeVraag: tipsVraag), "een langere eigen zin na een lijstvraag is weer een gesprek")
    check(!Gespreksvorm.wilLijst("en voor kinderen?", vorigeVraag: "Het was zwaarder dan ik dacht"), "zonder lijstvraag ervoor: gewoon een gesprek")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
