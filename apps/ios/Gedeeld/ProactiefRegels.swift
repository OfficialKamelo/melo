// Melo meldt zich uit zichzelf (8 nov 2026): de dagstart in de ochtend en de regenmelding. Hier alleen de regels, zonder
// agenda, weer of meldingen, zodat toets-proactief.sh ze op de Mac kan nakijken. Wat de app ermee doet: App/Proactief.swift.
// Vlucht volgen staat apart in Gedeeld/Vlucht.swift.
import Foundation

enum Dagstart {
  struct Afspraak: Equatable, Sendable { var titel: String; var begin: Date; var eind: Date; var heleDag = false; var plek = "" }
  struct Herinnering: Equatable, Sendable { var titel: String; var tijd: Date? }
  struct DagWeer: Equatable, Sendable { var laag: Double; var hoog: Double; var regen: Double; var soort: String; var opgehaald: Date }
  /// `van`, `aan`, `voor`: alleen bij de trein van thuis naar je werk (keuze 5, 8 nov): vanaf welk station, wanneer je er bent,
  /// en voor welke afspraak.
  struct Trein: Equatable, Sendable { var vertrek: Date; var naar: String; var spoor: String; var vertraging: Int; var van = ""; var aan: Date? = nil; var voor: String? = nil }
  struct Inhoud: Equatable, Sendable { var titel: String; var tekst: String }

  /// Weer dat ouder is dan dit (op het moment van de melding) gaat niet mee: dan zou de melding om 7:30 het weer van gisteravond tonen.
  static let weerHooguitOud: TimeInterval = 3 * 3600
  /// Wekte iOS de app niet op tijd en stond er geen melding klaar: tot zo lang na het moment stuurt Melo hem alsnog.
  static let telaat: TimeInterval = 2 * 3600

  static func sleutel(_ d: Date, kal: Calendar = .current) -> String {
    let c = kal.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
  }

  /// Het moment op die dag, in de tijdzone van het toestel. Op de dag van de zomertijd bestaat 02:30 niet; 7:30 altijd.
  static func moment(op dag: Date, uur: Int, minuut: Int, kal: Calendar = .current) -> Date? {
    kal.date(bySettingHour: uur, minute: minuut, second: 0, of: kal.startOfDay(for: dag))
  }

  enum Actie: Equatable, Sendable {
    /// De melding (opnieuw) klaarzetten voor dat moment; een melding voor dezelfde dag wordt vervangen.
    case plan(dag: Date, om: Date)
    /// Het moment is voorbij en er ging nog niets: nu sturen.
    case nuSturen(dag: Date)
  }

  /// Wat nu te doen. `gepland`: per dag het moment waarop een melding klaarstond (die is dus al afgegaan als dat moment
  /// voorbij is). `overgeslagen`: dagen zonder iets te melden. Zo komt er hooguit één dagstart per dag.
  static func actie(nu: Date, uur: Int, minuut: Int, gepland: [String: Date], overgeslagen: Set<String>, kal: Calendar = .current) -> Actie? {
    let vandaag = kal.startOfDay(for: nu), d = sleutel(vandaag, kal: kal)
    guard let m = moment(op: vandaag, uur: uur, minuut: minuut, kal: kal) else { return nil }
    if nu < m { return .plan(dag: vandaag, om: m) }
    let gedaan = (gepland[d].map { $0 <= nu } ?? false) || overgeslagen.contains(d)
    if !gedaan && nu < m.addingTimeInterval(telaat) { return .nuSturen(dag: vandaag) }
    guard let morgen = kal.date(byAdding: .day, value: 1, to: vandaag), let m2 = moment(op: morgen, uur: uur, minuut: minuut, kal: kal) else { return nil }
    return .plan(dag: morgen, om: m2)
  }

  static func weerVers(_ w: DagWeer, voor moment: Date) -> Bool {
    moment.timeIntervalSince(w.opgehaald) <= weerHooguitOud && w.opgehaald.timeIntervalSince(moment) <= 12 * 3600
  }

  /// Iets om over het weer te zeggen, ook als de agenda leeg is: regen, vorst of hitte.
  static func weerMeldenswaard(_ w: DagWeer) -> Bool { w.regen >= 0.5 || w.laag <= 0 || w.hoog >= 28 }

  static func hhmm(_ d: Date, kal: Calendar = .current) -> String {
    let c = kal.dateComponents([.hour, .minute], from: d)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
  }
  /// "07:30" uit uur en minuut.
  static func hhmmKlok(_ uur: Int, _ minuut: Int) -> String { String(format: "%02d:%02d", uur, minuut) }
  private static func graden(_ c: Double) -> String { "\(Int(c.rounded()))°" }
  /// Namen van herinneringen voor de melding: leeg weg, "HerinneringHerinnering" (een titel twee keer achter elkaar) één keer,
  /// en een titel die alleen "Herinnering"/"Reminder"/"Erinnerung" is telt niet als naam. Dubbele namen één keer.
  static func schoneTitels(_ titels: [String]) -> [String] {
    let leeg: Set<String> = ["herinnering", "reminder", "erinnerung", "nieuwe herinnering", "new reminder", "neue erinnerung"]
    var gezien = Set<String>(), uit: [String] = []
    for t0 in titels {
      var t = t0.trimmingCharacters(in: .whitespacesAndNewlines)
      // Een titel die uit twee keer hetzelfde stuk bestaat ("HerinneringHerinnering", "Bel mamBel mam").
      if t.count >= 4, t.count % 2 == 0 {
        let helft = t.index(t.startIndex, offsetBy: t.count / 2)
        if t[..<helft] == t[helft...] { t = String(t[..<helft]).trimmingCharacters(in: .whitespaces) }
      }
      let k = t.lowercased()
      guard !t.isEmpty, !leeg.contains(k), gezien.insert(k).inserted else { continue }
      uit.append(t)
    }
    return uit
  }

  /// De melding. Nil: niets te melden (lege agenda, geen herinneringen, geen trein of vlucht, gewoon weer); dan geen melding.
  /// `om`: het moment van de melding (weer dat ouder is dan 3 uur gaat niet mee).
  /// Je ochtend (18 nov): `mail` en `pakketten` erbij (Gedeeld/Ochtend.swift). `agenda` false: het deel Agenda staat uit,
  /// dan ook geen "Geen afspraken.".
  static func inhoud(om: Date, afspraken: [Afspraak], herinneringen: [Herinnering], weer: DagWeer?, trein: Trein?, vluchten: [String],
                     mail: [Ochtend.Mail] = [], pakketten: [Ochtend.Pakket] = [], agenda: Bool = true, kal: Calendar = .current) -> Inhoud? {
    let w = weer.flatMap { weerVers($0, voor: om) ? $0 : nil }
    guard !afspraken.isEmpty || !herinneringen.isEmpty || trein != nil || !vluchten.isEmpty || !mail.isEmpty || !pakketten.isEmpty
            || (w.map(weerMeldenswaard) ?? false) else { return nil }
    var regels: [String] = []
    let tijd = afspraken.filter { !$0.heleDag }.sorted { $0.begin < $1.begin }, heel = afspraken.filter(\.heleDag)
    let n = afspraken.count
    if n == 0 { if agenda { regels.append(L("Geen afspraken.", "No events.", "Keine Termine.")) } }
    else {
      var s = L("\(n) \(n == 1 ? "afspraak" : "afspraken").", "\(n) \(n == 1 ? "event" : "events").", "\(n) \(n == 1 ? "Termin" : "Termine").")
      // De eerste die nog komt; is alles al begonnen, dan de eerste van de dag.
      if let e = tijd.first(where: { $0.begin >= om }) ?? tijd.first {
        s += " " + L("Eerst \(hhmm(e.begin, kal: kal)) \(e.titel)", "First \(hhmm(e.begin, kal: kal)) \(e.titel)", "Zuerst \(hhmm(e.begin, kal: kal)) \(e.titel)")
        if !e.plek.isEmpty { s += L(" (\(kort(e.plek)))", " (\(kort(e.plek)))", " (\(kort(e.plek)))") }
        s += "."
      }
      if let h = heel.first { s += " " + L("Hele dag: \(h.titel).", "All day: \(h.titel).", "Ganztägig: \(h.titel).") }
      regels.append(s)
    }
    if !herinneringen.isEmpty {
      // 23 nov: "Herinneringen: Praktijkexamen auto, HerinneringHerinnering." Lege titels, een titel die zichzelf herhaalt
      // en het woord "Herinnering" alleen tellen niet als naam (ProactiefRegels.schoneTitels).
      let schoon = Self.schoneTitels(herinneringen.map(\.titel))
      let namen = Array(schoon.prefix(2)), rest = herinneringen.count - namen.count
      let lijst = namen.joined(separator: ", ") + (rest > 0 ? L(" en \(rest) meer", " and \(rest) more", " und \(rest) weitere") : "")
      regels.append(L("Herinneringen: \(lijst).", "Reminders: \(lijst).", "Erinnerungen: \(lijst)."))
    }
    if let m = Ochtend.mailRegel(mail) { regels.append(m) }
    if let p = Ochtend.pakketRegel(pakketten) { regels.append(p) }
    if let w {
      let r = Int((w.regen * 10).rounded()) * 10
      regels.append(L("\(graden(w.laag)) tot \(graden(w.hoog)), \(w.soort), \(r)% kans op regen (Apple Weer, \(hhmm(w.opgehaald, kal: kal))).",
                      "\(graden(w.laag)) to \(graden(w.hoog)), \(w.soort), \(r)% chance of rain (Apple Weather, \(hhmm(w.opgehaald, kal: kal))).",
                      "\(graden(w.laag)) bis \(graden(w.hoog)), \(w.soort), \(r)% Regenwahrscheinlichkeit (Apple Wetter, \(hhmm(w.opgehaald, kal: kal)))."))
    }
    if let t = trein, !t.van.isEmpty {
      // Van thuis naar je werk (keuze 5): "Trein naar je werk: 08:04 van Utrecht Centraal, spoor 5, aan 08:31 (voor 09:00 Overleg)."
      let laat = t.vertraging > 0 ? " (+\(t.vertraging))" : ""
      let spoor = t.spoor.isEmpty ? "" : L(", spoor \(t.spoor)", ", platform \(t.spoor)", ", Gleis \(t.spoor)")
      let aan = t.aan.map { L(", aan \(hhmm($0, kal: kal))", ", arrives \(hhmm($0, kal: kal))", ", an \(hhmm($0, kal: kal))") } ?? ""
      let voor = t.voor.map { L(" (voor \($0))", " (before \($0))", " (vor \($0))") } ?? ""
      regels.append(L("Trein naar je werk: \(hhmm(t.vertrek, kal: kal))\(laat) van \(t.van)\(spoor)\(aan)\(voor).",
                      "Train to work: \(hhmm(t.vertrek, kal: kal))\(laat) from \(t.van)\(spoor)\(aan)\(voor).",
                      "Zug zur Arbeit: \(hhmm(t.vertrek, kal: kal))\(laat) ab \(t.van)\(spoor)\(aan)\(voor)."))
    } else if let t = trein {
      let laat = t.vertraging > 0 ? " (+\(t.vertraging))" : ""
      regels.append(L("Trein \(hhmm(t.vertrek, kal: kal))\(laat) naar \(t.naar), spoor \(t.spoor).", "Train \(hhmm(t.vertrek, kal: kal))\(laat) to \(t.naar), platform \(t.spoor).", "Zug \(hhmm(t.vertrek, kal: kal))\(laat) nach \(t.naar), Gleis \(t.spoor)."))
    }
    for v in vluchten.prefix(2) { regels.append(v) }
    return Inhoud(titel: L("Je ochtend", "Your morning", "Dein Morgen"), tekst: regels.joined(separator: "\n"))
  }

  /// "Stationsplein 1, 3511 ED Utrecht, Nederland" → "Stationsplein 1": de melding blijft kort.
  static func kort(_ plek: String) -> String {
    let eerste = plek.split(whereSeparator: { $0 == "," || $0 == "\n" }).first.map(String.init) ?? plek
    return String(eerste.trimmingCharacters(in: .whitespaces).prefix(40))
  }
}

extension Dagstart {
  /// Keuze 5 van de maker (8 nov): welke trein van thuis naar je werk de dagstart noemt. Alleen op werkdagen (maandag tot en met
  /// vrijdag). Is er een afspraak tussen 06:00 en 12:00 die niet online of thuis is (geen Teams, Zoom, link, "thuis"), dan de
  /// laatste trein die 10 minuten ervoor aankomt; NS wordt gevraagd vanaf 90 minuten ervoor. Anders de eerste trein vanaf je
  /// gewone vertrektijd. `vanaf`: de tijd voor NS (dateTime).
  struct TreinPlan: Equatable, Sendable { var vanaf: Date; var aankomstVoor: Date?; var vertrekNa: Date?; var afspraak: String? }
  static func treinPlan(dag: Date, afspraken: [Afspraak], gewoonUur: Int, gewoonMinuut: Int, kal: Calendar = .current) -> TreinPlan? {
    let wd = kal.component(.weekday, from: dag)
    guard wd != 1 && wd != 7 else { return nil }
    let begin = kal.startOfDay(for: dag)
    guard let zes = kal.date(bySettingHour: 6, minute: 0, second: 0, of: begin), let twaalf = kal.date(bySettingHour: 12, minute: 0, second: 0, of: begin) else { return nil }
    let eerste = afspraken.filter { a in
      let t = a.plek + " " + a.titel
      return !a.heleDag && a.begin >= zes && a.begin <= twaalf && Regenmelding.online.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) == nil
    }.min { $0.begin < $1.begin }
    if let e = eerste {
      let voor = e.begin.addingTimeInterval(-10 * 60)
      return TreinPlan(vanaf: e.begin.addingTimeInterval(-90 * 60), aankomstVoor: voor, vertrekNa: nil, afspraak: "\(hhmm(e.begin, kal: kal)) \(e.titel)")
    }
    guard let g = kal.date(bySettingHour: gewoonUur, minute: gewoonMinuut, second: 0, of: begin) else { return nil }
    return TreinPlan(vanaf: g, aankomstVoor: nil, vertrekNa: g, afspraak: nil)
  }

  /// Uit wat NS gaf: de rit die past bij het plan. Een rit die niet rijdt telt niet. Nil: geen passende rit (dan geen regel).
  /// `na`: het moment van de melding; een trein die dan al weg is, telt niet.
  static func kiesRit(_ ritten: [TreinRit], _ p: TreinPlan, na: Date = .distantPast) -> TreinRit? {
    let rijden = ritten.filter { !$0.vervalt && $0.van >= na }
    if let a = p.aankomstVoor { return rijden.filter { $0.aan <= a }.max { $0.aan < $1.aan } }
    if let v = p.vertrekNa { return rijden.filter { $0.van >= v }.min { $0.van < $1.van } }
    return nil
  }

  /// Keuze 4 van de maker (8 nov): de dagstart is de enige ochtendfunctie. Een taak die elke dag je dag van vandaag geeft
  /// ("Je dag" uit Taken, of "geef me elke ochtend een dagoverzicht" in de chat) wordt de dagstart. "Klaar voor morgen"
  /// (vanaf 1, 's avonds) en een overzicht één keer per week blijven taken.
  static func wordtDagstart(overzicht: Bool, vanaf: Int, dagelijks: Bool) -> Bool { overzicht && vanaf == 0 && dagelijks }

  /// Een taak zoals de omzetting hem nodig heeft (Taak zelf staat in App/Taken.swift).
  struct TaakKort: Equatable, Sendable { var id: UUID; var overzicht: Bool; var vanaf: Int; var dagelijks: Bool; var uur: Int; var minuut: Int }
  /// Wat de eenmalige omzetting doet: deze taken weg, de dagstart aan op deze tijd. `wasAl`: de dagstart stond al aan; dan
  /// blijft zijn eigen tijd (die koos je in Instellingen › Meldingen).
  struct Omzetting: Equatable, Sendable { var weg: [UUID]; var uur: Int; var minuut: Int; var wasAl: Bool }

  /// Bij de eerste start na deze bouw: bestaande "Je dag"-taken worden de dagstart. Nil: niets om te zetten. Meer dan één:
  /// allemaal weg, de vroegste tijd telt.
  static func omzetting(_ taken: [TaakKort], dagstartAan: Bool, uur: Int, minuut: Int) -> Omzetting? {
    let je = taken.filter { wordtDagstart(overzicht: $0.overzicht, vanaf: $0.vanaf, dagelijks: $0.dagelijks) }
    guard let eerste = je.min(by: { $0.uur * 60 + $0.minuut < $1.uur * 60 + $1.minuut }) else { return nil }
    if dagstartAan { return Omzetting(weg: je.map(\.id), uur: uur, minuut: minuut, wasAl: true) }
    return Omzetting(weg: je.map(\.id), uur: eerste.uur, minuut: eerste.minuut, wasAl: false)
  }

  /// De eenmalige zin in Taken na de omzetting.
  static func omzetBericht(_ o: Omzetting) -> String {
    let t = String(format: "%02d:%02d", o.uur, o.minuut)
    return o.wasAl
      ? L("Je taak ‘Je dag’ is weg: je dagstart om \(t) meldt je dag al. Aanpassen kan bij Instellingen › Meldingen.",
          "Your ‘Your day’ task is gone: your morning summary at \(t) already shows your day. Change it in Settings › Notifications.",
          "Deine Aufgabe ‚Dein Tag‘ ist weg: dein Tagesstart um \(t) zeigt deinen Tag schon. Ändern unter Einstellungen › Mitteilungen.")
      : L("Je taak ‘Je dag’ is nu je dagstart: elke ochtend om \(t) één melding met je afspraken, herinneringen en het weer. Aanpassen kan bij Instellingen › Meldingen.",
          "Your ‘Your day’ task is now your morning summary: one notification every morning at \(t) with your events, reminders and the weather. Change it in Settings › Notifications.",
          "Deine Aufgabe ‚Dein Tag‘ ist jetzt dein Tagesstart: jeden Morgen um \(t) eine Mitteilung mit Terminen, Erinnerungen und Wetter. Ändern unter Einstellungen › Mitteilungen.")
  }

  /// Een overzicht van vandaag dat een taak bleef (één keer per week, of eenmalig; elke dag wordt sinds keuze 4 de dagstart)
  /// en de dagstart melden allebei je dag. Staan ze binnen twee uur van elkaar, dan meldt alleen de dagstart; de taak doet haar
  /// werk wel (de uitkomst staat in Taken). 8 nov, "echt alles finetunen": anders kwamen er 's ochtends twee meldingen met
  /// hetzelfde. Blijft nodig voor die wekelijkse taken.
  static func taakIsDubbel(overzicht: Bool, vanaf: Int, uur: Int, minuut: Int, dagstartAan: Bool, dagstartUur: Int, dagstartMinuut: Int) -> Bool {
    guard overzicht, vanaf == 0, dagstartAan else { return false }
    return abs((uur * 60 + minuut) - (dagstartUur * 60 + dagstartMinuut)) <= 120
  }
}

enum Regenmelding {
  typealias Minuut = RegenTijd.Minuut
  typealias Uur = RegenTijd.Uur
  struct Afspraak: Equatable, Sendable { var titel: String; var begin: Date; var plek: String }
  enum Dagdeel: String, Sendable { case ochtend, middag, avond }

  /// 's Nachts (23:00–7:00) nooit.
  static func dagdeel(_ d: Date, kal: Calendar = .current) -> Dagdeel? {
    switch kal.component(.hour, from: d) {
    case 7..<12: .ochtend
    case 12..<18: .middag
    case 18..<23: .avond
    default: nil
    }
  }

  /// Wanneer de regen begint, binnen het uur. Nil als het nu al regent (dat zie je zelf) of als het droog blijft.
  /// Per minuut waar Apple dat heeft (Nederland wel); anders het eerstvolgende uur met 60% kans of meer.
  static func begin(nu: Date, minuten: [Minuut]?, uren: [Uur]) -> Date? {
    if let m = minuten?.filter({ $0.tijd >= nu.addingTimeInterval(-60) && $0.tijd <= nu.addingTimeInterval(3600) }), !m.isEmpty {
      let nat = { (x: Minuut) in x.mmPerUur >= 0.2 && x.kans >= 0.5 }
      if nat(m[0]) { return nil }
      return m.first(where: nat)?.tijd
    }
    let komend = uren.filter { $0.tijd > nu.addingTimeInterval(-1800) && $0.tijd <= nu.addingTimeInterval(3600) }.sorted { $0.tijd < $1.tijd }
    guard let eerste = komend.first else { return nil }
    if eerste.tijd <= nu && eerste.regen >= 0.6 { return nil }
    return komend.first { $0.tijd > nu && $0.regen >= 0.6 }?.tijd
  }

  static let online = try! NSRegularExpression(pattern: #"(?<!\p{L})(teams|zoom|meet|online|facetime|webex|skype|bellen|call|telefonisch|thuis|home|zuhause)(?!\p{L})|https?://"#, options: [.caseInsensitive])
  /// Een afspraak buiten de deur: met een plek die geen link of videogesprek is.
  static func buiten(_ a: Afspraak) -> Bool {
    let p = a.plek.trimmingCharacters(in: .whitespacesAndNewlines)
    return !p.isEmpty && online.firstMatch(in: p + " " + a.titel, range: NSRange((p + " " + a.titel).startIndex..., in: p + " " + a.titel)) == nil
  }

  /// De spits op werkdagen: 7:00–9:30 en 16:30–18:30. Dan fiets of loop je vaak, ook zonder afspraak.
  static func spits(_ d: Date, kal: Calendar = .current) -> Bool {
    let wd = kal.component(.weekday, from: d)
    guard wd != 1 && wd != 7 else { return false }
    let m = kal.component(.hour, from: d) * 60 + kal.component(.minute, from: d)
    return (420..<570).contains(m) || (990..<1110).contains(m)
  }

  /// Weer ouder dan dit is te oud om voor regen binnen het uur te waarschuwen.
  static let hooguitOud: TimeInterval = 30 * 60

  struct Besluit: Equatable, Sendable { var sleutel: String; var tekst: String }

  /// Wel of geen melding. Hooguit één per dagdeel (`gemeld`: sleutels als "2026-11-09-ochtend"), 's nachts nooit, alleen
  /// met vers weer, alleen als het binnen het uur gaat regenen, en alleen als het ertoe doet: een afspraak buiten de deur
  /// in de komende 2 uur, of de spits.
  /// `eind`: wanneer de bui weer ophoudt (RegenTijd.eind); dan zegt de melding ook hoe lang het regent (17 nov).
  static func beslis(nu: Date, begin: Date?, eind: Date? = nil, afspraken: [Afspraak], gemeld: Set<String>, opgehaald: Date, kal: Calendar = .current) -> Besluit? {
    guard let deel = dagdeel(nu, kal: kal), let begin else { return nil }
    let sleutel = Dagstart.sleutel(nu, kal: kal) + "-" + deel.rawValue
    guard !gemeld.contains(sleutel), nu.timeIntervalSince(opgehaald) <= hooguitOud else { return nil }
    let afspraak = afspraken.filter { buiten($0) && $0.begin >= nu.addingTimeInterval(-5 * 60) && $0.begin <= nu.addingTimeInterval(2 * 3600) }.min { $0.begin < $1.begin }
    guard afspraak != nil || spits(nu, kal: kal) else { return nil }
    let om = Dagstart.hhmm(begin, kal: kal), van = Dagstart.hhmm(opgehaald, kal: kal)
    let tot = RegenTijd.totZin(begin: begin, eind: eind, kal: kal)
    let tekst: String
    if let a = afspraak {
      let t = Dagstart.hhmm(a.begin, kal: kal)
      tekst = L("Rond \(om) gaat het regenen\(tot). Je hebt om \(t) \(a.titel) (\(Dagstart.kort(a.plek))): neem een paraplu mee. Apple Weer, \(van).",
                "Rain starts around \(om)\(tot). You have \(a.titel) at \(t) (\(Dagstart.kort(a.plek))): take an umbrella. Apple Weather, \(van).",
                "Gegen \(om) fängt es an zu regnen\(tot). Du hast um \(t) \(a.titel) (\(Dagstart.kort(a.plek))): nimm einen Schirm mit. Apple Wetter, \(van).")
    } else {
      tekst = L("Rond \(om) gaat het regenen waar je bent\(tot). Apple Weer, \(van).", "Rain starts around \(om) where you are\(tot). Apple Weather, \(van).", "Gegen \(om) fängt es an zu regnen, wo du bist\(tot). Apple Wetter, \(van).")
    }
    return Besluit(sleutel: sleutel, tekst: tekst)
  }
}

/// Wanneer het regent en hoe lang (17 nov: "ik wil dat melo weergeeft hoelang het gaat regenen", "en hij moet
/// accurater zijn"). Eerst per minuut (Apple heeft dat in Nederland voor het komende uur), daarna per uur. Een droog
/// gat korter dan 10 minuten telt niet als het eind van de bui. Los van WeatherKit, zodat de toets het kan nakijken.
enum RegenTijd {
  struct Minuut: Equatable, Sendable { var tijd: Date; var mmPerUur: Double; var kans: Double }
  struct Uur: Equatable, Sendable { var tijd: Date; var regen: Double }
  /// `eind` nil: na de verwachting nog nat (of langer dan Apple vooruit kijkt).
  struct Bui: Equatable, Sendable { var begin: Date; var eind: Date?; var nuAl: Bool }

  /// Nat per minuut: echte neerslag (0,1 mm per uur of meer) met minstens 40% kans. Per uur: 50% kans of meer.
  static func nat(_ m: Minuut) -> Bool { m.mmPerUur >= 0.1 && m.kans >= 0.4 }
  static func nat(_ u: Uur) -> Bool { u.regen >= 0.5 }
  /// Zo lang moet het droog blijven voor de bui voorbij is.
  static let droogGat: Int = 10

  /// De eerstvolgende bui binnen `binnen` (standaard 24 uur). Nil: droog.
  static func bui(nu: Date, minuten: [Minuut]?, uren: [Uur], binnen: TimeInterval = 24 * 3600) -> Bui? {
    let m = (minuten ?? []).filter { $0.tijd >= nu.addingTimeInterval(-60) }.sorted { $0.tijd < $1.tijd }
    let u = uren.filter { $0.tijd.addingTimeInterval(3600) > nu }.sorted { $0.tijd < $1.tijd }
    let mEind = m.last.map { $0.tijd.addingTimeInterval(60) }
    var begin: Date?
    if let i = m.firstIndex(where: nat) {
      begin = i == 0 ? nu : m[i].tijd
    } else if let mEind {
      // Het komende uur droog per minuut: daarna telt de uurverwachting.
      begin = u.first { $0.tijd.addingTimeInterval(3600) > mEind && nat($0) }.map { max($0.tijd, mEind) }
    } else {
      begin = u.first(where: nat).map { max($0.tijd, nu) }
    }
    guard let begin, begin.timeIntervalSince(nu) <= binnen else { return nil }
    return Bui(begin: begin, eind: eind(na: begin, minuten: m, uren: u), nuAl: begin <= nu)
  }

  /// Wanneer de bui die op `begin` loopt ophoudt. Nil: tot na de verwachting nat.
  static func eind(na begin: Date, minuten: [Minuut], uren: [Uur]) -> Date? {
    let m = minuten.filter { $0.tijd >= begin }.sorted { $0.tijd < $1.tijd }
    let u = uren.sorted { $0.tijd < $1.tijd }
    var vanaf = begin
    if !m.isEmpty {
      var i = 0
      while i < m.count {
        if nat(m[i]) { i += 1; continue }
        let droog = m[i...].prefix(while: { !nat($0) }).count
        if droog >= droogGat { return m[i].tijd }
        // Droog tot het eind van de minuten, maar korter dan het gat: het uur erna beslist.
        if i + droog == m.count {
          let na = m[m.count - 1].tijd.addingTimeInterval(60)
          if let uur = u.first(where: { $0.tijd.addingTimeInterval(3600) > na }), !nat(uur) { return m[i].tijd }
          vanaf = na
          break
        }
        i += droog
      }
      if i >= m.count { vanaf = m[m.count - 1].tijd.addingTimeInterval(60) }
    }
    // Per uur: het eerste droge uur vanaf `vanaf`.
    return u.first { $0.tijd.addingTimeInterval(3600) > vanaf && !nat($0) }.map { max($0.tijd, vanaf) }
  }

  /// "25 min", "1 uur", "1,5 uur", "5 uur".
  static func duur(_ s: TimeInterval) -> String {
    let min = Int((s / 60).rounded())
    if min < 55 {
      let n = max(5, Int((Double(min) / 5).rounded()) * 5)
      return L("\(n) min", "\(n) min", "\(n) Min.")
    }
    let half = Int((Double(min) / 30).rounded())
    if half % 2 == 0 {
      let h = half / 2
      return L("\(h) uur", h == 1 ? "1 hour" : "\(h) hours", h == 1 ? "1 Stunde" : "\(h) Stunden")
    }
    let h = half / 2
    return L("\(h),5 uur", "\(h).5 hours", "\(h),5 Stunden")
  }

  static func hhmm(_ d: Date, kal: Calendar = .current) -> String {
    let c = kal.dateComponents([.hour, .minute], from: d)
    return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
  }

  /// De regel op de weerkaart van vandaag. `lang` met hoe lang; `kort` als de kaart smal is. Geen regen vandaag: de soort.
  static func kaartRegel(_ b: Bui?, nu: Date, soort: String, kal: Calendar = .current) -> (lang: String, kort: String) {
    let s = soort.prefix(1).uppercased() + soort.dropFirst()
    guard let b, kal.isDate(b.begin, inSameDayAs: nu) else { return (s, s) }
    let eindVandaag = b.eind.flatMap { kal.isDate($0, inSameDayAs: nu) || $0 == kal.startOfDay(for: nu).addingTimeInterval(86400) ? $0 : nil }
    if b.nuAl {
      guard let e = eindVandaag else {
        let r = L("Regen de rest van de dag", "Rain for the rest of the day", "Regen für den Rest des Tages")
        return (r, r)
      }
      let kort = L("Regen tot \(hhmm(e, kal: kal))", "Rain until \(hhmm(e, kal: kal))", "Regen bis \(hhmm(e, kal: kal))")
      let d = duur(e.timeIntervalSince(nu))
      return (kort + L(" · nog \(d)", " · \(d) left", " · noch \(d)"), kort)
    }
    let van = hhmm(b.begin, kal: kal)
    guard let e = eindVandaag else {
      let r = L("Regen vanaf \(van)", "Rain from \(van)", "Regen ab \(van)")
      return (r, r)
    }
    let kort = L("Regen \(van)–\(hhmm(e, kal: kal))", "Rain \(van)–\(hhmm(e, kal: kal))", "Regen \(van)–\(hhmm(e, kal: kal))")
    return (kort + " · " + duur(e.timeIntervalSince(b.begin)), kort)
  }

  /// Voor de regenmelding: ", tot ongeveer 17:00 (3 uur)". Leeg als het eind niet bekend is.
  static func totZin(begin: Date, eind: Date?, kal: Calendar = .current) -> String {
    guard let eind, eind > begin else { return "" }
    let t = hhmm(eind, kal: kal), d = duur(eind.timeIntervalSince(begin))
    return L(", tot ongeveer \(t) (\(d))", " and lasts until about \(t) (\(d))", ", bis etwa \(t) (\(d))")
  }
}
