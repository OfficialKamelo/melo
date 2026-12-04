// Toetst Prijswijzigingen.koppel en .zegOp (18 nov 2026, dagfuncties stap 5): Wordt duurder koppelen aan een bewaard abonnement,
// zodat de kaart "Zeg op" kan tonen. Ook wat NIET mag: twee abonnementen die passen, een naam die past met een vreemd domein
// (phishing), een onbekende afzender, geen opzegweg. Op de Mac, zonder model.
// Draai: sh toets-zegop.sh
import Foundation

@main struct ToetsZegOp {
  static var goed = 0, fout = 0
  static func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") }
  }
  static let per = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 1))!
  static func w(_ naam: String) -> Prijswijzigingen.Wijziging {
    .init(naam: naam, per: per, oud: "€ 57,50", nieuw: "€ 61,50", meer: "€ 4,00", termijn: "per maand", notitie: "")
  }
  static func ab(_ naam: String, link: String? = nil, mail: String? = nil) -> Abonnement {
    Abonnement(naam: naam, prijs: nil, per: nil, begin: nil, looptijdMaanden: nil, opzegtermijn: nil, verlengt: true,
               proefTot: nil, opzegLink: link.flatMap(URL.init(string:)), opzegMail: mail)
  }
  static let ziggo = ab("Ziggo", link: "https://www.ziggo.nl/opzeggen")
  static let basic = ab("Basic-Fit", mail: "opzeggen@basic-fit.com")
  static let nrc = ab("NRC", link: "https://service.nrc.nl/opzeggen")
  static let videoland = ab("Videoland")
  static let nsFlex = ab("NS Flex", link: "https://www.ns.nl/abonnementen/opzeggen")
  static let lijst = [ziggo, basic, nrc, videoland, nsFlex]

  static func main() {
    func k(_ naam: String, _ d: String?, _ l: [Abonnement] = lijst) -> Abonnement? { Prijswijzigingen.koppel(w(naam), domein: d, aan: l) }

    // MARK: wel
    zie("ziggo: naam en domein", k("Ziggo", "mail.ziggo.nl") == ziggo)
    zie("basic-fit: andere naam, domein van het opzegadres", k("Basic-Fit Nederland", "news.basic-fit.com") == basic)
    zie("nrc: subdomein", k("NRC", "nieuws.nrc.nl") == nrc)
    zie("ziggo: afzendernaam Klantenservice, domein klopt", k("Klantenservice", "ziggo.nl") == ziggo)
    zie("basic-fit: hoofdletters en spatie", k("BASIC FIT", nil) == basic)
    zie("videoland: alleen naam (geen bekend domein)", k("Videoland", "videoland.com") == videoland)
    zie("ns: korte naam via domein", k("NS", "ns.nl") == nsFlex)
    zie("zonder domein: op naam", k("NRC", nil) == nrc)
    let z = Prijswijzigingen.zegOp(w("Ziggo"), domein: "ziggo.nl", aan: lijst)
    zie("zeg op ziggo: opzegpagina", z?.1 == .pagina(URL(string: "https://www.ziggo.nl/opzeggen")!), "\(String(describing: z?.1))")
    let b = Prijswijzigingen.zegOp(w("Basic-Fit"), domein: "basic-fit.com", aan: lijst)
    zie("zeg op basic-fit: opzegmail", b?.1 == .mail("opzeggen@basic-fit.com"), "\(String(describing: b?.1))")

    // MARK: niet
    zie("niet: onbekende afzender", k("Eneco", "eneco.nl") == nil)
    let spotify = ab("Spotify", link: "https://www.spotify.com/account/cancel"), familie = ab("Spotify Familie", link: "https://www.spotify.com/account/cancel")
    zie("niet: twee abonnementen op hetzelfde domein", k("Spotify", "spotify.com", [spotify, familie]) == nil)
    zie("niet: twee op naam zonder domein", k("Spotify", nil, [spotify, familie]) == nil)
    zie("niet: naam Ziggo uit vreemd domein (phishing)", k("Ziggo", "ziggo-betaal.com") == nil)
    zie("niet: korte naam zonder domein", k("NS", nil) == nil)
    zie("niet: lege lijst", k("Ziggo", "ziggo.nl", []) == nil)
    zie("niet: lege naam, onbekend domein", k("", "voorbeeld.nl") == nil)
    zie("zeg op videoland: geen opzegweg, dus geen knop", Prijswijzigingen.zegOp(w("Videoland"), domein: "videoland.com", aan: lijst) == nil)
    zie("koppel videoland zonder weg kan wel", k("Videoland", nil) == videoland)

    // Het domein komt mee uit MailVondsten en blijft bewaard (VondstenBewaar, JSON).
    let mail = MailInvoer(id: "z", vanNaam: "Ziggo", vanAdres: "service@mail.ziggo.nl", onderwerp: "Je prijs verandert",
                          tekst: "Nu betaal je € 57,50 per maand. Vanaf 1 januari 2027 wordt je maandbedrag € 61,50 per maand.")
    let vs = MailVondsten.vondsten(in: [mail], taal: "nl", nu: Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 18, hour: 9))!)
    if case .duurder(_, let dw)? = vs.first {
      zie("mail: domein bewaard", dw.domein == "mail.ziggo.nl", dw.domein ?? "nil")
      zie("mail: zeg op via bewaard domein", Prijswijzigingen.zegOp(dw, domein: dw.domein, aan: lijst)?.0 == ziggo)
      let terug = try? JSONDecoder().decode(MailVondst.self, from: JSONEncoder().encode(vs[0]))
      zie("bewaar: domein in JSON", terug == vs[0])
    } else { zie("mail: duurder gevonden", false, "\(vs)") }
    // Een vondst van vóór dit veld (zonder "domein") leest nog.
    let oud = #"{"duurder":{"mail":"x","_1":{"naam":"Ziggo","per":0,"meer":"€ 4,00","notitie":""}}}"#
    zie("bewaar: oude vondst zonder domein leest", (try? JSONDecoder().decode(MailVondst.self, from: Data(oud.utf8))) != nil)

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
