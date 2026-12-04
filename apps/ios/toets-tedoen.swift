// Toetst TeDoen.swift (Jij moet nog) en WachtOpAntwoord.swift (Nog geen antwoord), 18 nov 2026, dagfuncties stap 4. Elke mail is
// nieuw geschreven voor deze toets (NL, EN, DE). Ook wat NIET mag: nieuwsbrief, noreply, jezelf, geen vraag, phishing, een
// deadline op de dag zelf, twee deadlines, een vraag alleen in het citaat, te vroeg, te oud. Op de Mac, zonder model.
// Draai: sh toets-tedoen.sh
import Foundation

@main struct ToetsTeDoen {
  static var goed = 0, fout = 0
  static func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  static let k = Calendar.current
  static func dag(_ j: Int, _ m: Int, _ d: Int, _ u: Int = 0) -> Date { k.date(from: DateComponents(year: j, month: m, day: d, hour: u))! }
  static let nu = dag(2026, 11, 18, 9)          // woensdag
  static let maandag = dag(2026, 11, 16, 10)    // de mail kwam maandag
  static let eigen = ["robin@kamelo.eu"]
  static func klus(_ van: String, _ onderwerp: String, _ tekst: String, _ datum: Date = maandag, lijst: Bool = false, taal: String = "nl") -> TeDoen.Klus? {
    TeDoen.lees(TeDoen.Mail(afzender: van, onderwerp: onderwerp, tekst: tekst, datum: datum, lijst: lijst), eigen: eigen, taal: taal)
  }

  static func main() {
    // MARK: Jij moet nog: wel
    let a = klus("Ingrid de Wit <ingrid@bureau-dewit.nl>", "Offerte verbouwing", "Hoi Robin,\n\nKun je de offerte vóór vrijdag naar me sturen?\n\nGroet, Ingrid")
    zie("nl: titel Offerte naar Ingrid", a?.titel == "Offerte naar Ingrid", a?.titel ?? "nil")
    zie("nl: vóór vrijdag = 20 nov", a?.deadline == dag(2026, 11, 20), "\(String(describing: a?.deadline))")
    zie("nl: deadlinetekst letterlijk", a?.deadlineTekst == "vóór vrijdag", a?.deadlineTekst ?? "")
    let b = klus("Pieter Bos <pieter@bos.nl>", "Cijfers Q4", "Hoi, wil je de cijfers uiterlijk 1 december mailen? Dank!")
    zie("nl: cijfers uiterlijk 1 december", b?.titel == "Cijfers naar Pieter" && b?.deadline == dag(2026, 12, 1), "\(String(describing: b))")
    let c = klus("Mark Jansen <mark@jansen.nl>", "Even bellen", "Hé Robin, kun je me morgen even bellen?")
    zie("nl: bellen zonder deadline", c?.titel == "Mark bellen" && c?.deadline == nil, "\(String(describing: c))")
    let d = klus("Sanne Visser <sanne@visser.nl>", "Re: planning maart", "Hoe gaat het met de planning? Ik hoor graag van je.")
    zie("nl: antwoord met onderwerp", d?.titel == "Antwoord aan Sanne: planning maart" && d?.deadline == nil, "\(String(describing: d))")
    let e = klus("Eva de Boer <eva@deboer.nl>", "Zaterdag", "Bedankt voor vrijdag! Kun je de foto's nog sturen?")
    zie("nl: 'bedankt voor vrijdag' is geen deadline", e?.titel == "Foto's naar Eva" && e?.deadline == nil, "\(String(describing: e))")
    let f = klus("John Smith <john@acme.co.uk>", "Proposal", "Hi Robin, could you send me the proposal by Friday? Thanks, John", taal: "en")
    zie("en: send proposal by Friday", f?.titel == "Send proposal to John" && f?.deadline == dag(2026, 11, 20), "\(String(describing: f))")
    let g = klus("Priya Shah <priya@studio.io>", "Deck", "Can you share the slides before end of the week?", taal: "en")
    zie("en: end of the week = vrijdag", g?.titel == "Send slides to Priya" && g?.deadline == dag(2026, 11, 20), "\(String(describing: g))")
    // "Angebot" telt in MailRegels als reclamewoord (zwakkeReclame): zo'n mail is nu geen vraag (DAGFUNCTIES.md). Daarom Rechnung.
    let h = klus("Anna Müller <anna@firma.de>", "Rechnung", "Hallo Robin, kannst du mir die Rechnung bis Freitag schicken?", taal: "de")
    zie("de: Rechnung bis Freitag", h?.titel == "Rechnung an Anna schicken" && h?.deadline == dag(2026, 11, 20), "\(String(describing: h))")
    let i = klus("Thomas Weber <t.weber@kanzlei.de>", "Unterlagen", "Könnten Sie mir die Unterlagen spätestens am 3. Dezember zusenden?", taal: "de")
    zie("de: spätestens am 3. Dezember", i?.titel == "Unterlagen an Thomas schicken" && i?.deadline == dag(2026, 12, 3), "\(String(describing: i))")

    // MARK: Jij moet nog: deadline niet
    let j = klus("Kim Bakker <kim@bakker.nl>", "Factuur", "Kun je de factuur vóór maandag sturen?")
    zie("nl: maandag op maandag geschreven = welke week? geen datum", j != nil && j?.deadline == nil, "\(String(describing: j))")
    let l = klus("Ingrid de Wit <ingrid@bureau-dewit.nl>", "Stukken", "Kun je de offerte vóór vrijdag sturen, en het contract uiterlijk 30 november?")
    zie("nl: twee deadlines = geen datum", l != nil && l?.deadline == nil, "\(String(describing: l))")
    let m = klus("Pieter Bos <pieter@bos.nl>", "Rapport", "Kun je het rapport vóór 10 november sturen?")
    zie("nl: deadline vóór de mail = geen datum", m != nil && m?.deadline == nil, "\(String(describing: m))")

    // MARK: Jij moet nog: geen klus
    zie("niet: nieuwsbrief", klus("Coolblue <nieuwsbrief@coolblue.nl>", "Wil je 20% korting?", "Wil je 20% korting op alles? Bestel vóór vrijdag!") == nil)
    zie("niet: noreply", klus("Bank <noreply@bank.nl>", "Actie nodig", "Kun je je gegevens controleren?") == nil)
    zie("niet: van jezelf", klus("Robin <robin@kamelo.eu>", "Notitie", "Kun je de offerte sturen?") == nil)
    zie("niet: geen vraag", klus("Pieter Bos <pieter@bos.nl>", "Offerte", "Ter info: de offerte is verstuurd.") == nil)
    zie("niet: verzendlijst", klus("Team Notion <team-updates@makenotion.com>", "Vraag", "Kun je ons laten weten wat je vindt?", lijst: true) == nil)
    zie("niet: phishing (ING via gmail)", klus("ING Klantenservice <ing.klant@gmail.com>", "Uw rekening", "Kun je vóór vandaag je gegevens bevestigen via deze link?") == nil)

    // MARK: Nog geen antwoord
    func v(_ id: String, _ g: String, _ aan: [String], _ o: String, _ t: String, _ d: Date) -> WachtOpAntwoord.Verstuurd {
      .init(id: id, gesprek: g, aan: aan, onderwerp: o, tekst: t, datum: d)
    }
    let verstuurd = [
      v("1", "g1", ["ingrid@bureau-dewit.nl"], "Offerte", "Kun je de offerte sturen?", dag(2026, 11, 12, 10)),
      v("2", "g2", ["piet@bos.nl"], "Bijlage", "Zie bijlage.", dag(2026, 11, 10, 10)),
      v("3", "g3", ["sanne@visser.nl"], "Dinsdag", "Heb je tijd dinsdag?", dag(2026, 11, 17, 10)),
      v("4", "g4", ["newsletter@brand.com"], "Remove", "Can you remove me from this list?", dag(2026, 11, 10, 10)),
      v("5", "g5", ["noreply@service.nl"], "Vraag", "Wanneer komt mijn pakket?", dag(2026, 11, 10, 10)),
      v("6", "g6", ["anna@firma.de"], "Termin", "Kannst du mir Bescheid geben, ob Dienstag passt.", dag(2026, 11, 11, 10)),
      v("7", "g7", ["john@acme.co.uk"], "Check", "Could you check this?", dag(2026, 11, 5, 10)),
      v("7b", "g7", ["john@acme.co.uk"], "Re: Check", "Any news?", dag(2026, 11, 13, 10)),
      v("8", "", ["eva@gmail.com"], "Etentje zaterdag?", "Zin om te komen eten?", dag(2026, 11, 11, 10)),
      v("9", "", ["tom@fiets.nl"], "Fietsen", "Zullen we zondag fietsen?", dag(2026, 11, 10, 9)),
      v("10", "g10", ["mila@x.nl"], "Oud", "Kun je dit nakijken?", dag(2026, 10, 1, 10)),
      v("11", "g11", ["kees@kees.nl"], "Sleutel", "Kun je de sleutel terugleggen?", dag(2026, 11, 11, 12)),
      v("12", "g12", ["piet@bos.nl"], "Re: Stukken", "Prima, dank je.\n\nOp 1 nov schreef Piet:\n> Kun je dat sturen?", dag(2026, 11, 12, 10)),
      v("13", "g13", ["messages-noreply@linkedin.com"], "Bericht", "Hoe gaat het?", dag(2026, 11, 10, 10)),
    ]
    let inbox = [
      WachtOpAntwoord.Ontvangen(gesprek: "g6", van: "anna@firma.de", onderwerp: "AW: Termin", datum: dag(2026, 11, 12, 8)),
      WachtOpAntwoord.Ontvangen(gesprek: "", van: "eva@gmail.com", onderwerp: "Re: Etentje zaterdag?", datum: dag(2026, 11, 12, 8)),
      WachtOpAntwoord.Ontvangen(gesprek: "", van: "kim@fiets.nl", onderwerp: "Re: Fietsen", datum: dag(2026, 11, 11, 8)),
      WachtOpAntwoord.Ontvangen(gesprek: "g11", van: "robin@kamelo.eu", onderwerp: "Re: Sleutel", datum: dag(2026, 11, 12, 8)),
      WachtOpAntwoord.Ontvangen(gesprek: "g1", van: "ingrid@bureau-dewit.nl", onderwerp: "Offerte", datum: dag(2026, 11, 11, 8)),
    ]
    let w = WachtOpAntwoord.wachten(verstuurd: verstuurd, inbox: inbox, eigen: eigen, nu: nu)
    let ids = w.map(\.mail.id)
    zie("wacht: precies 9, 11, 1, 7b (oudste eerst)", ids == ["9", "11", "1", "7b"], "\(ids)")
    // 12 nov 10:00 tot 18 nov 09:00 is 5 dagen en 23 uur: 5 hele dagen.
    zie("wacht: offerte 5 hele dagen", w.first { $0.mail.id == "1" }?.dagen == 5, "\(String(describing: w.first { $0.mail.id == "1" }?.dagen))")
    zie("wacht: een mail van vóór jouw vraag is geen antwoord", ids.contains("1"))
    zie("wacht: geen vraag telt niet", !ids.contains("2"))
    zie("wacht: na 1 dag nog niet", !ids.contains("3"))
    zie("wacht: nieuwsbrief en noreply niet", !ids.contains("4") && !ids.contains("5") && !ids.contains("13"))
    zie("wacht: Anna antwoordde", !ids.contains("6"))
    zie("wacht: jij schreef later opnieuw: alleen de nieuwste", !ids.contains("7") && ids.contains("7b"))
    zie("wacht: zonder gesprek-id op onderwerp beantwoord", !ids.contains("8"))
    zie("wacht: antwoord van een ander op onderwerp telt niet", ids.contains("9"))
    zie("wacht: ouder dan 30 dagen niet", !ids.contains("10"))
    zie("wacht: je eigen mail is geen antwoord", ids.contains("11"))
    zie("wacht: vraag alleen in het citaat telt niet", !ids.contains("12"))
    zie("wacht: wie", w.first { $0.mail.id == "1" }?.wie == ["ingrid@bureau-dewit.nl"])

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
