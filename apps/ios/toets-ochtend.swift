// Toets: Je ochtend (18 nov 2026, Gedeeld/Ochtend.swift en Dagstart.inhoud met mail en pakketten). Zonder netwerk, zonder
// agenda, zonder sleutelhanger: alleen de regels. Echte UserDefaults worden niet aangeraakt (eigen suite, daarna weg).
//   sh toets-ochtend.sh
import Foundation

@main struct ToetsOchtend {
  static var goed = 0, fout = 0
  static func ok(_ b: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if b { goed += 1; print("ok    \(naam)") } else { fout += 1; print("FOUT  \(naam)  \(uitleg())") }
  }

  static func main() {
    var ams = Calendar(identifier: .gregorian); ams.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
    let f = DateFormatter(); f.calendar = ams; f.timeZone = ams.timeZone; f.dateFormat = "yyyy-MM-dd HH:mm"
    func t(_ s: String) -> Date { f.date(from: s)! }
    let nu = t("2026-11-18 07:30")

    // Mail: 7 dagen, nieuwste eerst.
    let mails = [Ochtend.Mail(van: "Eva de Jong", onderwerp: "Vrijdag?", datum: t("2026-11-17 16:00")),
                 Ochtend.Mail(van: "Belastingdienst", onderwerp: "Voorlopige aanslag", datum: t("2026-11-18 07:12")),
                 Ochtend.Mail(van: "Oud", onderwerp: "Vorige maand", datum: t("2026-11-01 09:00"))]
    let k = Ochtend.kiesMail(mails, nu: nu)
    ok(k.map(\.van) == ["Belastingdienst", "Eva de Jong"], "mail: 7 dagen, nieuwste eerst", "\(k.map(\.van))")
    ok(Ochtend.mailRegel(k) == "2 belangrijke mails, Belastingdienst eerst.", "mailregel twee", Ochtend.mailRegel(k) ?? "nil")
    ok(Ochtend.mailRegel([k[1]]) == "Belangrijke mail van Eva de Jong.", "mailregel één", Ochtend.mailRegel([k[1]]) ?? "nil")
    ok(Ochtend.mailRegel([]) == nil, "geen mail: geen regel")

    // Pakketten: bezorgd valt weg, met status eerst, ouder dan 7 dagen weg.
    let p = [Ochtend.Pakket(vervoerder: "PostNL", titel: "3SABC", status: nil, sinds: t("2026-11-17 10:00")),
             Ochtend.Pakket(vervoerder: "DHL", titel: "JVGL1", status: "Wordt vandaag bezorgd tussen 10:00 en 14:00.", sinds: t("2026-11-16 10:00")),
             Ochtend.Pakket(vervoerder: "DHL", titel: "JVGL2", status: "Bezorgd", sinds: t("2026-11-17 09:00")),
             Ochtend.Pakket(vervoerder: "DPD", titel: "0123", status: nil, sinds: t("2026-11-02 09:00"))]
    let kp = Ochtend.kiesPakketten(p, nu: nu)
    ok(kp.map(\.titel) == ["JVGL1", "3SABC"], "pakketten: status eerst, bezorgd en oud weg", "\(kp.map(\.titel))")
    ok(Ochtend.pakketRegel(kp) == "2 pakketten onderweg. DHL: Wordt vandaag bezorgd tussen 10:00 en 14:00.", "pakketregel", Ochtend.pakketRegel(kp) ?? "nil")
    ok(Ochtend.pakketRegel([kp[1]]) == "PostNL: onderweg.", "pakketregel zonder status", Ochtend.pakketRegel([kp[1]]) ?? "nil")
    ok(!Ochtend.bezorgd("Wordt vandaag bezorgd") && Ochtend.bezorgd("Afgeleverd bij de buren"), "bezorgd herkennen")

    // De melding: alleen mail of alleen een pakket is genoeg voor een melding; volgorde agenda, mail, pakketten.
    let alleenMail = Dagstart.inhoud(om: nu, afspraken: [], herinneringen: [], weer: nil, trein: nil, vluchten: [], mail: k, kal: ams)
    ok(alleenMail != nil, "alleen mail: wel een melding")
    ok(alleenMail?.titel == "Je ochtend", "titel Je ochtend", alleenMail?.titel ?? "nil")
    let afs = [Dagstart.Afspraak(titel: "Tandarts", begin: t("2026-11-18 09:00"), eind: t("2026-11-18 09:30"), plek: "Oudegracht 112, Utrecht")]
    let vol = Dagstart.inhoud(om: nu, afspraken: afs, herinneringen: [], weer: nil, trein: nil, vluchten: [], mail: k, pakketten: kp, kal: ams)?.tekst ?? ""
    print("Je ochtend-voorbeeld:\n\(vol)\n")
    let regels = vol.split(separator: "\n").map(String.init)
    ok(regels.count == 3 && regels[0].hasPrefix("1 afspraak.") && regels[1].hasPrefix("2 belangrijke") && regels[2].hasPrefix("2 pakketten"), "volgorde agenda, mail, pakketten", "\(regels)")
    let zonderAgenda = Dagstart.inhoud(om: nu, afspraken: [], herinneringen: [], weer: nil, trein: nil, vluchten: [], pakketten: kp, agenda: false, kal: ams)?.tekst ?? ""
    ok(!zonderAgenda.contains("Geen afspraken"), "agenda uit: geen 'Geen afspraken.'", zonderAgenda)
    ok(Dagstart.inhoud(om: nu, afspraken: [], herinneringen: [], weer: nil, trein: nil, vluchten: [], kal: ams) == nil, "niets: geen melding")

    // Delen: standaard aan, uit blijft uit. Een eigen suite, nooit de echte instellingen.
    let suite = "toets-ochtend-\(UUID().uuidString)"
    let w = UserDefaults(suiteName: suite)!
    ok(Ochtend.Deel.allCases.allSatisfy { Ochtend.aan($0, in: w) }, "alle delen standaard aan")
    w.set(false, forKey: Ochtend.Deel.mail.sleutel)
    ok(!Ochtend.aan(.mail, in: w) && Ochtend.aan(.weer, in: w), "mail uit, weer aan")
    w.removePersistentDomain(forName: suite)

    ok(Ochtend.kort("Een hele lange onderwerpregel die maar doorgaat en doorgaat.", 20).count == 20, "kort knipt op 20")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
