// Toetst welke vragen over Melo zelf gaan (App/OverMelo.swift) en dat het vaste antwoord klopt. Op deze Mac: sh toets-overmelo.sh
import Foundation

@main struct ToetsOverMelo {
  nonisolated(unsafe) static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String) { if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam) } }

  static func main() {
    let wel = [
      "Can you tell me what's possible to do with mellow I want to know about your automations about how private you are and why I should pick you because of instead of ChatGPT",
      "What can you do?", "what can you do for me", "Wat kun je allemaal?", "wat kan melo", "Was kannst du?",
      "Wie ben je?", "Who are you?", "Wat is Melo?", "Was ist Melo?",
      "Hoe privé ben je?", "How private are you?", "Are you really private?", "Ben je veilig?", "Waar gaan mijn gesprekken heen?",
      "Waarom zou ik jou gebruiken in plaats van ChatGPT?", "Why should I use you instead of ChatGPT?", "Is Melo beter dan ChatGPT?",
      "Was ist der Unterschied zu ChatGPT?", "Welke automatiseringen heb je?", "What are your automations?",
    ]
    let niet = [
      "Wat kun je doen tegen hoofdpijn?", "What can you do about a sore throat?", "Hoe laat is het in Tokio?",
      "Schrijf een mail aan mijn baas", "Plan mijn week", "Wat is een goede naam voor een kat?", "How do I make pancakes?",
      "Waar is het station?", "Why is the sky blue?", "Hoe veilig is paracetamol?",
    ]
    for v in wel { check(OverMelo.isVraag(v), "over Melo: \(v.prefix(50))") }
    for v in niet { check(!OverMelo.isVraag(v), "gewone vraag: \(v)") }

    let en = OverMelo.antwoord(taal: "en", zoeken: true), nl = OverMelo.antwoord(taal: "nl", zoeken: false), de = OverMelo.antwoord(taal: "de", zoeken: true)
    check(en.contains("**What I can do**") && en.contains("**What leaves your iPhone**") && en.contains("ChatGPT") && en.contains("tap the search term"), "Engels: drie blokken, zoeken erbij")
    check(nl.contains("**Wat ik kan**") && !nl.contains("zoekterm"), "Nederlands zonder zoeken: geen zoekregel")
    // 8 nov: geen onjuiste beloften meer (inventaris "Onjuiste beloften").
    for a in [en, nl, de] {
      check(!a.contains("geen enkele server") && !a.contains("no server at all") && !a.contains("keinem Server"), "nooit \"geen enkele server\"")
      check(!a.contains("Alleen een zoekterm") && !a.contains("Only a search term") && !a.contains("Nur ein Suchbegriff"), "nooit \"alleen een zoekterm gaat naar buiten\"")
    }
    check(nl.contains("OpenStreetMap") && nl.contains("Apple"), "zegt wat er naar buiten gaat voor openingstijden en plekken")
    check(nl.contains("pas na jouw ja (ook via Siri en de actieknop)"), "ja-belofte geldt nu ook voor Siri en de actieknop")
    check(nl.contains("mail klaarzetten in Mail") && nl.contains("Mijn papieren"), "mail en Mijn papieren zijn Free")
    let metAlles = OverMelo.antwoord(taal: "nl", stand: MeloStand(zoeken: true, gemma: true, ns: true, connectors: ["Outlook", "Gmail"], whatsapp: true, plaatjes: true, woning: true, proactief: ["dagstart", "regen"], spraakgesprek: true))
    check(metAlles.contains("NS") && metAlles.contains("Gemma 4") && metAlles.contains("Outlook, Gmail") && metAlles.contains("24 uur") && metAlles.contains("Lampen") && metAlles.contains("je dag in de ochtend, regen op komst") && metAlles.contains("met je stem"), "alles aan: elk ding staat erin")
    check(!nl.contains("NS") && !nl.contains("Lampen") && !nl.contains("WhatsApp") && !nl.contains("Gemma"), "alles uit: niets wat uit staat")
    check(de.contains("**Was ich kann**") && de.contains("Automatisierungen"), "Duits")
    check(!MeloRegels.lekt(en) && !MeloRegels.lekt(nl) && !MeloRegels.lekt(de), "het antwoord zelf telt niet als lek")
    check(!en.contains("WhatsApp") && !en.contains("Plus"), "niets wat niet in de bouw zit (WhatsApp, Plus)")
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
