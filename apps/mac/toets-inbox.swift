// Toets voor Inbox tot wat telt (InboxTelt.swift, Muse-functies stap 7). Zonder mail. sh toets-inbox.sh
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (kreeg.isEmpty ? "" : " (kreeg: \(kreeg))")) } }
func L(_ nl: String, _ en: String) -> String { nl }

@main struct ToetsInbox {
  static func main() {
    let nu = Date()
    let u: Double = 3600
    let mails = [
      InboxMail(id: "1", van: "Bol.com", onderwerp: "Black Friday!", datum: nu, label: "reclame"),
      InboxMail(id: "2", van: "NRC", onderwerp: "De ochtend", datum: nu, label: "nieuwsbrief"),
      InboxMail(id: "3", van: "Sanne", onderwerp: "Kun je zaterdag?", datum: nu.addingTimeInterval(-2 * u), label: "vraag"),
      InboxMail(id: "4", van: "Belastingdienst", onderwerp: "Uw aanslag", datum: nu.addingTimeInterval(-5 * u), label: "belangrijk"),
      InboxMail(id: "5", van: "Collega", onderwerp: "Notulen", datum: nu.addingTimeInterval(-1 * u), label: "gewoon"),
      InboxMail(id: "6", van: "Oud", onderwerp: "Vraag van vorige maand", datum: nu.addingTimeInterval(-20 * 24 * u), label: "vraag"),
      InboxMail(id: "7", van: "Bank?", onderwerp: "Uw rekening is geblokkeerd", datum: nu, label: "verdacht"),
      InboxMail(id: "8", van: "Tom", onderwerp: "Al beantwoord", datum: nu, label: "vraag", beantwoord: true),
      InboxMail(id: "9", van: "Gelezen", onderwerp: "Gewoon en gelezen", datum: nu, gelezen: true, label: "gewoon"),
    ]
    let s = InboxTelt.stand(mails, nu: nu)
    check(s.rijen.map(\.id) == ["3", "4", "5"], "vraag, belangrijk, ongelezen; de rest niet", s.rijen.map(\.id).joined(separator: ","))
    check(s.stil == 2 && s.verdacht == 1, "twee stil, één verdacht")
    check(s.regel == "2 nieuwsbrieven en reclame stil · 1 verdacht weggelaten", "de regel eronder", s.regel)
    check(s.rijen.first?.waarom == "Vraagt om je antwoord", "waarom bij een vraag")
    check(!s.rijen.contains { $0.id == "7" }, "verdachte mail nooit in de lijst")
    check(!s.rijen.contains { $0.id == "6" }, "ouder dan 14 dagen niet")
    check(!s.rijen.contains { $0.id == "8" }, "al beantwoord niet")
    let veel = (0..<20).map { InboxMail(id: "v\($0)", van: "x", onderwerp: "y", datum: nu.addingTimeInterval(Double(-$0) * 60), label: "vraag") }
    check(InboxTelt.stand(veel, nu: nu).rijen.count == 7, "hooguit zeven")
    check(InboxTelt.stand(veel, nu: nu).rijen.first?.id == "v0", "bij gelijke punten de nieuwste eerst")
    check(InboxTelt.stand([], nu: nu).rijen.isEmpty && InboxTelt.stand([], nu: nu).regel.isEmpty, "lege inbox: niets")
    let oud = InboxTelt.stand([InboxMail(id: "a", van: "", onderwerp: "", datum: nu.addingTimeInterval(-6 * 24 * u), label: "vraag"),
                               InboxMail(id: "b", van: "", onderwerp: "", datum: nu, label: "belangrijk")], nu: nu)
    check(oud.rijen.first?.id == "b", "een verse belangrijke mail gaat voor een vraag van een week oud")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
