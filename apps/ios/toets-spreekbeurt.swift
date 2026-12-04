// Toets: de beurtlogica van het spraakgesprek (Gedeeld/Spreekbeurt.swift), zonder microfoon en zonder model. De klok is
// nagemaakt: elke gebeurtenis krijgt een tijd in seconden.
//   sh toets-spreekbeurt.sh
import Foundation
import FoundationModels

@main struct ToetsSpreekbeurt {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func kijk(_ ok: Bool, _ naam: String) {
    if ok { goed += 1; print("ok    \(naam)") } else { fout += 1; print("FOUT  \(naam)") }
  }
  typealias S = Spreekbeurt

  /// Een gesprek dat al luistert, op t = 0.
  static func luisterend() -> S {
    var s = S()
    _ = s.verwerk(.begin(nu: 0)); _ = s.verwerk(.microAan(nu: 0))
    return s
  }
  /// Laat de klok lopen van `van` tot `tot` in stappen van 0,2 s; geeft alle effecten.
  static func klok(_ s: inout S, van: Double, tot: Double) -> [S.Effect] {
    var uit: [S.Effect] = []
    var t = van
    while t <= tot + 0.0001 { uit += s.verwerk(.klok(nu: t)); t += 0.2 }
    return uit
  }
  static func gestuurd(_ e: [S.Effect]) -> [String] {
    e.compactMap { if case .stuur(let t, _) = $0 { t } else { nil } }
  }

  static func main() {
    // 1. De rondgang: luisteren → denken → spreken → luisteren.
    do {
      var s = S()
      kijk(s.verwerk(.begin(nu: 0)) == [.startMicro] && s.stand == .start, "begin zet de microfoon aan")
      kijk(s.verwerk(.begin(nu: 0.1)).isEmpty, "nog een keer begin doet niets")
      kijk(s.verwerk(.microAan(nu: 0.5)) == [.wisGehoord] && s.stand == .luistert, "microfoon aan: luistert")
      _ = s.verwerk(.gehoord("Hoe laat", nu: 1.0))
      _ = s.verwerk(.gehoord("Hoe laat is het", nu: 1.6))
      kijk(gestuurd(klok(&s, van: 1.8, tot: 2.8)).isEmpty, "1,2 s stil: nog niet versturen")
      let e = klok(&s, van: 3.0, tot: 3.2)
      kijk(gestuurd(e) == ["Hoe laat is het"] && s.stand == .denkt && s.beurt == 1, "1,4 s stil na een hele zin: versturen, denkt")
      kijk(e.first == .wisGehoord, "bij versturen eerst het gehoorde wissen")
      kijk(gestuurd(klok(&s, van: 3.4, tot: 20)).isEmpty, "tijdens denken gaat er niets nog eens weg")
      kijk(s.verwerk(.gehoord("Hoe laat is het", nu: 4)).isEmpty && s.gehoord.isEmpty, "wat je zegt tijdens denken telt niet")
      kijk(s.verwerk(.antwoord(beurt: 1, tekst: "Het is 10:15.", kaart: nil, nu: 5)) == [.spreek("Het is 10:15.")] && s.stand == .spreekt, "antwoord: spreekt")
      kijk(s.verwerk(.klaarMetSpreken(nu: 7)) == [.wisGehoord] && s.stand == .luistert, "klaar met spreken: luistert weer")
      _ = s.verwerk(.gehoord("En morgen?", nu: 8))
      let e2 = klok(&s, van: 8.2, tot: 10)
      kijk(gestuurd(e2) == ["En morgen?"] && s.beurt == 2, "tweede beurt gaat weg met beurt 2")
    }

    // 2. Geen dubbele uitvoering.
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Zet de lampen aan", nu: 1))
      _ = klok(&s, van: 1.2, tot: 3)
      kijk(s.verwerk(.antwoord(beurt: 0, tekst: "oud antwoord", kaart: nil, nu: 3.1)).isEmpty, "antwoord van een oude beurt telt niet")
      kijk(s.verwerk(.antwoord(beurt: 2, tekst: "toekomst", kaart: nil, nu: 3.1)).isEmpty, "antwoord van een andere beurt telt niet")
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "Antwoord", kaart: nil, nu: 3.2))
      kijk(s.verwerk(.antwoord(beurt: 1, tekst: "Antwoord", kaart: nil, nu: 3.3)).isEmpty, "hetzelfde antwoord twee keer: één keer voorlezen")
      kijk(s.verwerk(.microAan(nu: 3.4)).isEmpty && s.stand == .spreekt, "microAan midden in een gesprek verandert niets")
    }

    // 3. Een kaart wacht op ja, nee of een tik.
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Zet morgen om 9 uur tandarts in mijn agenda", nu: 1))
      _ = klok(&s, van: 1.2, tot: 3)
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "Tandarts, morgen 09:00. Zal ik het erin zetten?", kaart: .janee, nu: 4))
      _ = s.verwerk(.klaarMetSpreken(nu: 6))
      kijk(s.stand == .wachtOpKaart, "na het voorlezen: wacht op de kaart")
      kijk(klok(&s, van: 6.2, tot: 20).allSatisfy { if case .kaart = $0 { false } else { true } }, "stilte voert niets uit")
      _ = s.verwerk(.gehoord("ja maar hoe laat gaat de trein", nu: 21))
      let e = klok(&s, van: 21.2, tot: 24)
      kijk(!e.contains { if case .kaart = $0 { true } else { false } }, "\"ja maar hoe laat gaat de trein\" voert de kaart niet uit")
      kijk(e.contains(.zeg(.zegJaNee)) && s.stand == .spreekt, "iets anders: Melo vraagt om ja of nee")
      _ = s.verwerk(.klaarMetSpreken(nu: 26))
      kijk(s.stand == .wachtOpKaart, "na de vraag weer wachten op de kaart")
      _ = s.verwerk(.gehoord("ja", nu: 27))
      kijk(klok(&s, van: 27.2, tot: 27.6).isEmpty, "\"ja\": even wachten of er meer komt")
      let e2 = klok(&s, van: 27.8, tot: 28.4)
      kijk(e2.contains(.kaart(ja: true, beurt: 2)) && s.stand == .denkt, "\"ja\": de kaart gaat erin, één keer")
      kijk(klok(&s, van: 28.6, tot: 40).allSatisfy { if case .kaart = $0 { false } else { true } }, "daarna geen tweede uitvoering")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Doe de lampen uit", nu: 1)); _ = klok(&s, van: 1.2, tot: 3)
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "Lampen woonkamer uit?", kaart: .janee, nu: 3)); _ = s.verwerk(.klaarMetSpreken(nu: 4))
      _ = s.verwerk(.gehoord("nee laat maar", nu: 5))
      kijk(klok(&s, van: 5.2, tot: 6.4).contains(.kaart(ja: false, beurt: 2)), "\"nee laat maar\": de kaart gaat weg")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Doe de lampen uit", nu: 1)); _ = klok(&s, van: 1.2, tot: 3)
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "Lampen woonkamer uit?", kaart: .janee, nu: 3)); _ = s.verwerk(.klaarMetSpreken(nu: 4))
      kijk(s.verwerk(.kaartWeg(nu: 5)) == [.wisGehoord] && s.stand == .luistert, "tik op de kaart: luistert weer")
      _ = s.verwerk(.gehoord("ja", nu: 6))
      let e = klok(&s, van: 6.2, tot: 9)
      kijk(!e.contains { if case .kaart = $0 { true } else { false } }, "\"ja\" na de tik voert niets uit (gaat als gewone vraag)")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Mail Sanne dat ik later kom", nu: 1)); _ = klok(&s, van: 1.2, tot: 3)
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "De mail staat klaar. Verstuur hem zelf.", kaart: .alleenTik, nu: 3))
      _ = s.verwerk(.klaarMetSpreken(nu: 5))
      kijk(s.stand == .luistert && s.kaart == nil, "mail of bericht: geen wachten op ja, gewoon luisteren")
      _ = s.verwerk(.gehoord("ja", nu: 6))
      let e = klok(&s, van: 6.2, tot: 9)
      kijk(!e.contains { if case .kaart = $0 { true } else { false } }, "\"ja\" verstuurt nooit een mail")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Zet tandarts erin", nu: 1)); _ = klok(&s, van: 1.2, tot: 3)
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "", kaart: .janee, nu: 3))
      kijk(s.stand == .wachtOpKaart, "kaart zonder tekst: meteen wachten op de kaart")
    }

    // 4. Onderbreken terwijl Melo spreekt.
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Vertel iets over Utrecht", nu: 1)); _ = klok(&s, van: 1.2, tot: 3)
      let lang = "Utrecht is een stad in het midden van Nederland met de Domtoren en veel grachten."
      _ = s.verwerk(.antwoord(beurt: 1, tekst: lang, kaart: nil, nu: 3))
      kijk(s.verwerk(.gehoord("de Domtoren en veel grachten", nu: 4)).isEmpty && s.stand == .spreekt, "echo van Melo zelf is geen onderbreking")
      kijk(s.verwerk(.gehoord("eh", nu: 4.5)).isEmpty, "\"eh\" is geen onderbreking")
      kijk(s.verwerk(.gehoord("ok", nu: 4.6)).isEmpty, "één los woord is geen onderbreking")
      kijk(s.verwerk(.gehoord("wacht even", nu: 5)) == [.zwijg] && s.stand == .luistert, "\"wacht even\": Melo zwijgt en luistert")
      kijk(s.gehoord == "wacht even", "wat je zei telt mee in de nieuwe beurt")
      _ = s.verwerk(.gehoord("wacht even hoe oud is de Dom", nu: 6))
      kijk(gestuurd(klok(&s, van: 6.2, tot: 8)) == ["wacht even hoe oud is de Dom"] && s.beurt == 2, "na de onderbreking gaat de nieuwe vraag weg")
      kijk(s.verwerk(.klaarMetSpreken(nu: 8.1)).isEmpty && s.stand == .denkt, "een late \"klaar met spreken\" van de oude zin doet niets")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Vertel iets", nu: 1)); _ = klok(&s, van: 1.2, tot: 3)
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "Een lang verhaal.", kaart: nil, nu: 3))
      kijk(s.verwerk(.gehoord("stop", nu: 4)) == [.zwijg, .wisGehoord], "\"stop\" alleen onderbreekt ook (en telt niet als vraag)")
    }

    // 5. Tijd: lange stilte, ruis, hangende zinnen, te lang denken.
    do {
      var s = luisterend()
      let e = klok(&s, van: 0.2, tot: 29.6)
      kijk(!e.contains { if case .stopAlles = $0 { true } else { false } } && s.stand == .luistert, "29 s stil: blijft luisteren")
      kijk(klok(&s, van: 29.8, tot: 30.2).contains(.stopAlles(.stilte)) && s.stand == .uit, "30 s stil: stopt met een zin")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("hm", nu: 10))
      kijk(gestuurd(klok(&s, van: 10.2, tot: 13)).isEmpty && s.gehoord.isEmpty, "ruis (\"hm\") gaat niet weg en wordt gewist")
      kijk(klok(&s, van: 13.2, tot: 39.8).allSatisfy { $0 != .stopAlles(.stilte) }, "de 30 s tellen vanaf het laatste geluid")
      kijk(klok(&s, van: 40.0, tot: 40.2).contains(.stopAlles(.stilte)), "en daarna stopt het wel")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Ik wil naar Utrecht en", nu: 1))
      kijk(gestuurd(klok(&s, van: 1.2, tot: 3.2)).isEmpty, "na \"en\" langer wachten (2 s stil: nog niet)")
      kijk(gestuurd(klok(&s, van: 3.4, tot: 3.6)) == ["Ik wil naar Utrecht en"], "na 2,4 s toch versturen")
      kijk(Spreekbeurt.drempel("Hoe laat is het") == 1.3 && Spreekbeurt.drempel("Utrecht") == 1.8 && Spreekbeurt.drempel("and the") == 2.4, "drempels 1,3 / 1,8 / 2,4 s")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Lange vraag", nu: 1)); _ = klok(&s, van: 1.2, tot: 3.2)
      let b = s.beurt
      kijk(klok(&s, van: 3.4, tot: 92.6).contains(.zeg(.teLang)) && s.stand == .spreekt, "90 s geen antwoord: Melo zegt dat het te lang duurt")
      kijk(s.verwerk(.antwoord(beurt: b, tekst: "laat", kaart: nil, nu: 95)).isEmpty, "het late antwoord wordt niet meer voorgelezen")
      _ = s.verwerk(.klaarMetSpreken(nu: 96))
      kijk(s.stand == .luistert, "en daarna luistert Melo weer")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Vraag", nu: 1)); _ = klok(&s, van: 1.2, tot: 3.2)
      kijk(s.verwerk(.nietVerstuurd(beurt: s.beurt, nu: 4)) == [.zeg(.nietVerstuurd)], "niet verstuurd: Melo zegt het")
      _ = s.verwerk(.klaarMetSpreken(nu: 5))
      kijk(s.stand == .luistert, "en luistert weer")
    }

    // 6. Fouten, onderbrekingen en de route.
    for r in [S.Reden.geenMicrofoon, .herkennerWeg, .onderbroken, .geenTaal, .knop, .startFout, .kleinModel, .kaartTik, .herstartMislukt, .gezegd] {
      var s = luisterend()
      kijk(s.verwerk(.stop(r)) == [.zwijg, .stopAlles(r)] && s.stand == .uit, "stop \(r): alles uit")
      kijk(s.verwerk(.stop(r)).isEmpty, "stop \(r) twee keer: één keer opruimen")
    }
    do {
      var s = S()
      _ = s.verwerk(.begin(nu: 0))
      kijk(s.verwerk(.stop(.geenMicrofoon)) == [.zwijg, .stopAlles(.geenMicrofoon)], "geen microfoon tijdens het starten: stopt")
      kijk(s.verwerk(.microAan(nu: 1)).isEmpty && s.stand == .uit, "een late microAan na stoppen doet niets")
      kijk(s.verwerk(.begin(nu: 2)) == [.startMicro], "daarna kan het opnieuw")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Vertel iets", nu: 1)); _ = klok(&s, van: 1.2, tot: 3)
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "Een verhaal.", kaart: nil, nu: 3))
      kijk(s.verwerk(.routeWeg(nu: 4)) == [.zwijg, .herstartMicro, .wisGehoord] && s.stand == .luistert, "AirPods eruit tijdens spreken: zwijgen, microfoon opnieuw")
      kijk(s.verwerk(.routeWeg(nu: 5)) == [.herstartMicro] && s.stand == .luistert, "AirPods eruit tijdens luisteren: alleen de microfoon opnieuw")
    }
    do {
      var s = luisterend()
      _ = s.verwerk(.gehoord("Lampen uit", nu: 1)); _ = klok(&s, van: 1.2, tot: 3)
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "Lampen uit?", kaart: .janee, nu: 3))
      _ = s.verwerk(.routeWeg(nu: 3.5))
      kijk(s.stand == .wachtOpKaart && s.kaart == .janee, "route weg tijdens de kaartvraag: de kaart blijft wachten")
    }

    // 7. Ja en nee herkennen.
    for t in ["ja", "Ja.", "ja graag", "doe maar", "ja, zet erin", "prima", "oké", "yes", "yes please", "sure, go ahead", "ja bitte", "gerne", "ja doe maar"] {
      kijk(Spreekbeurt.janee(t) == true, "ja: \(t)")
    }
    for t in ["nee", "Nee.", "nee dank je", "laat maar", "niet doen", "no", "no thanks", "don't", "nein danke", "lieber nicht", "nee hoor", "nee, laat maar"] {
      kijk(Spreekbeurt.janee(t) == false, "nee: \(t)")
    }
    for t in ["ja maar hoe laat gaat de trein", "wat is het weer morgen", "yes and also book a table", "ik weet het niet zeker", "doe de lampen uit", "nee wacht zet hem op vrijdag", ""] {
      kijk(Spreekbeurt.janee(t) == nil, "geen ja of nee: \(t)")
    }
    for t in ["eh", "hm", "", "  ", "a", "ehm uh"] { kijk(!Spreekbeurt.bruikbaar(t), "niet bruikbaar: \"\(t)\"") }
    for t in ["ok", "hoi", "eh hoe laat is het"] { kijk(Spreekbeurt.bruikbaar(t), "bruikbaar: \(t)") }

    // 9. Scherm uit (af-schermuit, 8 nov, SPRAAK-SCHERM-UIT.md): doorgaan, of stoppen met een gesproken zin.
    do {
      // Doorgaan in elke stand van het gesprek, zonder iets te zeggen (instelling uit, standaard).
      var s = luisterend()
      kijk(s.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: false, nu: 1)).isEmpty && s.stand == .luistert, "scherm uit tijdens luisteren: loopt door, zegt niets")
      _ = s.verwerk(.gehoord("Hoe laat is het", nu: 2))
      kijk(gestuurd(klok(&s, van: 2.2, tot: 3.6)) == ["Hoe laat is het"], "met het scherm uit gaat de vraag gewoon weg")
      kijk(s.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: false, nu: 4)).isEmpty && s.stand == .denkt, "scherm uit tijdens denken: loopt door")
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "Het is 10:15.", kaart: nil, nu: 5))
      kijk(s.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: true, nu: 5.5)).isEmpty && s.stand == .spreekt, "scherm uit tijdens spreken: Melo leest gewoon verder, ook met de zin aan")
      kijk(s.verwerk(.klaarMetSpreken(nu: 7)) == [.wisGehoord] && s.stand == .luistert, "en luistert daarna weer")
      kijk(klok(&s, van: 7.2, tot: 36.8).isEmpty, "29,6 s stil met het scherm uit: nog aan")
      kijk(klok(&s, van: 37, tot: 37.2) == [.zwijg, .stopAlles(.stilte)], "30 s stil met het scherm uit: stopt")
      kijk(S.Reden.stilte.gesproken, "de stopzin na 30 s wordt uitgesproken")
    }
    do {
      // Met een kaart die op ja of nee wacht: doorgaan, ja zeggen kan met het scherm uit.
      var s = luisterend()
      _ = s.verwerk(.gehoord("Zet morgen tandarts in mijn agenda", nu: 1)); _ = klok(&s, van: 1.2, tot: 3)
      _ = s.verwerk(.antwoord(beurt: 1, tekst: "Zal ik het doen?", kaart: .janee, nu: 3))
      _ = s.verwerk(.klaarMetSpreken(nu: 5))
      kijk(s.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: false, nu: 6)).isEmpty && s.stand == .wachtOpKaart, "scherm uit met een ja/nee-kaart: loopt door")
      _ = s.verwerk(.gehoord("ja", nu: 7))
      kijk(klok(&s, van: 7.2, tot: 8.2).contains(.kaart(ja: true, beurt: 2)), "ja met het scherm uit: de kaart gaat één keer")
    }
    do {
      // Het kleine model (MLX): de GPU is dicht in de achtergrond. Stoppen, in elke stand, met een gesproken zin.
      for stap in 0..<3 {
        var s = luisterend()
        if stap > 0 { _ = s.verwerk(.gehoord("Vraag", nu: 1)); _ = klok(&s, van: 1.2, tot: 3) }
        if stap > 1 { _ = s.verwerk(.antwoord(beurt: 1, tekst: "Antwoord.", kaart: nil, nu: 3.5)) }
        let st = s.stand
        kijk(s.verwerk(.achtergrond(kleinModel: true, tikNodig: false, zin: false, nu: 4)) == [.zwijg, .stopAlles(.kleinModel)] && s.stand == .uit, "klein model, scherm uit tijdens \(st): stopt")
      }
      kijk(S.Reden.kleinModel.gesproken, "klein model: de zin wordt uitgesproken")
      var s = luisterend()
      kijk(s.verwerk(.achtergrond(kleinModel: true, tikNodig: true, zin: true, nu: 1)) == [.zwijg, .stopAlles(.kleinModel)], "klein model gaat voor de kaart en de zin")
    }
    do {
      // Een mail die je zelf verstuurt: met het scherm uit kun je niet tikken. Stoppen met een zin.
      var s = luisterend()
      kijk(s.verwerk(.achtergrond(kleinModel: false, tikNodig: true, zin: false, nu: 1)) == [.zwijg, .stopAlles(.kaartTik)], "mail klaar, scherm uit: stopt")
      var t = luisterend()
      _ = t.verwerk(.gehoord("Schrijf een mail aan Noor", nu: 1)); _ = klok(&t, van: 1.2, tot: 3)
      _ = t.verwerk(.antwoord(beurt: 1, tekst: "De mail staat klaar.", kaart: .alleenTik, nu: 3))
      kijk(t.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: false, nu: 4)) == [.zwijg, .stopAlles(.kaartTik)], "terwijl Melo zegt dat de mail klaarstaat, scherm uit: stopt")
      kijk(S.Reden.kaartTik.gesproken, "mail: de zin wordt uitgesproken")
    }
    do {
      // De microfoon was nog aan het starten: een opname begint alleen in de voorgrond.
      var s = S()
      _ = s.verwerk(.begin(nu: 0))
      kijk(s.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: false, nu: 0.5)) == [.zwijg, .stopAlles(.herstartMislukt)], "scherm uit tijdens het starten: stopt")
      kijk(s.verwerk(.microAan(nu: 1)).isEmpty && s.stand == .uit, "een late microAan daarna doet niets")
      var u = S()
      kijk(u.verwerk(.achtergrond(kleinModel: true, tikNodig: true, zin: true, nu: 0)).isEmpty, "geen gesprek: scherm uit doet niets")
    }
    do {
      // Herstart na AirPods eruit mislukt met het scherm uit: stoppen met een zin.
      var s = luisterend()
      kijk(s.verwerk(.routeWeg(nu: 1)) == [.herstartMicro], "AirPods eruit: microfoon opnieuw")
      kijk(s.verwerk(.stop(.herstartMislukt)) == [.zwijg, .stopAlles(.herstartMislukt)] && s.stand == .uit, "herstart mislukt: stopt")
      kijk(S.Reden.herstartMislukt.gesproken, "herstart mislukt: de zin wordt uitgesproken (de motor is weg, dus de losse stem)")
      for r in [S.Reden.knop, .geenMicrofoon, .geenTaal, .herkennerWeg, .onderbroken, .startFout] {
        kijk(!r.gesproken, "\(r): alleen de zin onder de invoer (je hebt het scherm voor je, of er belt iemand)")
      }
    }
    do {
      // "Ik luister verder": alleen met de instelling aan, alleen als Melo stil luistert, één keer per gesprek.
      var s = luisterend()
      kijk(s.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: true, nu: 1)) == [.wisGehoord, .zeg(.luisterVerder)] && s.stand == .spreekt, "zin aan, scherm uit tijdens luisteren: Melo zegt het")
      _ = s.verwerk(.klaarMetSpreken(nu: 3))
      kijk(s.stand == .luistert, "en luistert daarna")
      kijk(s.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: true, nu: 5)).isEmpty, "tweede keer vergrendelen: niet nog eens")
      _ = s.verwerk(.stop(.knop)); _ = s.verwerk(.begin(nu: 10)); _ = s.verwerk(.microAan(nu: 10))
      kijk(s.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: true, nu: 11)) == [.wisGehoord, .zeg(.luisterVerder)], "nieuw gesprek: weer één keer")
      var t = luisterend()
      _ = t.verwerk(.gehoord("Hoe laat", nu: 1))
      kijk(t.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: true, nu: 1.2)).isEmpty && t.gehoord == "Hoe laat", "je bent aan het praten: niets zeggen, je zin blijft")
      var u = luisterend()
      kijk(u.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: false, nu: 1)).isEmpty && !u.slotGezegd, "zin uit (standaard): niets")
    }
    do {
      // "Stop" zeggen: het gesprek stopt (de snelste manier met het scherm uit).
      var s = luisterend()
      _ = s.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: false, nu: 0.5))
      _ = s.verwerk(.gehoord("stop", nu: 1))
      kijk(klok(&s, van: 1.2, tot: 2.2).isEmpty, "\"stop\", 1,2 s stil: nog niet (misschien zeg je meer)")
      let e = klok(&s, van: 2.4, tot: 2.6)
      kijk(e == [.zwijg, .stopAlles(.gezegd)] && s.stand == .uit, "\"stop\", 1,4 s stil: gesprek stopt")
      kijk(S.Reden.gezegd.gesproken, "Melo zegt \"Oké, ik stop\"")
      var t = luisterend()
      _ = t.verwerk(.gehoord("stop", nu: 1)); _ = t.verwerk(.gehoord("stop de wekker", nu: 1.5))
      kijk(gestuurd(klok(&t, van: 1.6, tot: 3.2)) == ["stop de wekker"] && t.stand == .denkt, "\"stop de wekker\" is een vraag")
      // Terwijl Melo spreekt is "stop" alleen zwijgen.
      var u = luisterend()
      _ = u.verwerk(.gehoord("Vertel iets", nu: 1)); _ = klok(&u, van: 1.2, tot: 3)
      _ = u.verwerk(.antwoord(beurt: 1, tekst: "Een lang verhaal over Utrecht.", kaart: nil, nu: 3))
      kijk(u.verwerk(.gehoord("stop", nu: 4)) == [.zwijg, .wisGehoord] && u.stand == .luistert && u.gehoord.isEmpty, "\"stop\" terwijl Melo spreekt: zwijgen en luisteren")
      kijk(klok(&u, van: 4.2, tot: 8).isEmpty && u.stand == .luistert, "en het gesprek loopt door")
      // Op een kaart blijft "stop" een nee.
      var k = luisterend()
      _ = k.verwerk(.gehoord("Doe de lampen uit", nu: 1)); _ = klok(&k, van: 1.2, tot: 3)
      _ = k.verwerk(.antwoord(beurt: 1, tekst: "", kaart: .janee, nu: 3))
      _ = k.verwerk(.gehoord("stop", nu: 4))
      kijk(klok(&k, van: 4.2, tot: 5.2).contains(.kaart(ja: false, beurt: 2)), "\"stop\" op een kaart: nee, niets uitgevoerd")
    }
    for t in ["stop", "stop maar", "oké doei", "stop het gesprek", "bye", "tschüss", "Stop!"] { kijk(Spreekbeurt.stopZin(t), "stopt: \(t)") }
    for t in ["stop de wekker", "hoe stop ik met roken", "wanneer stopt de trein", "doei zeggen in het Frans", "", "stop stop stop stop stop"] { kijk(!Spreekbeurt.stopZin(t), "geen stop: \(t)") }

    // 10. rateLimited van Foundation Models (Gedeeld/Modelgrens.swift): een eigen zin, niet "Sluit Melo".
    do {
      let grens = LanguageModelSession.GenerationError.rateLimited(.init(debugDescription: "toets"))
      kijk(Modelgrens.teVaak(grens), "rateLimited: herkend")
      kijk(!Modelgrens.teVaak(LanguageModelSession.GenerationError.guardrailViolation(.init(debugDescription: "toets"))), "weigering is geen rateLimited")
      kijk(!Modelgrens.teVaak(LanguageModelSession.GenerationError.exceededContextWindowSize(.init(debugDescription: "toets"))), "te lang gesprek is geen rateLimited")
      kijk(!Modelgrens.teVaak(CancellationError()), "gestopt is geen rateLimited")
      let zin = Modelgrens.zin
      kijk(!zin.contains("Sluit Melo") && zin.contains("wakker"), "de zin zegt wat je moet doen: iPhone wakker maken")
      // In het gesprek: het antwoord is die zin. Melo leest hem voor en luistert weer.
      var s = luisterend()
      _ = s.verwerk(.achtergrond(kleinModel: false, tikNodig: false, zin: false, nu: 0.5))
      _ = s.verwerk(.gehoord("Hoe laat is het in Tokio", nu: 1)); _ = klok(&s, van: 1.2, tot: 3)
      kijk(s.verwerk(.antwoord(beurt: 1, tekst: zin, kaart: nil, nu: 3)) == [.spreek(zin)] && s.stand == .spreekt, "rateLimited met het scherm uit: Melo zegt de zin")
      _ = s.verwerk(.klaarMetSpreken(nu: 8))
      kijk(s.stand == .luistert, "en luistert weer (wakker maken en opnieuw vragen kan)")
    }

    // 8. De stem: de beste die er staat (Gedeeld/Stem.swift).
    do {
      typealias K = Stem.Kandidaat
      let alle = [
        K(id: "nl.compact.Xander", taal: "nl-NL", kwaliteit: 1), K(id: "nl.compact.Ellen", taal: "nl-BE", kwaliteit: 1),
        K(id: "nl.enhanced.Ellen", taal: "nl-BE", kwaliteit: 2), K(id: "nl.enhanced.Claire", taal: "nl-NL", kwaliteit: 2),
        K(id: "en.premium.Zoe", taal: "en-US", kwaliteit: 3), K(id: "en.premium.Bubbles", taal: "en-US", kwaliteit: 3, gek: true),
        K(id: "en.premium.Mij", taal: "en-US", kwaliteit: 3, persoonlijk: true), K(id: "en.compact.Daniel", taal: "en-GB", kwaliteit: 1),
        K(id: "de.compact.Anna", taal: "de-DE", kwaliteit: 1),
      ]
      kijk(Stem.kies(alle, taal: "nl")?.id == "nl.enhanced.Claire", "nl: verbeterd uit Nederland vóór verbeterd uit België en compact")
      kijk(Stem.kies(alle, taal: "nl-BE")?.id == "nl.enhanced.Ellen", "nl-BE: dan de Belgische")
      kijk(Stem.kies(alle.filter { $0.kwaliteit == 1 }, taal: "nl")?.id == "nl.compact.Xander", "alleen compact: Xander (nl-NL)")
      kijk(Stem.kies(alle, taal: "en-US")?.id == "en.premium.Zoe", "en: premium, nooit een gekke of persoonlijke stem")
      kijk(Stem.kies(alle.filter { !$0.id.contains("Zoe") }, taal: "en")?.id == "en.compact.Daniel", "geen gewone premium: niet Bubbles of je eigen stem")
      kijk(Stem.kies(alle, taal: "fr") == nil, "geen Franse stem: nil (iOS kiest)")
      // 9 nov: in het Engels en Duits koos Melo "Eddy" (Eloquence), die op naam vóór Samantha kwam.
      let mac = [
        K(id: "com.apple.eloquence.en-US.Eddy", taal: "en-US", kwaliteit: 1, soort: Stem.soort("com.apple.eloquence.en-US.Eddy")),
        K(id: "com.apple.speech.synthesis.voice.Fred", taal: "en-US", kwaliteit: 1, soort: Stem.soort("com.apple.speech.synthesis.voice.Fred")),
        K(id: "com.apple.voice.super-compact.en-GB.Daniel", taal: "en-GB", kwaliteit: 1, soort: Stem.soort("com.apple.voice.super-compact.en-GB.Daniel")),
        K(id: "com.apple.voice.compact.en-US.Samantha", taal: "en-US", kwaliteit: 1, soort: Stem.soort("com.apple.voice.compact.en-US.Samantha"), standaard: true),
        K(id: "com.apple.eloquence.de-DE.Eddy", taal: "de-DE", kwaliteit: 1, soort: 0),
        K(id: "com.apple.voice.compact.de-DE.Anna", taal: "de-DE", kwaliteit: 1, soort: 2, standaard: true),
      ]
      kijk(Stem.kies(mac, taal: "en")?.id == "com.apple.voice.compact.en-US.Samantha", "en: Samantha, niet Eddy (Eloquence) of Fred")
      kijk(Stem.kies(mac, taal: "de")?.id == "com.apple.voice.compact.de-DE.Anna", "de: Anna, niet Eddy")
      kijk(Stem.kies(mac.filter { $0.id.contains("Eddy") || $0.id.contains("Daniel") }, taal: "en")?.id == "com.apple.voice.super-compact.en-GB.Daniel", "super-compact Daniel gaat nog vóór Eloquence")
      kijk(Stem.kies(mac + [K(id: "com.apple.voice.enhanced.en-US.Evan", taal: "en-US", kwaliteit: 2)], taal: "en")?.id == "com.apple.voice.enhanced.en-US.Evan", "een verbeterde stem gaat vóór de standaard")
      // Zelf gekozen in Instellingen › Stem (9 nov): bewaard per taal, "Automatisch" wist hem.
      let oud = Stem.keuze("nl")
      Stem.kies("com.apple.voice.compact.nl-BE.Ellen", taal: "nl-NL")
      kijk(Stem.keuze("nl") == "com.apple.voice.compact.nl-BE.Ellen" && Stem.keuze("en") == nil, "keuze bewaard per taal (nl), niet voor en")
      Stem.kies(nil, taal: "nl")
      kijk(Stem.keuze("nl") == nil, "Automatisch: keuze weg")
      if let oud { Stem.kies(oud, taal: "nl") }
    }

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
