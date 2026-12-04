// Melo meldt zich zelf (26 okt 2026: "maak het zoals instinct maar dan veilig zodat je data van jou blijft";
// docs/melo-ios/MELO-AGENT.md stap 1). Deze Mac kijkt elke 15 minuten in je eigen agenda en, als je dat aanzet, in de
// onderwerpregels van Mail, en appt je een voorstel met Ja / Niet doen:
// - twee afspraken die botsen: de tweede verzetten naar het eind van de eerste (alleen zonder genodigden);
// - een vlucht morgen: een herinnering om op tijd naar het vliegveld te gaan;
// - een pakketje onderweg: een herinnering;
// - een abonnement dat verlengt: een opzegmail klaarzetten in Mail (versturen doe jij).
// Ja doet alleen iets dat terug te draaien is, en altijd op deze Mac. De server ziet alleen "ja" of "nee" en het bericht;
// je agenda en mail verlaten je Mac niet. Elk gedaan ding komt in het logboek "Wat Melo deed".
import Foundation

/// De regels, los van agenda en WhatsApp (toets-voorstel.sh).
enum VoorstelRegels {
  struct Item: Equatable { let id: String; let start: Date; let eind: Date; let verplaatsbaar: Bool }

  /// Twee afspraken die elkaar overlappen: de latere schuift naar het eind van de eerste, als hij verplaatsbaar is en daar
  /// niets anders staat. Geeft (welke, nieuwe start, met welke botst hij).
  static func botsing(_ items: [Item]) -> (verzet: Item, nieuweStart: Date, met: Item)? {
    let s = items.sorted { $0.start < $1.start }
    for i in s.indices {
      for j in s.indices where j > i && s[j].start < s[i].eind {
        let a = s[i], b = s[j]
        guard b.verplaatsbaar else { continue }
        let nieuw = a.eind, duur = b.eind.timeIntervalSince(b.start), nieuwEind = nieuw.addingTimeInterval(duur)
        let vrij = !s.contains { $0.id != b.id && $0.id != a.id && $0.start < nieuwEind && $0.eind > nieuw }
        if vrij { return (b, nieuw, a) }
      }
    }
    return nil
  }

  /// Een vluchtnummer in de titel van een afspraak ("KL 1234 Amsterdam → Rome", "Vlucht naar Lissabon (TP671)").
  /// Alleen met een woord als vlucht/flight/✈ erbij, of een pijl tussen twee plaatsen: anders is "AB 12" ook een vlucht.
  static func vlucht(_ titel: String) -> String? {
    let code = titel.firstMatch(of: #/\b([A-Z]{2}|[A-Z]\d|\d[A-Z])\s?(\d{1,4})\b/#).map { "\($0.1)\($0.2)" }
    let woord = titel.range(of: #"(?i)\b(vlucht|flight|flug|vol|vuelo)\b|✈"#, options: .regularExpression) != nil
    let pijl = titel.contains("→") || titel.contains("->")
    if woord { return code ?? "" }
    return pijl ? code : nil
  }

  enum MailSoort: String { case pakket, abonnement }
  /// Een mail aan zijn onderwerp en afzender: pakketje of abonnement dat verlengt. Nil voor al het andere.
  static func mail(onderwerp: String, afzender: String) -> MailSoort? {
    let o = onderwerp.lowercased(), a = afzender.lowercased()
    let abonnement = #"(wordt[^.]{0,40}verlengd|verlenging|verlengen|loopt (binnenkort )?af|renews|renewal|will renew|auto-renew|wird verlängert|verlängerung|sera renouvelé|renouvellement|se renovará|renovación)"#
    if o.range(of: abonnement, options: .regularExpression) != nil { return .abonnement }
    let pakket = #"(pakket|pakketje|zending|bezorg|onderweg|wordt vandaag|track ?& ?trace|verzonden|shipped|has shipped|out for delivery|on its way|delivery|delivered|paket|zustellung|colis|livraison|envío|tu pedido)"#
    let bezorgers = ["postnl", "dhl", "dpd", "ups", "gls", "budbee", "trunkrs", "amazon", "bol.com", "coolblue", "zalando"]
    if o.range(of: pakket, options: .regularExpression) != nil { return .pakket }
    if bezorgers.contains(where: { a.contains($0) }) && o.range(of: #"(bestelling|order|bezorg|onderweg|verzonden)"#, options: .regularExpression) != nil { return .pakket }
    return nil
  }

  /// Een adres van een systeem, geen mens: noreply@, nieuwsbrief@, info@ en zo (ook met + of punt erachter).
  static func isAutomatisch(_ afzender: String) -> Bool {
    guard let a = adres(afzender)?.lowercased() else { return true }
    let lokaal = a.split(separator: "@").first.map(String.init) ?? a
    return lokaal.range(of: #"^(no-?reply|do-?not-?reply|donotreply|noreply|notifications?|notificaties|meldingen|nieuwsbrief|newsletters?|news|nieuws|info|marketing|mailer-daemon|postmaster|bounces?|support|service|klantenservice|hello|team|updates?|alerts?|billing|facturen?|invoices?|receipts?|orders?|bestellingen|shop|store|accounts?|security|offers|deals|promo|shipment-tracking|tracking|shipping|verzending|bezorging|delivery)([+._-].*)?$"#, options: .regularExpression) != nil
  }

  /// De tekst van een mail zonder het geciteerde deel eronder ("Op 1 nov schreef …", "> …") en zonder "Verzonden vanaf mijn iPhone".
  static func zonderCitaat(_ inhoud: String) -> String {
    var uit: [Substring] = []
    for r in inhoud.split(separator: "\n", omittingEmptySubsequences: false) {
      let t = r.trimmingCharacters(in: .whitespaces)
      if t.hasPrefix(">") || t.hasPrefix("-----Original Message") || t.hasPrefix("-----Oorspronkelijk bericht")
        || t.range(of: #"^(Op|On|Am|Le|El) .{4,200}(schreef|wrote|schrieb|a écrit|escribió)"#, options: .regularExpression) != nil
        || t.range(of: #"^(Van|From|Von|De):\s"#, options: .regularExpression) != nil && !uit.isEmpty { break }
      if t.range(of: #"^(Verzonden (vanaf|met|via) mijn|Sent from my|Von meinem .* gesendet|Envoyé de mon|Enviado desde mi)"#, options: .regularExpression) != nil { break }
      uit.append(r)
    }
    return uit.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Vraagt deze mail om een antwoord van jou? Een vraag van een echt persoon: geen nieuwsbrief, geen noreply, niet van
  /// jezelf, geen pakketje of abonnement. `lijst`: de mail heeft een List-Unsubscribe-kop (dan is het een verzendlijst).
  static func vraagtAntwoord(afzender: String, onderwerp: String, inhoud: String, lijst: Bool, eigen: [String] = []) -> Bool {
    guard !lijst, !isAutomatisch(afzender), let a = adres(afzender)?.lowercased(), !eigen.contains(where: { $0.lowercased() == a }) else { return false }
    guard mail(onderwerp: onderwerp, afzender: afzender) == nil, opruimen(afzender: afzender, onderwerp: onderwerp, lijst: lijst) == nil else { return false }
    let tekst = String(zonderCitaat(inhoud).prefix(1500)), klein = (onderwerp + "\n" + tekst).lowercased()
    if klein.range(of: #"(unsubscribe|afmelden|uitschrijven|abmelden|désabonner|darse de baja|view (it )?in (your )?browser|bekijk (deze mail )?in je browser)"#, options: .regularExpression) != nil { return false }
    // Een systeemmelding met een vraagteken (18 nov: "eBay: … → Dat klinkt leuk! Goed zo?" en twee keer Mozilla
    // Monitor): de voettekst zegt dat niemand je antwoord leest. Gelijk aan MailRegels.automatischeTekst op de iPhone.
    if automatischeTekst(inhoud) { return false }
    if tekst.contains("?") || onderwerp.contains("?") { return true }
    return klein.range(of: #"(laat (je |jij |u )?(het |me |mij )?(even )?weten|let me know|lass (es )?mich wissen|tiens-moi au courant|dis-moi|avísame|házmelo saber)"#, options: .regularExpression) != nil
  }

  /// Zinnen die alleen een systeem onder een mail zet (18 nov): "je ontvangt deze e-mail omdat", "niet beantwoorden", "beheer
  /// je meldingen", "alle rechten voorbehouden". Een mens schrijft dat niet; dan geen antwoordvoorstel.
  static let automatischeZinnen = #"(je ontvangt deze (e-?mail|mail|melding|bericht)|u ontvangt deze (e-?mail|mail|melding|bericht)|you('re| are) receiving this|you received this (e-?mail|email|message|alert)|this (e-?mail|email|message) was sent (to|by|automatically)|dit is een automatisch|automatisch (gegenereerd|verzonden|verstuurd)|automatically generated|automated (message|email|notification)|do not reply|don't reply to this|please don't reply|niet beantwoorden|reageer niet op deze|antwoord niet op deze|beantwoord deze (e-?mail|mail|bericht) niet|diese e-?mail wurde automatisch|bitte antworte(n sie)? nicht|manage (your )?(alerts?|notifications|email preferences|preferences|subscriptions?|saved searches)|(e-?mail|mail|melding)voorkeuren|meldingsinstellingen|notification settings|zoekopdracht(en)? (beheren|opslaan)|saved search|alle rechten voorbehouden|all rights reserved|alle rechte vorbehalten|©)"#
  static func automatischeTekst(_ t: String) -> Bool {
    t.lowercased().replacingOccurrences(of: "’", with: "'").range(of: automatischeZinnen, options: .regularExpression) != nil
  }
  /// "15 nieuwsbrieven en 5 reclame".
  static func samen(_ delen: [String]) -> String {
    delen.count <= 1 ? delen.joined() : delen.dropLast().joined(separator: ", ") + L(" en ", " and ") + delen.last!
  }
  /// "Ik heb 20 mails naar ‘Archief’ gezet: 15 nieuwsbrieven en 5 reclame." Een gewone zin, pas na het tellen.
  static func opgeruimdZin(_ n: Int, map: String, delen: String) -> String {
    let wat = delen.isEmpty ? "" : ": \(delen)"
    return n == 1 ? L("Ik heb 1 mail naar ‘\(map)’ gezet\(wat).", "I moved 1 email to ‘\(map)’\(wat).")
      : L("Ik heb \(n) mails naar ‘\(map)’ gezet\(wat).", "I moved \(n) emails to ‘\(map)’\(wat).")
  }
  /// Dezelfde afzender met hetzelfde onderwerp: één voorstel, ook als het twee mails zijn (18 nov: twee keer Mozilla Monitor).
  static func gelijk(afzender: String, onderwerp: String) -> String {
    "s:" + (adres(afzender) ?? afzender).lowercased() + "|" + String(onderwerp.trimmingCharacters(in: .whitespaces).lowercased().prefix(80))
  }

  /// Wat Melo mag opruimen (archiveren, nooit verwijderen): nieuwsbrieven, reclame en meldingen die al afgehandeld zijn.
  enum Opruim: String, Codable, CaseIterable { case nieuwsbrief, reclame, afgehandeld }
  static func opruimen(afzender: String, onderwerp: String, lijst: Bool) -> Opruim? {
    let o = onderwerp.lowercased(), systeem = lijst || isAutomatisch(afzender)
    guard systeem else { return nil }
    // Nog onderweg ("wordt vandaag bezorgd") is niet afgehandeld: dat is een herinnering waard (mail(onderwerp:afzender:)).
    let klaar = #"(is (bezorgd|afgeleverd)|bezorgd!|has been delivered|was delivered|^delivered|wurde zugestellt|a été livré|ha sido entregado|betaling ontvangen|payment received|your receipt|je (ontvangst|aankoop)bewijs|ontvangstbevestiging|bedankt voor je betaling|thanks for your payment|zahlung erhalten|paiement reçu|pago recibido)"#
    if o.range(of: klaar, options: .regularExpression) != nil { return .afgehandeld }
    let reclame = #"(\d+ ?% ?(korting|off|rabatt|de réduction|de descuento)|korting|aanbieding|uitverkoop|\bsale\b|black friday|cyber monday|\bdeals?\b|gratis verzending|free shipping|angebot|\bpromo|soldes|rebajas|oferta|alleen vandaag|only today|last chance|laatste kans)"#
    if o.range(of: reclame, options: .regularExpression) != nil { return .reclame }
    if lijst || o.range(of: #"(nieuwsbrief|newsletter|digest|weekoverzicht|weekly|wekelijks|maandelijks|monthly)"#, options: .regularExpression) != nil { return .nieuwsbrief }
    return nil
  }

  /// "Naam <adres@x.nl>" → "adres@x.nl".
  static func adres(_ afzender: String) -> String? {
    afzender.firstMatch(of: #/[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}/#).map { String($0.0) }
  }
  /// "Naam <adres@x.nl>" → "Naam"; zonder naam het domein ("x.nl").
  static func naam(_ afzender: String) -> String {
    let n = afzender.split(separator: "<").first.map { $0.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "\"")) } ?? ""
    if !n.isEmpty && !n.contains("@") { return n }
    return adres(afzender)?.split(separator: "@").last.map(String.init) ?? afzender
  }

  /// Wie is morgen jarig? Hooguit drie, op naam gesorteerd.
  static func jarigMorgen(_ mensen: [Koppelingen.Persoon], nu: Date) -> [Koppelingen.Persoon] {
    mensen.filter { p in p.verjaardag.flatMap { Koppelingen.eerstvolgende($0, nu: nu) }?.over == 1 }.sorted { $0.naam < $1.naam }.prefix(3).map { $0 }
  }

  /// Het tijdvak voor de poort en je regels (audit 18 nov): de echte duur van de afspraak. Eerst stond hier een tijdvak van
  /// 0 seconden, en dan zag de regel "niets na 18:00" een afspraak van twee uur die om 17:30 begint als 17:30, en liet hem door.
  /// Een voorstel van vóór deze bouw heeft geen duur: dan 30 minuten.
  static func tijdvak(start: Date, duur: TimeInterval?) -> DateInterval {
    DateInterval(start: start, duration: max(60, duur ?? 30 * 60))
  }

  /// Klopt het voorstel nog op het moment van jouw Ja (audit 18 nov)? Een melding kan uren blijven staan. Niet meer als de
  /// nieuwe tijd voorbij is, of als er intussen iets anders op die plek staat (`anderen`: zonder deze afspraak zelf).
  static func nogGeldig(start: Date, duur: TimeInterval, nu: Date, anderen: [Item]) -> Bool {
    guard start > nu else { return false }
    let eind = start.addingTimeInterval(duur)
    return !anderen.contains { $0.start < eind && $0.eind > start }
  }

  /// Het oude begin van de afspraak uit de sleutel van een botsing ("b:<id>:<met>:<seconden>"), voor voorstellen van vóór
  /// 10 nov die `wanneer` nog niet bewaarden.
  static func beginUitSleutel(_ sleutel: String) -> Date? {
    guard sleutel.hasPrefix("b:"), let s = sleutel.split(separator: ":").last, let t = Double(s) else { return nil }
    return Date(timeIntervalSince1970: t)
  }

  /// De vraag vóór het verwijderen van een afspraak uit een botsing (10 nov: "Verwijder" naast Ja en Niet doen).
  /// Verwijderen kan niet terug, dus altijd eerst deze vraag. `dag`: "Morgen", "Vandaag" of een datum; `uur`: "14:00".
  static func verwijderVraag(titel: String, dag: String, uur: String, herhaalt: Bool) -> (kop: String, tekst: String) {
    let kop = titel.isEmpty ? L("Deze afspraak verwijderen?", "Delete this appointment?") : L("‘\(titel)’ verwijderen?", "Delete ‘\(titel)’?")
    var tekst = L("\(dag) om \(uur). De afspraak gaat uit je agenda en dat kun je niet ongedaan maken.", "\(dag) at \(uur). The appointment is removed from your calendar and you can’t undo this.")
    if herhaalt { tekst += " " + L("Alleen deze keer: de andere keren blijven staan.", "Only this time: the other times stay.") }
    return (kop, tekst)
  }

  enum Antwoord: Equatable { case ja(String?), nee(String?) }
  /// "melo:ja:<id>" (een knop) of gewoon "ja" / "nee" (getypt, voor het laatste open voorstel).
  /// Mag dit antwoord iets uitvoeren (16 nov, release-review)? Alleen een knop (de bel op deze Mac, de Ja-knop onder het
  /// voorstel in WhatsApp) met het id van precies dat voorstel. Een getypt "ja", of tekst uit een doorgestuurd of geciteerd
  /// bericht (ook "melo:ja:…" als tekst), nooit. Geeft het id, of nil.
  static func uitvoerbaar(_ tekst: String, vanKnop: Bool) -> String? {
    guard vanKnop, case .ja(let id?)? = antwoord(tekst) else { return nil }
    return id
  }

  /// Wat de Ja-knop in WhatsApp niet zelf mag doen (security-audit 17 nov): die knop komt via wa.kamelo.eu binnen, dus de server
  /// zou hem kunnen nadoen. Afmelden kan niet terug (de afmeldlink is één keer); mail opruimen raakt je inkomende post (de maker 17
  /// nov: "doe dit allebei", verwijderen kan via WhatsApp al niet). Die bevestig je op deze Mac, in de melding (antwoordUitMelding).
  static func bevestigOpToestel(_ s: Voorstel.Soort) -> Bool { s == .afmelden || s == .opruimen }

  static func antwoord(_ tekst: String) -> Antwoord? {
    let t = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
    if let m = t.wholeMatch(of: #/melo:(ja|nee):([a-z0-9]{6,32})/#) { return m.1 == "ja" ? .ja(String(m.2)) : .nee(String(m.2)) }
    let k = t.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".!👍 "))
    if ["ja", "yes", "oui", "sí", "si", "doe maar", "ja graag", "ja, doe maar"].contains(k) || Opdrachtwoord.isJa(t) { return .ja(nil) }
    if ["nee", "no", "non", "nein", "niet doen", "laat maar"].contains(k) || Opdrachtwoord.isNee(t) { return .nee(nil) }
    return nil
  }
}

/// Een voorstel (botsing, vlucht, mail …). Hier, buiten MELO_WHATSAPP, zodat de poort hieronder zonder venster te toetsen is.
struct Voorstel: Codable, Identifiable, Equatable, Sendable {
  enum Soort: String, Codable { case botsing, vlucht, pakket, abonnement, verjaardag, antwoord, opruimen, afmelden }
  var id: String
  var soort: Soort
  /// Wat het betreft: per ding één voorstel.
  var sleutel: String
  var tekst: String
  var eventID: String? = nil
  var nieuweStart: Date? = nil
  var titel: String? = nil
  var wanneer: Date? = nil
  var aan: String? = nil
  var onderwerp: String? = nil
  /// Antwoord op een mail: het Message-ID en het antwoord. Opruimen: de Message-ID's die naar het archief gaan.
  var mailID: String? = nil
  var antwoord: String? = nil
  var mailIDs: [String]? = nil
  /// Een herinnering die Melo meteen zet (Meteen, 11 nov: vlucht, pakketje, verjaardag): het bericht als het gedaan is.
  /// Nil: een voorstel met Ja / Niet doen (botsing, en alles wat mail of iemand anders raakt).
  var gedaan: String? = nil
  var gemaakt = Date()
  var open = true
  /// Botsing: de duur van de afspraak die verzet wordt (audit 18 nov), voor de poort en je regels. Nil bij oudere voorstellen.
  var duur: TimeInterval? = nil
  /// Netjes houden zonder vraag (18 nov): Melo zette deze mails (mailIDs) zelf in het archief; `onderwerp` is de naam van die
  /// map, voor Zet terug. `teruggezet`: Zet terug is gedaan.
  var vanzelf: Bool? = nil
  var teruggezet: Bool? = nil
}

/// De poort voor wat een voorstel doet (16 nov 2026, release-review: Ja in een melding of in WhatsApp verzette en verwijderde
/// afspraken, archiveerde mails en meldde af zonder Poort.mag). Elke uitvoering vraagt de poort met een vingerafdruk van
/// precies dit voorstel; de tik (Poort.naTik) ontstaat alleen bij jouw Ja op dat ene voorstel (melding, bel, Ja-knop in
/// WhatsApp) en geldt één keer. In een proef of toets (Poort.inProef: -droog, -toets1000, MELO_TOETS) gebeurt er niets.
/// Het echte werk zit achter `Werk`: de app geeft EventKit en Mail (Voorstellen.werk), de toets een nagebootste die telt.
@MainActor enum VoorstelPoort {
  struct Werk {
    var verzet: @MainActor (_ v: Voorstel, _ start: Date) async -> String
    var verwijder: @MainActor (_ v: Voorstel) async -> String
    var herinnering: @MainActor (_ v: Voorstel) async -> String
    var opzegMail: @MainActor (_ v: Voorstel) async -> String
    var concept: @MainActor (_ v: Voorstel) async -> String
    var afmelden: @MainActor (_ v: Voorstel) async -> String
    var archiveer: @MainActor (_ v: Voorstel) async -> String
  }

  /// Welke afspraak, en welke keer (het begin): bij een herhaling geldt de tik alleen voor deze keer.
  static func afspraak(_ v: Voorstel) -> String {
    (v.eventID ?? "") + "@" + String(Int((v.wanneer ?? VoorstelRegels.beginUitSleutel(v.sleutel) ?? .distantPast).timeIntervalSince1970))
  }
  /// De vingerafdruk van wat Ja doet. Herinneringen (vlucht, pakketje, verjaardag) zijn plannen: die mogen zonder tik (wel je
  /// regels en de proef); al het andere alleen met de tik voor precies dit voorstel.
  static func handeling(_ v: Voorstel) -> Handeling {
    switch v.soort {
    case .botsing:
      return Handeling(soort: .wijzigen, dienst: "agenda", doelen: [afspraak(v)], wanneer: v.nieuweStart.map { [VoorstelRegels.tijdvak(start: $0, duur: v.duur)] } ?? [],
                       actie: "verzet", inhoud: Poort.afdruk(v.titel ?? ""))
    case .vlucht, .pakket, .verjaardag:
      return Handeling(soort: .plannen, dienst: "herinneringen", doelen: [v.sleutel], wanneer: v.wanneer.map { [DateInterval(start: $0, duration: 0)] } ?? [],
                       actie: v.soort.rawValue, inhoud: Poort.afdruk(v.titel ?? ""))
    case .abonnement:
      return Handeling(soort: .wijzigen, dienst: "mail", doelen: [v.sleutel], actie: "opzegmail", account: v.aan ?? "")
    case .antwoord:
      return Handeling(soort: .wijzigen, dienst: "mail", doelen: [v.mailID ?? ""], actie: "concept", inhoud: Poort.afdruk(v.antwoord ?? ""), uitgaand: v.antwoord ?? "")
    case .afmelden:
      return Handeling(soort: .versturen, dienst: "afmelden", doelen: [(v.onderwerp ?? "").lowercased() + "|eenKlik:" + (v.aan ?? "")], actie: "afmelden")
    case .opruimen:
      return v.vanzelf == true
        ? Handeling(soort: .verplaatsen, dienst: "mail", doelen: v.mailIDs ?? [], actie: Poort.netjesActie, account: "mailApp")
        : Handeling(soort: .verplaatsen, dienst: "mail", doelen: v.mailIDs ?? [], actie: "archiveer")
    }
  }
  /// Zet terug (18 nov): precies de mails die Melo zelf in het archief zette, terug naar de inkomende post.
  static func terugHandeling(_ v: Voorstel) -> Handeling {
    Handeling(soort: .verplaatsen, dienst: "mail", doelen: v.mailIDs ?? [], actie: "terugNaarInbox", account: "mailApp")
  }
  /// Verwijderen bij een botsing (na de vraag, met een klik op Verwijder): alleen deze keer van deze afspraak.
  static func verwijderHandeling(_ v: Voorstel) -> Handeling {
    Handeling(soort: .verwijderen, dienst: "agenda", doelen: [afspraak(v)], actie: "verwijder", inhoud: Poort.afdruk(v.titel ?? ""))
  }

  static var proefZin: String { L("Proef: niets gedaan.", "Test: nothing done.") }

  /// Ja op een voorstel: eerst de poort, dan het werk.
  static func voerUit(_ v: Voorstel, toestemming: Toestemming?, werk: Werk) async -> String {
    switch Poort.mag(handeling(v), toestemming) {
    case .nee(let z): return z
    case .nep: return proefZin
    case .ja: break
    }
    switch v.soort {
    case .botsing:
      guard let s = v.nieuweStart else { return L("Dat lukte niet: ik weet de nieuwe tijd niet meer.", "That didn’t work: I no longer know the new time.") }
      return await werk.verzet(v, s)
    case .vlucht, .pakket, .verjaardag: return await werk.herinnering(v)
    case .abonnement: return await werk.opzegMail(v)
    case .antwoord: return await werk.concept(v)
    case .afmelden: return await werk.afmelden(v)
    case .opruimen: return await werk.archiveer(v)
    }
  }
  static func verwijder(_ v: Voorstel, toestemming: Toestemming?, werk: Werk) async -> String {
    guard v.soort == .botsing else { return "" }
    switch Poort.mag(verwijderHandeling(v), toestemming) {
    case .nee(let z): return z
    case .nep: return proefZin
    case .ja: break
    }
    return await werk.verwijder(v)
  }
}

#if MELO_WHATSAPP
import SwiftUI
import EventKit
import AppKit
import Contacts
import UserNotifications


struct GedaanDoor: Codable, Identifiable, Equatable {
  var id = UUID()
  var datum = Date()
  var tekst: String
}

// Tolerant lezen (data-audit 5 nov, D-02): een ontbrekend veld met een standaard kost niet de hele lijst.
extension Voorstel {
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    id = try c.decode(String.self, forKey: .id); soort = try c.decode(Soort.self, forKey: .soort)
    sleutel = try c.decode(String.self, forKey: .sleutel); tekst = c.of(.tekst, "")
    eventID = c.of(.eventID, nil); nieuweStart = c.of(.nieuweStart, nil); titel = c.of(.titel, nil); wanneer = c.of(.wanneer, nil)
    aan = c.of(.aan, nil); onderwerp = c.of(.onderwerp, nil); gemaakt = c.of(.gemaakt, Date()); open = c.of(.open, true)
    gedaan = c.of(.gedaan, nil); mailIDs = c.of(.mailIDs, nil); mailID = c.of(.mailID, nil); antwoord = c.of(.antwoord, nil)
    duur = c.of(.duur, nil); vanzelf = c.of(.vanzelf, nil); teruggezet = c.of(.teruggezet, nil)
  }
}
extension GedaanDoor {
  init(from d: Decoder) throws {
    let c = try d.container(keyedBy: CodingKeys.self)
    id = c.of(.id, UUID()); datum = c.of(.datum, Date()); tekst = try c.decode(String.self, forKey: .tekst)
  }
}

@MainActor final class Voorstellen: ObservableObject {
  static let gedeeld = Voorstellen()
  @AppStorage("waVoorstel") var aan = false
  /// Standaard aan (28 okt 2026: "ik wil dat het gwn automatisch me een update stuurt als er iets is waar ik op moet
  /// letten"). Zonder WhatsApp komt een voorstel als melding op deze Mac (Ja / Niet doen); met WhatsApp Pro als appje.
  nonisolated static func standaard() { UserDefaults.standard.register(defaults: ["waVoorstel": true]) }
  private var loopt = false
  /// Na elke ronde mail of agenda (29 nov, Laya-idee "dingen koppelen"): de app zet hier SamenhangOpslag.voegToe neer
  /// (SamenhangVullen.swift), zodat dit bestand en zijn toetsen Samenhang niet nodig hebben. Alleen onderwerp, afzender en id
  /// van mail; titel, tijd en genodigden van afspraken. Nooit de inhoud van een mail.
  nonisolated(unsafe) static var naMail: (@Sendable ([(onderwerp: String, afzender: String, id: String)], Date) async -> Void)?
  nonisolated(unsafe) static var naAgenda: (@Sendable ([(id: String, titel: String, start: Date, adressen: [String])]) async -> Void)?
  /// Eigen lus, ook zonder WhatsApp: elke minuut kijken, echt rekenen hooguit elke 15 minuten (tik).
  func start() {
    guard !loopt, !Self.proef, !CommandLine.arguments.contains("-proefOpruimen") else { return }
    loopt = true
    Task {
      // 2 dec ("melo moet niet de heeltijd voor alles permissie vragen"): niet meer bij de start om meldingen vragen.
      // Dat gebeurt pas als er voor het eerst echt een voorstel is (meld).
      while true { await tik(); try? await Task.sleep(for: .seconds(60)) }
    }
  }
  /// Appjes via WhatsApp als dat gekoppeld is met Pro; anders een melding op deze Mac.
  private var viaWhatsApp: Bool { let wa = WhatsAppMac.gedeeld; return wa.gekoppeld && wa.pro && wa.kanAppen }
  /// De onderwerpregels in Mail bekijken (pakketjes, abonnementen). Apart aan te zetten.
  @AppStorage("waVoorstelMail") var mail = false
  /// Een antwoord voorstellen op nieuwe mail die om een antwoord vraagt (2 nov), en mail opruimen. Standaard uit.
  @AppStorage("waVoorstelMailAntwoord") var mailAntwoord = false
  @AppStorage("waVoorstelMailOpruimen") var mailOpruimen = false
  /// De schakelaar Netjes houden, en vanaf hoe laat hij die dag opruimt (29 nov, Automatiseren: "elke ochtend om 8:00";
  /// minuten na middernacht). Geen tijd: zoals eerst, bij de eerste ronde van de dag.
  nonisolated static let opruimAanSleutel = "waVoorstelMailOpruimen", opruimTijdSleutel = "waVoorstelMailOpruimen.tijd"
  nonisolated static func opruimTijdBereikt(_ nu: Date, kalender k: Calendar = .current) -> Bool {
    guard let m = UserDefaults.standard.object(forKey: opruimTijdSleutel) as? Int else { return true }
    let c = k.dateComponents([.hour, .minute], from: nu)
    return (c.hour ?? 0) * 60 + (c.minute ?? 0) >= m
  }
  /// Mail is een verbinding (Instellingen › Verbindingen › Mail, 3 nov): los van de agendavoorstellen aan te zetten.
  var mailVerbonden: Bool { mail || mailAntwoord || mailOpruimen }
  @Published private(set) var lijst: [Voorstel] = []
  @Published private(set) var logboek: [GedaanDoor] = []
  /// Versleuteld naast Over jou (sinds 5 nov, beveiligingsaudit punt 5): agendatitels, mailadressen en onderwerpen stonden
  /// onversleuteld in de voorkeuren (waVoorstellen, waLogboek). Die worden één keer overgezet.
  private var opslagLijst = KluisLijst<Voorstel>(naam: Voorstellen.proef ? "wa-voorstellen-proef.kamelo" : "wa-voorstellen.kamelo")
  private var opslagLog = KluisLijst<GedaanDoor>(naam: Voorstellen.proef ? "wa-logboek-proef.kamelo" : "wa-logboek.kamelo")
  /// Een proef (-botsingProef, -botsingBeeld, alleen Debug) werkt in een eigen lijst, nooit in jouw voorstellen. Op 10 nov pakte
  /// een proef met de gedeelde lijst een echte botsing en verwijderde een echte afspraak; zo kan dat niet meer.
  nonisolated static var proef: Bool {
#if DEBUG
    let a = CommandLine.arguments; return a.contains("-botsingProef") || a.contains("-botsingBeeld")
#else
    false
#endif
  }
  private var laatsteRonde = Date.distantPast

  private init() {
    lijst = Self.proef ? [] : opslagLijst.lees(ofUit: "waVoorstellen")
    logboek = Self.proef ? [] : opslagLog.lees(ofUit: "waLogboek")
    NotificationCenter.default.addObserver(forName: .meloVergeten, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.vergeet() }
    }
  }

  /// Vergeet alles en ontkoppelen (data-audit 5 nov, D-09): voorstellen en logboek weg, ook uit de voorkeuren.
  func vergeet() {
    lijst = []; logboek = []
    opslagLijst.wis(); opslagLog.wis()
    for k in ["waVoorstellen", "waLogboek"] { UserDefaults.standard.removeObject(forKey: k) }
  }

  /// Elke minuut (WhatsAppZelf.tik), maar hooguit elke 15 minuten echt kijken; per ronde hooguit twee berichten.
  func tik(nu: Date = Date()) async {
    guard aan || mailVerbonden, nu.timeIntervalSince(laatsteRonde) >= 15 * 60 else { return }
    laatsteRonde = nu
    // Wat Melo zelf opruimde blijft 30 dagen (Zet terug kan zolang); voorstellen 3 dagen.
    lijst.removeAll { nu.timeIntervalSince($0.gemaakt) > ($0.vanzelf == true ? 30 : 3) * 24 * 3600 }
    var nieuw: [Voorstel] = []
    if aan { nieuw = await Self.botsingen(nu: nu, metVerwijder: !viaWhatsApp) + (await Self.vluchten(nu: nu)) + (await Self.verjaardagen(nu: nu)) }
    if mail { nieuw += await Self.uitMail(nu: nu) }
#if MELO_DIRECT
    if mailAntwoord {
      let al = Set(lijst.map(\.sleutel) + lijst.compactMap { v in v.soort == .antwoord ? v.aan.map { VoorstelRegels.gelijk(afzender: $0, onderwerp: v.onderwerp ?? "") } : nil })
      nieuw += await Self.mailAntwoorden(al: al)
    }
    // Netjes houden (18 nov: "die rare dingen moeten gwn naar spam fzo … en de melding is dan 20 mails naar spam
    // gebracht"; koos Archief): geen vraag meer, Melo doet het zelf, hooguit één keer per dag, met één stille melding.
    if mailOpruimen && Self.opruimTijdBereikt(nu) && !lijst.contains(where: { $0.soort == .opruimen && $0.sleutel == Self.opruimSleutel(nu) }) { await ruimOp(nu: nu) }
    // Afmelden (3 nov): hooguit één keer per dag in 90 dagen mail kijken, en nooit twee keer dezelfde afzender vragen.
    if mailOpruimen && !lijst.contains(where: { $0.soort == .afmelden && $0.open }),
       nu.timeIntervalSince(Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: "afmeldKijk"))) > 24 * 3600 {
      UserDefaults.standard.set(nu.timeIntervalSince1970, forKey: "afmeldKijk")
      nieuw += await Self.afmeldVoorstel()
    }
#endif
    var verstuurd = 0
    for v in nieuw where !lijst.contains(where: { $0.sleutel == v.sleutel }) && verstuurd < 2 {
      // Een herinnering (vlucht, pakketje, verjaardag): Melo zet hem meteen en meldt het, met Terugdraaien (11 nov,
      // klikvraag "ook meteen doen"). In WhatsApp: "terug" draait het terug.
      if let klaar = v.gedaan {
        var v = v; v.open = false
        let (uit, terug) = await Meteen.neemOp { await voerUit(v, toestemming: nil) }
        logboek.insert(GedaanDoor(tekst: uit), at: 0); logboek = Array(logboek.prefix(50))
        let tid = Meteen.bewaar(terug), tekst = tid == nil ? uit : klaar
        let terugZin = tid == nil ? "" : "\n\n" + L("Typ terug om het terug te draaien.", "Type undo to undo it.")
        var gestuurd = false
        if viaWhatsApp { gestuurd = await WhatsAppZelf.gedeeld.stuur("dag", tekst + terugZin) == 204 }
        if !gestuurd { await Self.meld(titel: L("Melo let voor je op", "Melo is looking out for you"), tekst: tekst, id: "letop-klaar-\(v.id)", knoppen: false, terug: tid) }
        lijst.append(v); verstuurd += 1
        continue
      }
      if viaWhatsApp {
        if let s = await WhatsAppZelf.gedeeld.stuur("voorstel", v.tekst, ["vid": v.id]), s == 204 || s == 412 || s == 429 {
          if s == 204 { lijst.append(v); verstuurd += 1 }
        }
      } else {
        await Self.meld(v)
        lijst.append(v); verstuurd += 1
      }
    }
    bewaar()
  }

  /// Na het aanzetten van een schakelaar meteen kijken, niet pas over een kwartier.
  func kijkNu() { laatsteRonde = .distantPast }

  /// Een tik op Ja of Niet doen in de melding op deze Mac (MeldingLuisteraar). Het resultaat komt als melding terug, en in
  /// "Wat Melo deed" (de bel).
  func antwoordUitMelding(_ id: String, ja: Bool) async {
    guard let i = lijst.firstIndex(where: { $0.id == id }), lijst[i].open else { return }
    lijst[i].open = false; bewaar()
    guard ja else { return }
    // Jouw Ja in de melding is de tik (Gedeeld/Poort.swift): één keer, voor precies dit voorstel.
    let uit = await voerUit(lijst[i], toestemming: Poort.naTik(VoorstelPoort.handeling(lijst[i])))
    logboek.insert(GedaanDoor(tekst: uit), at: 0); logboek = Array(logboek.prefix(50)); bewaar()
    await Self.meld(titel: "Melo", tekst: uit, id: "letop-klaar-\(id)", knoppen: false)
  }

  /// De afspraak die een botsing zou verzetten, voor de vraag vóór het verwijderen. Nil zonder agendatoegang of als hij weg is.
  func verwijderVraag(_ id: String) -> (kop: String, tekst: String) {
    let w = EKEventStore()
    guard let v = lijst.first(where: { $0.id == id }), EKEventStore.authorizationStatus(for: .event) == .fullAccess,
          let e = Self.vindAfspraak(v, in: w), let s = e.startDate else {
      return (L("Deze afspraak verwijderen?", "Delete this appointment?"),
              L("De afspraak gaat uit je agenda en dat kun je niet ongedaan maken.", "The appointment is removed from your calendar and you can’t undo this."))
    }
    let k = Calendar.current, uur = DateFormatter(); uur.dateFormat = "HH:mm"
    let d = DateFormatter(); d.locale = MeloTaal.nu.locale; d.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    let dag = k.isDateInToday(s) ? L("Vandaag", "Today") : k.isDateInTomorrow(s) ? L("Morgen", "Tomorrow") : d.string(from: s).capitalized(with: MeloTaal.nu.locale)
    return VoorstelRegels.verwijderVraag(titel: e.title ?? "", dag: dag, uur: uur.string(from: s), herhaalt: e.hasRecurrenceRules)
  }

  /// "Verwijder" bij een botsing, ná de vraag (bel of melding): de afspraak die Melo zou verzetten gaat uit je agenda. Bij een
  /// herhalende afspraak alleen deze keer. Het resultaat staat in "Wat Melo deed".
  @discardableResult func verwijder(_ id: String, toestemming: Toestemming?) async -> String? {
    guard let i = lijst.firstIndex(where: { $0.id == id }), lijst[i].open, lijst[i].soort == .botsing else { return nil }
    lijst[i].open = false; bewaar()
    UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["letop-\(id)"])
    let uit = await VoorstelPoort.verwijder(lijst[i], toestemming: toestemming, werk: Self.werk)
    logboek.insert(GedaanDoor(tekst: uit), at: 0); logboek = Array(logboek.prefix(50)); bewaar()
    return uit
  }

  /// De vraag vóór het verwijderen, in de bel én na "Verwijder…" in een melding. Een NSAlert, geen SwiftUI-.alert: die in de
  /// popover van de bel voerde op 10 nov "Verwijder" uit zonder klik. Annuleer is de standaardknop (Return en Esc), Verwijder
  /// heeft geen sneltoets: alleen een echte klik op Verwijder verwijdert. Annuleer laat het voorstel open.
  func vraagEnVerwijder(_ id: String, melding: Bool) async {
    guard lijst.contains(where: { $0.id == id && $0.open }) else { return }
    _ = NSApp.activate()
    let vraag = verwijderVraag(id), a = NSAlert()
    a.messageText = vraag.kop; a.informativeText = vraag.tekst; a.alertStyle = .warning
    a.addButton(withTitle: L("Annuleer", "Cancel"))   // eerste knop = standaard (Return); "Annuleer" krijgt ook Esc
    let knop = a.addButton(withTitle: L("Verwijder", "Delete")); knop.hasDestructiveAction = true; knop.keyEquivalent = ""
#if DEBUG
    if CommandLine.arguments.contains("-belVerwijder") {   // -botsingBeeld: de vraag tonen voor de foto, en vanzelf weer weg
      DispatchQueue.main.asyncAfter(deadline: .now() + 6) { NSApp.abortModal() }
    }
#endif
    // Alleen een echte klik op Verwijder is de tik, voor precies deze keer van deze afspraak.
    guard a.runModal() == .alertSecondButtonReturn, let v = lijst.first(where: { $0.id == id && $0.open }),
          let uit = await verwijder(id, toestemming: Poort.naTik(VoorstelPoort.verwijderHandeling(v))) else { return }
    if melding { await Self.meld(titel: "Melo", tekst: uit, id: "letop-klaar-\(id)", knoppen: false) }
  }

  /// De afspraak van een botsing terugvinden. Het voorstel bewaart de calendarItemIdentifier; event(withIdentifier:) verwacht
  /// een eventIdentifier, en calendarItem(withIdentifier:) geeft bij een herhalende afspraak de éérste keer (die zou je dan
  /// verzetten of verwijderen). Dus: rond het oude begin de keer met dit id die er het dichtst bij ligt.
  nonisolated static func vindAfspraak(_ v: Voorstel, in winkel: EKEventStore) -> EKEvent? {
    guard let id = v.eventID else { return nil }
    if let begin = v.wanneer ?? VoorstelRegels.beginUitSleutel(v.sleutel) {
      let rond = winkel.events(matching: winkel.predicateForEvents(withStart: begin.addingTimeInterval(-86400), end: begin.addingTimeInterval(86400), calendars: nil))
        .filter { $0.calendarItemIdentifier == id }
        .min { abs($0.startDate.timeIntervalSince(begin)) < abs($1.startDate.timeIntervalSince(begin)) }
      if let rond { return rond }
    }
    return winkel.event(withIdentifier: id)
  }

  /// Een voorstel als melding: de tekst, met Ja en Niet doen. Zonder voorvertoning (vergrendeld) alleen "Melo heeft een voorstel".
  /// Agenda lezen op de achtergrond (2 dec): alleen als je al toegang gaf. `vraag`: alleen voor een proef.
  nonisolated static func agendaMag(_ winkel: EKEventStore, vraag: Bool) async -> Bool {
    if EKEventStore.authorizationStatus(for: .event) == .fullAccess { return true }
    guard vraag else { return false }
    return (try? await winkel.requestFullAccessToEvents()) == true
  }

  nonisolated static func meld(_ v: Voorstel) async {
    await meld(titel: L("Melo let voor je op", "Melo is looking out for you"), tekst: v.tekst, id: "letop-\(v.id)", knoppen: true, voorstel: v.id,
               soort: v.soort == .botsing ? Meldingen.letopBotsingSoort : nil)
  }
  nonisolated static func meld(titel: String, tekst: String, id: String, knoppen: Bool, voorstel: String? = nil, soort: String? = nil, terug: String? = nil) async {
    // Pas nu, met een echt voorstel, om meldingen vragen (2 dec); macOS vraagt het maar één keer.
    _ = await Meldingen.vraagToestemming()
    let c = UNMutableNotificationContent()
    c.title = titel
    c.body = String(tekst.prefix(240))
    c.sound = .default
    c.threadIdentifier = "melo-letop"
    // Time Sensitive (12 nov, Dringend.swift): alleen een rekening die binnen 3 dagen betaald moet zijn breekt door een Focus.
    // Nep-rekening (28 nov, Rekeningcheck): een rekeningnummer dat Melo niet kent van deze afzender breekt nooit door een Focus.
    let onbekend = Betalen.lees(tekst)?.rekening.map { Rekeningcheck.waarschuwt(Rekeningcheck.gedeeld.kijk(iban: $0, afzender: Rekeningcheck.afzender(in: tekst))) } ?? false
    let dringend = Dringend.soort(letOp: tekst, rekeningOnbekend: onbekend)
    c.interruptionLevel = Dringend.doorbreekt(dringend) ? .timeSensitive : .active
    c.relevanceScore = Dringend.relevantie(dringend)
    if let voorstel { c.userInfo = ["voorstel": voorstel] }
    // Meteen gedaan: de knop Terugdraaien (Meldingen.gedaanSoort, MeldingLuisteraar).
    if let terug { c.userInfo = ["terug": terug] }
    c.categoryIdentifier = terug != nil ? Meldingen.gedaanSoort : soort ?? (knoppen ? Meldingen.letopSoort : Meldingen.gewoneSoort)
    try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }

  /// Een antwoord op een voorstel: Ja / Niet doen in de bel op deze Mac, of de Ja-knop onder het voorstel in WhatsApp.
  /// Nil als het niet over een voorstel gaat (dan antwoordt Melo gewoon).
  /// Uitvoeren doet alleen `vanKnop` (16 nov, release-review): jouw tik op de knop van precies dit voorstel (melo:ja:<id>). Een
  /// getypt "ja", of tekst uit een doorgestuurd of geciteerd bericht (ook als er melo:ja:… in staat), voert nooit iets uit;
  /// "nee" sluit het voorstel wel (dat verandert niets). De server stuurt de Mac alleen berichten van jouw eigen gekoppelde
  /// nummer (whatsapp-server/worker.js, gb:<nummer>).
  func reageer(_ tekst: String, vanKnop: Bool, nu: Date = Date()) async -> String? {
    guard let a = VoorstelRegels.antwoord(tekst) else { return nil }
    let gezocht: String?, ja: Bool
    switch a { case .ja(let id): gezocht = id; ja = true; case .nee(let id): gezocht = id; ja = false }
    if ja && VoorstelRegels.uitvoerbaar(tekst, vanKnop: vanKnop) == nil {
      return L("Tik op Ja onder het voorstel; een getypt ja voer ik niet uit.", "Tap Yes under the suggestion; I don’t act on a typed yes.")
    }
    let i: Int?
    if let gezocht { i = lijst.firstIndex { $0.id == gezocht } }
    else { i = lijst.lastIndex { $0.open && nu.timeIntervalSince($0.gemaakt) < 6 * 3600 } }
    guard let i else { return gezocht == nil ? nil : L("Dat voorstel ken ik niet meer.", "I don’t have that suggestion anymore.") }
    guard lijst[i].open else { return L("Dat heb ik al afgehandeld.", "I already took care of that.") }
    // Afmelden en mail opruimen: niet op de knop in WhatsApp, maar op deze Mac (VoorstelRegels.bevestigOpToestel). Het voorstel
    // blijft open; Ja of Niet doen in de melding handelt het af.
    if ja, VoorstelRegels.bevestigOpToestel(lijst[i].soort) {
      await Self.meld(lijst[i])
      return L("Dit bevestig je op je Mac: tik op Ja in de melding van Melo.",
               "Confirm this on your Mac: tap Yes in Melo’s notification.")
    }
    lijst[i].open = false; bewaar()
    guard ja else { return L("Oké, ik laat het zo.", "OK, I’ll leave it.") }
    // De tik: jouw knop, één keer, voor precies dit voorstel.
    let uit = await voerUit(lijst[i], toestemming: Poort.naTik(VoorstelPoort.handeling(lijst[i])))
    logboek.insert(GedaanDoor(tekst: uit), at: 0); logboek = Array(logboek.prefix(50)); bewaar()
    return uit
  }

  /// Ja op een voorstel, door de poort (VoorstelPoort). `toestemming`: jouw tik op Ja voor precies dit voorstel; herinneringen
  /// (plannen) mogen zonder.
  private func voerUit(_ v: Voorstel, toestemming: Toestemming?) async -> String {
    await VoorstelPoort.voerUit(v, toestemming: toestemming, werk: Self.werk)
  }

  /// Het echte werk achter de poort: EventKit en Mail op deze Mac. Alleen VoorstelPoort roept dit aan, na Poort.mag.
  static let werk = VoorstelPoort.Werk(
    verzet: { v, start in
      let winkel = EKEventStore(), uur = DateFormatter(); uur.dateFormat = "HH:mm"
      guard (try? await winkel.requestFullAccessToEvents()) == true,
            let e = Voorstellen.vindAfspraak(v, in: winkel), let s0 = e.startDate, let e0 = e.endDate else {
        return L("Dat lukte niet: ik kan die afspraak niet meer vinden.", "That didn’t work: I can’t find that appointment anymore.")
      }
      // Klopt het nog (audit 18 nov)? De melding kan uren oud zijn: de nieuwe tijd is voorbij, je verzette hem zelf al, of er
      // staat intussen iets anders op die plek. Dan niets doen en dat zeggen.
      let duur = e0.timeIntervalSince(s0)
      if let was = v.wanneer ?? VoorstelRegels.beginUitSleutel(v.sleutel), abs(s0.timeIntervalSince(was)) >= 60 {
        return L("Ik heb niets verzet: ‘\(e.title ?? "")’ staat al op een andere tijd.", "I didn’t move anything: ‘\(e.title ?? "")’ is already at a different time.")
      }
      let dag = Calendar.current.startOfDay(for: start)
      let anderen = winkel.events(matching: winkel.predicateForEvents(withStart: dag, end: dag.addingTimeInterval(36 * 3600), calendars: nil))
        .filter { $0.calendarItemIdentifier != e.calendarItemIdentifier && $0.availability != .free && $0.status != .canceled }
        .filter(Meteen.telt)
        .compactMap { a -> VoorstelRegels.Item? in
          guard let s = a.startDate, let eind = a.endDate, eind > s else { return nil }
          return .init(id: a.calendarItemIdentifier, start: s, eind: eind, verplaatsbaar: false)
        }
      guard VoorstelRegels.nogGeldig(start: start, duur: duur, nu: Date(), anderen: anderen) else {
        return L("Ik heb niets verzet: die tijd is voorbij of er staat nu iets anders.", "I didn’t move anything: that time has passed or something else is there now.")
      }
      e.startDate = start; e.endDate = start.addingTimeInterval(duur)
      do { try winkel.save(e, span: .thisEvent) } catch { return L("Dat lukte niet: je agenda wilde de wijziging niet bewaren.", "That didn’t work: your calendar wouldn’t save the change.") }
      return L("‘\(e.title ?? "")’ staat nu om \(uur.string(from: start)).", "‘\(e.title ?? "")’ is now at \(uur.string(from: start)).")
    },
    verwijder: { v in
      let winkel = EKEventStore()
      guard (try? await winkel.requestFullAccessToEvents()) == true, let e = Voorstellen.vindAfspraak(v, in: winkel) else {
        return L("Dat lukte niet: ik kan die afspraak niet meer vinden.", "That didn’t work: I can’t find that appointment anymore.")
      }
      let titel = e.title ?? ""
      do { try winkel.remove(e, span: .thisEvent, commit: true); return L("🗑️ Verwijderd: ‘\(titel)’ staat niet meer in je agenda.", "🗑️ Deleted: ‘\(titel)’ is no longer in your calendar.") }
      catch { return L("Dat lukte niet: je agenda wilde de afspraak niet verwijderen.", "That didn’t work: your calendar wouldn’t delete the appointment.") }
    },
    herinnering: { v in
      let winkel = EKEventStore()
      guard (try? await winkel.requestFullAccessToReminders()) == true, let titel = v.titel, let wanneer = v.wanneer else {
        return L("Dat lukte niet: Melo mag geen herinneringen zetten. Zet het aan in Systeeminstellingen › Privacy › Herinneringen.", "That didn’t work: Melo can’t add reminders. Turn it on in System Settings › Privacy › Reminders.")
      }
      let r = EKReminder(eventStore: winkel)
      r.title = titel; r.calendar = winkel.defaultCalendarForNewReminders()
      r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: wanneer)
      r.addAlarm(EKAlarm(absoluteDate: wanneer))
      do { try winkel.save(r, commit: true) } catch { return L("Dat lukte niet: de herinnering kon niet bewaard worden.", "That didn’t work: the reminder couldn’t be saved.") }
      Meteen.opname?.herinnering(r.calendarItemIdentifier)
      let f = DateFormatter(); f.locale = Locale(identifier: L("nl_NL", "en_GB")); f.dateFormat = L("EEEE HH:mm", "EEEE HH:mm")
      return L("Ik herinner je aan ‘\(titel)’, \(f.string(from: wanneer)).", "I’ll remind you about ‘\(titel)’, \(f.string(from: wanneer)).")
    },
    opzegMail: { v in
      var c = URLComponents(); c.scheme = "mailto"; c.path = v.aan ?? ""
      c.queryItems = [.init(name: "subject", value: L("Opzegging abonnement", "Cancelling my subscription")),
                      .init(name: "body", value: L("Beste,\n\nHierbij zeg ik mijn abonnement op per de eerstvolgende mogelijke datum. Wilt u de opzegging bevestigen?\n\nMet vriendelijke groet,\n", "Hello,\n\nI’d like to cancel my subscription as of the earliest possible date. Could you please confirm the cancellation?\n\nKind regards,\n"))]
      guard let url = c.url, NSWorkspace.shared.open(url) else { return L("Dat lukte niet: Mail opende niet.", "That didn’t work: Mail didn’t open.") }
      return L("✅ Ik heb een opzegmail klaargezet in Mail op je Mac. Lees hem na en verstuur hem zelf.", "✅ I’ve put a cancellation email ready in Mail on your Mac. Check it and send it yourself.")
    },
    concept: { v in
#if MELO_DIRECT
      guard let id = v.mailID, let a = v.antwoord, await Task.detached(operation: { MailLezen.conceptAntwoord(a, berichtID: id) }).value else {
        return L("Dat lukte niet: ik kan die mail niet meer vinden in Mail.", "That didn’t work: I can’t find that email in Mail anymore.")
      }
      return L("✅ Je antwoord aan \(v.titel ?? "") staat als concept in Mail. Lees het na en verstuur het zelf.", "✅ Your reply to \(v.titel ?? "") is a draft in Mail. Check it and send it yourself.")
#else
      return ""
#endif
    },
    afmelden: { v in
#if MELO_DIRECT
      guard let u = v.aan.flatMap(URL.init(string:)), let adres = v.onderwerp else { return "" }
      let a = AfmeldRegels.Afzender(adres: adres, naam: v.titel ?? adres, aantal: 0, geopend: 0, laatste: 0, route: .eenKlik(u), mailIDs: [])
      // Na de poort van het voorstel (VoorstelPoort): de tik voor precies deze afzender en link, voor Nieuwsbrieven zelf.
      return Nieuwsbrieven.logregel(a, await Nieuwsbrieven.gedeeld.meldAf(a, toestemming: Poort.naTik(Nieuwsbrieven.handeling(a))))
#else
      return ""
#endif
    },
    archiveer: { v in
#if MELO_DIRECT
      let ids = v.mailIDs ?? []
      let (n, map) = await Task.detached { MailLezen.archiveer(ids) }.value
      guard n > 0 else { return L("Dat lukte niet: die mails staan niet meer in je inkomende post.", "That didn’t work: those emails aren’t in your inbox anymore.") }
      return L("✅ \(n) mails staan nu in ‘\(map)’ in Mail. Terugzetten kan altijd.", "✅ \(n) emails are now in ‘\(map)’ in Mail. You can always move them back.")
#else
      return ""
#endif
    })

#if DEBUG
  /// Alleen voor -botsingProef (TakenLijst.swift): een voorstel zonder melding in de lijst, en weer weg.
  func proefVoegToe(_ v: Voorstel) { lijst.append(v); bewaar() }
  func proefWeg(_ ids: [String]) { lijst.removeAll { ids.contains($0.id) }; logboek.removeAll { $0.tekst.contains("‘Proef ") }; bewaar() }
#endif

  /// Iets wat Melo deed buiten een voorstel om (Remote control: een opdracht uit WhatsApp na jouw ja).
  func noteer(_ tekst: String) {
    logboek.insert(GedaanDoor(tekst: tekst), at: 0); logboek = Array(logboek.prefix(50)); bewaar()
  }

  /// Delete data (GegevensWissen.swift): voorstellen en "Wat Melo deed" weg.
  func wisAlles() {
    lijst = []; logboek = []; laatsteRonde = .distantPast
    for k in ["waVoorstellen", "waLogboek", "afmeldKijk", "afmeldGevraagd", "afgemeld"] { UserDefaults.standard.removeObject(forKey: k) }
  }

  private func bewaar() {
    opslagLijst.schrijf(Array(lijst.suffix(100)))
    opslagLog.schrijf(logboek)
  }

  nonisolated static func nieuwID() -> String {
    String((0..<10).map { _ in "abcdefghijkmnpqrstuvwxyz23456789".randomElement()! })
  }

  // MARK: agenda (EventKit, alleen lezen tot je Ja zegt)

  /// `kalender`: alleen die (de proef kijkt alleen in "Melo proef", nooit in je eigen agenda); nil = alle.
  /// `metVerwijder`: de vraag zegt ook dat verwijderen kan (bel en melding op deze Mac; WhatsApp heeft alleen Ja / Niet doen).
  nonisolated static func botsingen(nu: Date, kalender: String? = nil, metVerwijder: Bool = true) async -> [Voorstel] {
    let winkel = EKEventStore()
    // 2 dec: op de achtergrond nooit om de agenda vragen, alleen kijken of er al toegang is (de proef met een eigen kalender mag vragen).
    guard await agendaMag(winkel, vraag: kalender != nil) else { return [] }
    let alleen = kalender.map { k in winkel.calendars(for: .event).filter { $0.calendarIdentifier == k } }
    if let alleen, alleen.isEmpty { return [] }   // een lege lijst betekent voor EventKit "alle agenda's"
    let events = winkel.events(matching: winkel.predicateForEvents(withStart: nu, end: nu.addingTimeInterval(48 * 3600), calendars: alleen))
      .filter(Meteen.telt)   // geen hele dagen en geen lange blokken: een week vakantie botst niet met een deadline (11 nov)
    if let na = naAgenda {
      await na(events.compactMap { e in
        guard let s = e.startDate else { return nil }
        let adressen = (e.attendees ?? []).compactMap { $0.url.absoluteString.hasPrefix("mailto:") ? String($0.url.absoluteString.dropFirst(7)) : nil }
        return (id: e.calendarItemIdentifier, titel: e.title ?? "", start: s, adressen: adressen)
      })
    }
    let items = events.compactMap { e -> VoorstelRegels.Item? in
      guard let s = e.startDate, let eind = e.endDate, eind > s else { return nil }
      return .init(id: e.calendarItemIdentifier, start: s, eind: eind, verplaatsbaar: !e.hasAttendees && e.calendar.allowsContentModifications)
    }
    guard let b = VoorstelRegels.botsing(items), let ev = events.first(where: { $0.calendarItemIdentifier == b.verzet.id }),
          let met = events.first(where: { $0.calendarItemIdentifier == b.met.id }) else { return [] }
    let uur = DateFormatter(); uur.dateFormat = "HH:mm"
    let dag = Calendar.current.isDateInToday(b.verzet.start) ? L("Vandaag", "Today") : L("Morgen", "Tomorrow")
    var tekst = L("📅 \(dag) botsen ‘\(met.title ?? "")’ (\(uur.string(from: b.met.start))–\(uur.string(from: b.met.eind))) en ‘\(ev.title ?? "")’ (\(uur.string(from: b.verzet.start))). Zal ik ‘\(ev.title ?? "")’ verzetten naar \(uur.string(from: b.nieuweStart))?",
                  "📅 \(dag), ‘\(met.title ?? "")’ (\(uur.string(from: b.met.start))–\(uur.string(from: b.met.eind))) and ‘\(ev.title ?? "")’ (\(uur.string(from: b.verzet.start))) overlap. Shall I move ‘\(ev.title ?? "")’ to \(uur.string(from: b.nieuweStart))?")
    // 10 nov: "zet hier ook dat je het kan verwijderen".
    if metVerwijder { tekst += " " + L("Verwijderen kan ook.", "You can also delete it.") }
    return [Voorstel(id: nieuwID(), soort: .botsing, sleutel: "b:\(b.verzet.id):\(b.met.id):\(Int(b.verzet.start.timeIntervalSince1970))", tekst: tekst, eventID: b.verzet.id, nieuweStart: b.nieuweStart, wanneer: b.verzet.start,
                     duur: b.verzet.eind.timeIntervalSince(b.verzet.start))]
  }

  /// Een vlucht die over 20 tot 28 uur vertrekt: een herinnering 3 uur van tevoren om naar het vliegveld te gaan.
  nonisolated static func vluchten(nu: Date) async -> [Voorstel] {
    let winkel = EKEventStore()
    guard await agendaMag(winkel, vraag: false) else { return [] }   // 2 dec: alleen met toegang die je al gaf
    let uur = DateFormatter(); uur.dateFormat = "HH:mm"
    return winkel.events(matching: winkel.predicateForEvents(withStart: nu.addingTimeInterval(20 * 3600), end: nu.addingTimeInterval(28 * 3600), calendars: nil))
      .compactMap { e in
        guard !e.isAllDay, let s = e.startDate, let t = e.title, let code = VoorstelRegels.vlucht(t) else { return nil }
        let weg = s.addingTimeInterval(-3 * 3600), label = code.isEmpty ? t : code
        return Voorstel(id: nieuwID(), soort: .vlucht, sleutel: "v:\(e.calendarItemIdentifier):\(Int(s.timeIntervalSince1970))",
                        tekst: L("✈️ Morgen om \(uur.string(from: s)): \(t). Inchecken kan meestal nu al. Zal ik een herinnering zetten om \(uur.string(from: weg)) te vertrekken naar het vliegveld?",
                                 "✈️ Tomorrow at \(uur.string(from: s)): \(t). Check-in is usually open now. Shall I set a reminder to leave for the airport at \(uur.string(from: weg))?"),
                        titel: L("Vertrekken naar het vliegveld (\(label))", "Leave for the airport (\(label))"), wanneer: weg,
                        gedaan: L("✈️ Morgen om \(uur.string(from: s)): \(t). Inchecken kan meestal nu al. Ik heb een herinnering gezet om \(uur.string(from: weg)) te vertrekken naar het vliegveld.",
                                  "✈️ Tomorrow at \(uur.string(from: s)): \(t). Check-in is usually open now. I set a reminder to leave for the airport at \(uur.string(from: weg))."))
      }
  }

  // MARK: Contacten (alleen als Melo er al in mag: hier vraagt de app nooit om toegang)

  /// Morgen jarig (Contacten): na 9 uur 's ochtends een voorstel voor een herinnering om te feliciteren, morgen om 9:00.
  nonisolated static func verjaardagen(nu: Date) async -> [Voorstel] {
    guard CNContactStore.authorizationStatus(for: .contacts) == .authorized, Calendar.current.component(.hour, from: nu) >= 9 else { return [] }
    let k = Calendar.current, morgen = k.date(byAdding: .day, value: 1, to: k.startOfDay(for: nu))!
    let mensen: [Koppelingen.Persoon] = await Koppelingen.leesContacten() ?? []
    return VoorstelRegels.jarigMorgen(mensen, nu: nu).map { p in
      let wordt = p.verjaardag?.year.map { k.component(.year, from: morgen) - $0 }
      // De leeftijd als eigen tekst: zo komt hij ook in de andere talen uit de tabel, niet in het Engels.
      let leeftijd = wordt.map { L(" (wordt \($0))", " (turns \($0))") } ?? ""
      let negen = k.date(bySettingHour: 9, minute: 0, second: 0, of: morgen)!
      return Voorstel(id: nieuwID(), soort: .verjaardag, sleutel: "j:\(p.naam):\(k.component(.year, from: morgen))",
                      tekst: L("🎂 Morgen is \(p.naam) jarig\(leeftijd). Zal ik een herinnering zetten om morgen om 9:00 te feliciteren?",
                               "🎂 \(p.naam)’s birthday is tomorrow\(leeftijd). Shall I set a reminder to say happy birthday tomorrow at 9:00?"),
                      titel: L("\(p.naam) feliciteren", "Wish \(p.naam) a happy birthday"), wanneer: negen,
                      gedaan: L("🎂 Morgen is \(p.naam) jarig\(leeftijd). Ik heb een herinnering gezet om morgen om 9:00 te feliciteren.",
                                "🎂 \(p.naam)’s birthday is tomorrow\(leeftijd). I set a reminder to say happy birthday tomorrow at 9:00."))
    }
  }

  // MARK: Mail (alleen onderwerp, afzender en datum; alleen als Mail open is)

  nonisolated static func uitMail(nu: Date) async -> [Voorstel] {
    guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mail").isEmpty else { return [] }
    let bron = """
    tell application "Mail"
      set uit to ""
      set grens to (current date) - (2 * days)
      repeat with m in (messages of inbox whose date received > grens)
        set uit to uit & (subject of m) & tab & (sender of m) & tab & (message id of m) & linefeed
      end repeat
      return uit
    end tell
    """
    let tekst: String? = await Task.detached {
      var fout: NSDictionary?
      return NSAppleScript(source: bron)?.executeAndReturnError(&fout).stringValue
    }.value
    guard let tekst else { return [] }
    let k = Calendar.current
    if let na = naMail {
      let rijen = tekst.split(separator: "\n").prefix(200).compactMap { r -> (onderwerp: String, afzender: String, id: String)? in
        let d = r.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        return d.count >= 3 ? (onderwerp: d[0], afzender: d[1], id: d[2]) : nil
      }
      await na(rijen, nu)
    }
    return tekst.split(separator: "\n").prefix(200).compactMap { r -> Voorstel? in
      let d = r.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
      guard d.count >= 3, let soort = VoorstelRegels.mail(onderwerp: d[0], afzender: d[1]) else { return nil }
      let wie = VoorstelRegels.naam(d[1]), onderwerp = String(d[0].prefix(90))
      switch soort {
      case .pakket:
        let straks = k.component(.hour, from: nu) < 17 ? k.date(bySettingHour: 18, minute: 0, second: 0, of: nu)! : k.date(byAdding: .day, value: 1, to: k.date(bySettingHour: 9, minute: 0, second: 0, of: nu)!)!
        return Voorstel(id: nieuwID(), soort: .pakket, sleutel: "p:\(d[2])",
                        tekst: L("📦 \(wie): ‘\(onderwerp)’. Zal ik een herinnering zetten om ernaar te kijken?", "📦 \(wie): ‘\(onderwerp)’. Shall I set a reminder to look out for it?"),
                        titel: L("Pakket van \(wie)", "Parcel from \(wie)"), wanneer: straks,
                        gedaan: k.isDateInToday(straks)
                          ? L("📦 \(wie): ‘\(onderwerp)’. Ik heb een herinnering gezet om er vanavond om 18:00 naar te kijken.", "📦 \(wie): ‘\(onderwerp)’. I set a reminder to look out for it tonight at 18:00.")
                          : L("📦 \(wie): ‘\(onderwerp)’. Ik heb een herinnering gezet om er morgen om 9:00 naar te kijken.", "📦 \(wie): ‘\(onderwerp)’. I set a reminder to look out for it tomorrow at 9:00."))
      case .abonnement:
        return Voorstel(id: nieuwID(), soort: .abonnement, sleutel: "s:\(d[2])",
                        tekst: L("🔁 \(wie): ‘\(onderwerp)’. Wil je het opzeggen? Dan zet ik een opzegmail voor je klaar in Mail.", "🔁 \(wie): ‘\(onderwerp)’. Want to cancel? I’ll put a cancellation email ready in Mail."),
                        aan: VoorstelRegels.adres(d[1]), onderwerp: onderwerp)
      }
    }
  }
}

#if MELO_DIRECT
// MARK: Mail beantwoorden en opruimen (2 nov 2026: "dit moet gwn een melding laten zien op je telefoon van de mail
// en dan of dit antwoord goed is voor deze mail" en "ik wil dan dat melo ook je mail netjes houdt"). De mail zelf blijft op
// deze Mac: het antwoord schrijft het model op de Mac (Antwoord.swift), en alleen de tekst van het voorstel gaat via WhatsApp.
// Ja zet een concept klaar of zet mail in het archief; Melo verstuurt niets en verwijdert niets.
extension Voorstellen {
  nonisolated static func opruimSleutel(_ nu: Date) -> String { "o:\(Int(nu.timeIntervalSince1970 / 86400))" }

  /// Netjes houden zonder vraag (18 nov, zoals MailVoorstellen.ruimOp op de iPhone): de code kiest de mails, de schakelaar is
  /// de toestemming (Poort.netjesHouden), Mail verplaatst ze naar het archief, en pas na het tellen komt één stille melding met
  /// Zet terug. Niets verplaatst: geen melding.
  func ruimOp(nu: Date = Date()) async {
    guard let keuze = await Self.mailOpruimKeuze() else { return }
    var v = Voorstel(id: Self.nieuwID(), soort: .opruimen, sleutel: Self.opruimSleutel(nu), tekst: "", mailIDs: keuze.ids)
    v.vanzelf = true; v.open = false
    lijst.append(v); bewaar()   // eerst bewaren: ook als het misgaat, niet nog eens vandaag
    let h = VoorstelPoort.handeling(v)
    guard Poort.mag(h, Poort.netjesHouden(h, aan: mailOpruimen)) == .ja else { return }
    let ids = keuze.ids
    let (n, map) = await Task.detached { MailLezen.archiveer(ids) }.value
    guard n > 0, let i = lijst.firstIndex(where: { $0.id == v.id }) else { return }
    let tekst = VoorstelRegels.opgeruimdZin(n, map: map, delen: keuze.delen)
    lijst[i].tekst = tekst; lijst[i].onderwerp = map
    logboek.insert(GedaanDoor(tekst: tekst), at: 0); logboek = Array(logboek.prefix(50)); bewaar()
    await Self.meldOpgeruimd(id: "opgeruimd-\(v.id)", tekst: tekst, voorstel: v.id)
  }

  /// De laatste ronde die Melo zelf opruimde en die nog terug kan (de knop onder Netjes houden).
  var laatsteOpgeruimd: Voorstel? {
    lijst.last(where: { $0.vanzelf == true && $0.teruggezet != true && $0.onderwerp != nil && !($0.mailIDs ?? []).isEmpty })
  }

  /// Zet terug, uit de melding of met de knop: jouw tik maakt de toestemming voor precies die mails, terug naar de inkomende post.
  func zetTerug(_ id: String) async {
    guard let i = lijst.firstIndex(where: { $0.id == id }), lijst[i].vanzelf == true, lijst[i].teruggezet != true,
          let map = lijst[i].onderwerp, let ids = lijst[i].mailIDs, !ids.isEmpty else { return }
    let h = VoorstelPoort.terugHandeling(lijst[i])
    let tekst: String
    switch Poort.mag(h, Poort.naTik(h)) {
    case .nee(let z): tekst = z
    case .nep: tekst = VoorstelPoort.proefZin
    case .ja:
      let n = await Task.detached { MailLezen.terugNaarInbox(ids, uit: map) }.value
      if n > 0 { lijst[i].teruggezet = true }
      tekst = n == 0 ? L("Dat lukte niet: ik vind die mails niet meer in ‘\(map)’.", "That didn’t work: I can’t find those emails in ‘\(map)’ anymore.")
        : n == 1 ? L("De mail staat weer in je inkomende post.", "The email is back in your inbox.")
        : L("De \(n) mails staan weer in je inkomende post.", "The \(n) emails are back in your inbox.")
    }
    logboek.insert(GedaanDoor(tekst: tekst), at: 0); logboek = Array(logboek.prefix(50)); bewaar()
    await Self.meldOpgeruimd(id: "opgeruimd-terug-\(id)", tekst: tekst, voorstel: nil)
  }

  /// Stil (geen geluid, passive), met Zet terug als er een `voorstel` is. Een nieuwe vervangt de vorige.
  nonisolated static func meldOpgeruimd(id: String, tekst: String, voorstel: String?) async {
    let c = UNMutableNotificationContent()
    c.title = L("Inbox opgeruimd", "Inbox tidied")
    c.body = String(tekst.prefix(240))
    c.sound = nil
    c.interruptionLevel = .passive
    c.threadIdentifier = "melo-opgeruimd"
    if let voorstel { c.userInfo = ["mailTerug": voorstel] }
    c.categoryIdentifier = voorstel == nil ? Meldingen.gewoneSoort : Meldingen.opgeruimdSoort
    let centrum = UNUserNotificationCenter.current()
    let oud = await centrum.deliveredNotifications().map(\.request.identifier).filter { $0.hasPrefix("opgeruimd-") }
    centrum.removeDeliveredNotifications(withIdentifiers: oud)
    try? await centrum.add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
  }

  /// Ongelezen mail van het laatste etmaal die om een antwoord vraagt: per mail één voorstel met één antwoord. Hooguit twee
  /// per ronde, want het model schrijft elk antwoord; mail die al een voorstel kreeg (`al`) slaat Melo over.
  nonisolated static func mailAntwoorden(al: Set<String>) async -> [Voorstel] {
    guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mail").isEmpty else { return [] }
    let bron = """
    tell application "Mail"
      set rs to character id 30
      set us to character id 31
      set uit to ""
      set adressen to {}
      repeat with a in every account
        set adressen to adressen & (get email addresses of a)
      end repeat
      set AppleScript's text item delimiters to us
      set uit to (adressen as text) & us
      set AppleScript's text item delimiters to ""
      set uit to uit & rs
      set n to 0
      repeat with m in (messages of inbox whose date received > ((current date) - (1 * days)) and read status is false)
        set n to n + 1
        if n > 15 then exit repeat
        set c to content of m
        if length of c > 3000 then set c to text 1 thru 3000 of c
        -- Ook List-Id, Feedback-ID en Precedence (18 nov): een verzendlijst of systeem, geen mens.
        set lijst to (count of (headers of m whose name is "list-unsubscribe" or name is "list-id" or name is "feedback-id" or name is "x-campaign" or name is "auto-submitted")) > 0
        set uit to uit & (message id of m) & us & (sender of m) & us & (subject of m) & us & (lijst as text) & us & c & rs
      end repeat
      return uit
    end tell
    """
    guard let tekst = await Task.detached(operation: { MailLezen.voer(bron) }).value else { return [] }
    var records = tekst.split(separator: "\u{1E}", omittingEmptySubsequences: false).map(String.init)
    guard !records.isEmpty else { return [] }
    let eigen = records.removeFirst().split(separator: "\u{1F}").map(String.init)
    var uit: [Voorstel] = []
    for r in records where uit.count < 2 {
      let d = r.split(separator: "\u{1F}", maxSplits: 4, omittingEmptySubsequences: false).map(String.init)
      guard d.count == 5, !al.contains("r:\(d[0])"), !al.contains(VoorstelRegels.gelijk(afzender: d[1], onderwerp: d[2])),
            VoorstelRegels.vraagtAntwoord(afzender: d[1], onderwerp: d[2], inhoud: d[4], lijst: d[3] == "true", eigen: eigen) else { continue }
      let bericht = d[2] + "\n\n" + VoorstelRegels.zonderCitaat(Keurder.zag(d[4], afzender: d[1], onderwerp: d[2]))
      guard let antwoord = try? await Antwoord.opties(bericht).first, !antwoord.isEmpty else { continue }
      let wie = VoorstelRegels.naam(d[1]).split(separator: " ").first.map(String.init) ?? VoorstelRegels.naam(d[1])
      let kort = antwoord.count > 160 ? String(antwoord.prefix(157)) + "…" : antwoord
      uit.append(Voorstel(id: nieuwID(), soort: .antwoord, sleutel: "r:\(d[0])",
                          tekst: "✉️ \(wie): \(String(d[2].prefix(80))) → \(kort) " + L("Goed zo?", "Good to go?"),
                          titel: wie, aan: d[1], onderwerp: d[2], mailID: d[0], antwoord: antwoord))
    }
    return uit
  }

  /// Nieuwsbrieven, reclame en afgehandelde meldingen in je inkomende post (1 tot 30 dagen oud, zonder vlag), hooguit 50: de
  /// code kiest, niet het model. Alleen afzender, onderwerp en de List-Unsubscribe-kop; de inhoud niet. Nil: niets op te ruimen.
  nonisolated static func mailOpruimKeuze() async -> (ids: [String], delen: String)? {
    guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mail").isEmpty else { return nil }
    let bron = """
    tell application "Mail"
      set rs to character id 30
      set us to character id 31
      set uit to ""
      set n to 0
      repeat with m in (messages of inbox whose date received > ((current date) - (30 * days)) and date received < ((current date) - (1 * days)) and flagged status is false)
        set n to n + 1
        if n > 200 then exit repeat
        set lijst to (count of (headers of m whose name is "list-unsubscribe")) > 0
        set uit to uit & (message id of m) & us & (sender of m) & us & (subject of m) & us & (lijst as text) & rs
      end repeat
      return uit
    end tell
    """
    guard let tekst = await Task.detached(operation: { MailLezen.voer(bron) }).value else { return nil }
    var ids: [String] = [], soorten: [VoorstelRegels.Opruim: Int] = [:]
    for r in tekst.split(separator: "\u{1E}") {
      let d = r.split(separator: "\u{1F}", omittingEmptySubsequences: false).map(String.init)
      guard d.count == 4, ids.count < 50, let s = VoorstelRegels.opruimen(afzender: d[1], onderwerp: d[2], lijst: d[3] == "true") else { continue }
      ids.append(d[0]); soorten[s, default: 0] += 1
    }
    guard !ids.isEmpty else { return nil }
    let delen = VoorstelRegels.Opruim.allCases.compactMap { s -> String? in
      guard let n = soorten[s] else { return nil }
      switch s {
      case .nieuwsbrief: return n == 1 ? L("1 nieuwsbrief", "1 newsletter") : L("\(n) nieuwsbrieven", "\(n) newsletters")
      case .reclame: return L("\(n) reclame", "\(n) ads")
      case .afgehandeld: return L("\(n) afgehandeld", "\(n) done")
      }
    }
    return (ids, VoorstelRegels.samen(delen))
  }

  /// Eén afzender die je veel stuurt en die je nooit opent (AfmeldRegels.voorstelbaar): "Afmelden?". Nooit twee keer dezelfde.
  nonisolated static func afmeldVoorstel() async -> [Voorstel] {
    guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.mail").isEmpty,
          let mails = await Task.detached(operation: { AfmeldMail.lees() }).value else { return [] }
    let d = UserDefaults.standard
    let gevraagd = Set(d.stringArray(forKey: "afmeldGevraagd") ?? []), afgemeld = Set((d.dictionary(forKey: "afgemeld") ?? [:]).keys)
    guard let a = AfmeldRegels.groepeer(mails).first(where: { AfmeldRegels.voorstelbaar($0) && !gevraagd.contains($0.adres) && !afgemeld.contains($0.adres) }),
          case .eenKlik(let url) = a.route else { return [] }
    d.set(Array(gevraagd.union([a.adres])), forKey: "afmeldGevraagd")
    return [Voorstel(id: nieuwID(), soort: .afmelden, sleutel: "u:\(a.adres)",
                     tekst: L("📭 Je kreeg \(a.aantal) mails van \(a.naam) en opende er geen. Zal ik je afmelden?",
                              "📭 You got \(a.aantal) emails from \(a.naam) and opened none. Shall I unsubscribe you?"),
                     titel: a.naam, aan: url.absoluteString, onderwerp: a.adres)]
  }
}
#endif

// MARK: weergave (Instellingen → Verbindingen → WhatsApp)

/// Mail als verbinding (Instellingen › Verbindingen, 3 nov: "dit moet een connection zijn"). Aanzetten vraagt meteen
/// of Melo Mail mag besturen (macOS), niet pas een kwartier later. Met WhatsApp Pro komen de voorstellen op je telefoon.
struct InstMail: View {
  @ObservedObject private var v = Voorstellen.gedeeld
  var body: some View {
#if MELO_DIRECT
    InstSchakel(icoon: "envelope", kleur: .blue, titel: L("Antwoorden voorstellen", "Suggest replies"),
                uitleg: L("Ja zet het antwoord als concept in Mail.", "Yes puts the reply in Mail as a draft."),
                aan: $v.mailAntwoord)
      .onChange(of: v.mailAntwoord) { _, aan in if aan { aangezet() } }
    InstSchakel(icoon: "archivebox", kleur: .gray, titel: L("Netjes houden", "Keep it tidy"),
                uitleg: L("Nieuwsbrieven en reclame gaan vanzelf naar het archief. Eén stille melding per dag, met Zet terug. Nooit verwijderen.",
                          "Newsletters and ads go to the archive by themselves. One quiet notification a day, with Move back. Never deleted."),
                aan: $v.mailOpruimen)
      .onChange(of: v.mailOpruimen) { _, aan in if aan { aangezet() } }
    if let o = v.laatsteOpgeruimd {
      Button(L("Zet terug", "Move back")) { Task { await v.zetTerug(o.id) } }
        .accessibilityIdentifier("netjesZetTerug")
    }
    InstNieuwsbrieven()
#endif
    InstSchakel(icoon: "shippingbox.fill", kleur: .brown, titel: L("Pakketjes en abonnementen", "Parcels and subscriptions"),
                uitleg: L("Alleen onderwerp en afzender.", "Only subject and sender."),
                aan: $v.mail)
      .onChange(of: v.mail) { _, aan in if aan { aangezet() } }
  }
  private func aangezet() {
    v.kijkNu()
    Task {
      _ = await Meldingen.vraagToestemming()
#if MELO_DIRECT
      _ = await Task.detached { MailLezen.voer("tell application \"Mail\" to return (count of accounts) as text") }.value
#endif
    }
  }
}

struct InstVoorstellen: View {
  @ObservedObject private var wa = WhatsAppMac.gedeeld
  @ObservedObject private var v = Voorstellen.gedeeld
  var body: some View {
    InstSchakel(icoon: "calendar.badge.exclamationmark", kleur: Color.meloBlauw, titel: L("Botsingen, vluchten en verjaardagen", "Overlaps, flights and birthdays"),
                uitleg: L("Melo stuurt een voorstel (melding, of appje met WhatsApp Pro), jij tikt Ja of Niet doen. Ja doet alleen iets dat terug kan.", "Melo sends a suggestion (a notification, or a message with WhatsApp Pro), you tap Yes or Don’t. Yes only does things you can undo."),
                aan: $v.aan)
    if !v.logboek.isEmpty {
      DisclosureGroup(L("Wat Melo deed", "What Melo did")) {
        ForEach(v.logboek.prefix(8)) { g in
          VStack(alignment: .leading, spacing: 2) {
            Text(g.tekst).font(.system(size: 12))
            Text(g.datum.formatted(date: .abbreviated, time: .shortened)).font(.system(size: 11)).foregroundStyle(.secondary)
          }
        }
      }
    }
  }
}
#endif

#if !MELO_WHATSAPP
/// De App Store-bouw (project.yml, zonder MELO_WHATSAPP) heeft Voorstellen niet (30 nov: winkel.sh brak op de Automatiseer-kaart
/// en SamenhangVullen). Dezelfde namen, zonder werking: mail opruimen gebeurt daar niet, en Samenhang krijgt geen rondes.
@MainActor final class Voorstellen {
  static let gedeeld = Voorstellen()
  nonisolated(unsafe) static var naMail: (@Sendable ([(onderwerp: String, afzender: String, id: String)], Date) async -> Void)?
  nonisolated(unsafe) static var naAgenda: (@Sendable ([(id: String, titel: String, start: Date, adressen: [String])]) async -> Void)?
  nonisolated static let opruimAanSleutel = "waVoorstelMailOpruimen", opruimTijdSleutel = "waVoorstelMailOpruimen.tijd"
  func kijkNu() {}
}
#endif
