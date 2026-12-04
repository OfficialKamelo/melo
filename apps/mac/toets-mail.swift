// Toetst Mail beantwoorden en opruimen (Voorstellen.swift, MailLezen) met de echte Mail op deze Mac, op een map
// "Melo-toets" in plaats van de inkomende post. Er moet een mail met een vraag in die map staan. Draai: sh toets-mail.sh
import Foundation

var goed = 0, fout = 0
func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") } }

@main struct Toets {
  static func main() async {
    let bak = "mailbox \"Melo-toets\""
    let lees = """
    tell application "Mail"
      set rs to character id 30
      set us to character id 31
      set uit to ""
      repeat with m in (messages of \(bak))
        set uit to uit & (message id of m) & us & (sender of m) & us & (subject of m) & us & ((count of (headers of m whose name is "list-unsubscribe")) > 0 as text) & us & (content of m) & rs
      end repeat
      return uit
    end tell
    """
    guard let tekst = MailLezen.voer(lees) else { zie("Mail lezen", false, "geen antwoord van Mail"); exit(1) }
    let mails = tekst.split(separator: "\u{1E}").map { $0.split(separator: "\u{1F}", maxSplits: 4, omittingEmptySubsequences: false).map(String.init) }.filter { $0.count == 5 }
    zie("Mail lezen: \(mails.count) mail(s) in Melo-toets", !mails.isEmpty)
    guard let m = mails.first(where: { $0[2].contains("?") }) else { exit(1) }
    // Van jezelf telt normaal niet; hier is de testmail van jezelf, dus geen eigen adressen.
    zie("regel: '\(m[2])' vraagt om antwoord", VoorstelRegels.vraagtAntwoord(afzender: m[1], onderwerp: m[2], inhoud: m[4], lijst: m[3] == "true"))
    zie("regel: van jezelf niet", !VoorstelRegels.vraagtAntwoord(afzender: m[1], onderwerp: m[2], inhoud: m[4], lijst: false, eigen: [VoorstelRegels.adres(m[1]) ?? ""]))
    let antwoord = (try? await Antwoord.opties(m[2] + "\n\n" + VoorstelRegels.zonderCitaat(m[4])).first) ?? ""
    let wie = VoorstelRegels.naam(m[1]).split(separator: " ").first.map(String.init) ?? ""
    print("  voorstel: ✉️ \(wie): \(m[2]) → \(antwoord) Goed zo?")
    zie("model: één antwoord in het Nederlands", !antwoord.isEmpty && Antwoord.taal(antwoord).code == "nl", antwoord)
    zie("Ja: concept-antwoord op precies die mail", MailLezen.conceptAntwoord(antwoord, berichtID: m[0], bak: bak))
    try? await Task.sleep(for: .seconds(4))
    let inhoud = MailLezen.voer("tell application \"Mail\" to return content of (first message of mailbox \"Drafts\" of account 1 whose subject is \(MailLezen.tekst("Re: " + m[2])) and content contains \(MailLezen.tekst(String(antwoord.prefix(20)))))") ?? ""
    zie("concept met het antwoord staat in Concepten", inhoud.contains(String(antwoord.prefix(20))), inhoud)
    zie("onbekende mail: geen concept", !MailLezen.conceptAntwoord("x", berichtID: "bestaat-niet@example.com", bak: bak))
    let (n, map) = MailLezen.archiveer([m[0]], bak: bak)
    zie("opruimen: verplaatst naar '\(map)', niets verwijderd", n == 1 && !map.isEmpty, "\(n) \(map)")
    let over = MailLezen.voer("tell application \"Mail\" to return (count of messages of \(bak)) as text")
    let daar = MailLezen.voer("tell application \"Mail\" to return (count of (messages of mailbox \"\(map)\" whose message id is \(MailLezen.tekst(m[0])))) as text")
    zie("opruimen: weg uit de map, terug te vinden in '\(map)'", over == "0" && daar == "1", "\(over ?? "-") \(daar ?? "-")")
    print("\n\(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
  }
}
