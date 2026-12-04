// Wat Melo in deze bouw echt kan, op één plek (8 nov 2026, "Wat kan Melo?" uit de echte mogelijkheden; "maak Melo
// volledig af"). OverMelo bouwt zijn antwoord hieruit, zodat het niets belooft wat hier uit staat. Elke regel zegt ook wat er
// van je iPhone af gaat. Free of Pro staat erbij (B26: Free = alles van nu; Pro = sterkere AI, later).
// Toets: sh toets-overmelo.sh
import Foundation

/// Wat er nu aan staat op dit toestel. De app vult dit (Mogelijkheden.nu); de toets vult het zelf.
struct MeloStand: Equatable {
  var zoeken = false          // zoekkaart (MELO_ZOEKEN en de schakelaar)
  var gemma = false           // Gemma 4 E4B staat op dit toestel
  var ns = false              // NS-koppeling aan en bereikbaar via de relay
  var connectors: [String] = []   // gekoppelde diensten: "Outlook", "Dropbox", "GitHub", "Gmail", "iCloud Mail", …
  var whatsapp = false        // Melo op WhatsApp gekoppeld
  var plaatjes = false        // Image Playground beschikbaar
  var woning = false          // HomeKit-koppeling aan
  var proactief: [String] = []    // aangezette meldingen: "dagstart", "regen", "vlucht"
  var spraakgesprek = false   // doorlopend praten gebouwd
  var bewaren = true          // Instellingen › Privacy › Gesprekken bewaren (standaard aan)
}

enum Mogelijkheden {
  /// Eén ding dat Melo kan. `naarBuiten`: wat er voor dit ding van je toestel af gaat (nil: niets).
  struct Ding { let tekst: String; let naarBuiten: String? }

  static func lijst(_ s: MeloStand, t: (String, String, String) -> String) -> [Ding] {
    var d: [Ding] = [
      Ding(tekst: t("Afspraken en herinneringen zetten, pas na jouw ja (ook via Siri en de actieknop)",
                    "Add events and reminders, only after you say yes (also via Siri and the Action button)",
                    "Termine und Erinnerungen eintragen, erst nach deinem Ja (auch über Siri und die Aktionstaste)"), naarBuiten: nil),
      // Een wekker zet Melo meteen als je erom vraagt, net als Siri (Wekker.swift): daarom niet onder "pas na jouw ja".
      Ding(tekst: t("Een wekker zetten als je erom vraagt", "Set an alarm when you ask", "Einen Wecker stellen, wenn du darum bittest"), naarBuiten: nil),
      Ding(tekst: t("Brieven, berichten en lijstjes schrijven, en een mail klaarzetten in Mail. Versturen doe je zelf",
                    "Write letters, messages and lists, and prepare an email in Mail. You send it yourself",
                    "Briefe, Nachrichten und Listen schreiben und eine E-Mail in Mail vorbereiten. Senden tust du selbst"), naarBuiten: nil),
      Ding(tekst: t("Foto's, brieven en pdf's lezen en in gewone woorden uitleggen, en ze bewaren in Mijn papieren",
                    "Read photos, letters and PDFs, explain them in plain words, and keep them in My papers",
                    "Fotos, Briefe und PDFs lesen, einfach erklären und in Meine Papiere aufbewahren"), naarBuiten: nil),
      Ding(tekst: t("Een pdf, Word-, PowerPoint- of Excel-bestand maken van een antwoord",
                    "Make a PDF, Word, PowerPoint or Excel file from an answer",
                    "Aus einer Antwort eine PDF-, Word-, PowerPoint- oder Excel-Datei machen"), naarBuiten: nil),
      Ding(tekst: t("Rekenen en datums uitrekenen zonder te gokken: verdelen, fooi, tijdzones, \"over drie weken\"",
                    "Do sums and dates without guessing: splitting, tips, time zones, \"in three weeks\"",
                    "Rechnen und Daten ohne Raten: aufteilen, Trinkgeld, Zeitzonen, \"in drei Wochen\""), naarBuiten: nil),
      Ding(tekst: t("Een reis, een tafel of kaartjes klaarzetten. Boeken en betalen doe je zelf",
                    "Prepare a trip, a table or tickets. You book and pay yourself",
                    "Eine Reise, einen Tisch oder Tickets vorbereiten. Buchen und bezahlen tust du selbst"),
           naarBuiten: t("Kaarten van Apple voor plekken", "Apple Maps for places", "Apple Karten für Orte")),
      Ding(tekst: t("Openingstijden, plekken, je route en het weer", "Opening hours, places, your route and the weather", "Öffnungszeiten, Orte, deine Route und das Wetter"),
           naarBuiten: t("Apple (kaarten, route, weer), de site van de winkel en OpenStreetMap: zij zien wat je zoekt, niet wie je bent",
                         "Apple (maps, route, weather), the shop's own site and OpenStreetMap: they see what you look up, not who you are",
                         "Apple (Karten, Route, Wetter), die Website des Geschäfts und OpenStreetMap: sie sehen, was du suchst, nicht wer du bist")),
      // Je dag in de ochtend is sinds 8 nov de dagstart (keuze 4), geen taak meer; die staat onder "Uit mezelf een melding".
      Ding(tekst: t("Automatiseringen, zoals elke avond klaar voor morgen of elke week sporten inplannen. iOS bepaalt het precieze moment",
                    "Automations, like getting ready for tomorrow every evening or planning workouts every week. iOS decides the exact moment",
                    "Automatisierungen, etwa jeden Abend bereit für morgen oder jede Woche Sport einplanen. iOS bestimmt den genauen Zeitpunkt"), naarBuiten: nil),
    ]
    // 8 nov (keuze van de maker): een foto die je meestuurt, blijft bij het bewaarde gesprek. Alleen als bewaren aan staat.
    if s.bewaren {
      d.append(Ding(tekst: t("Gesprekken bewaren, met de foto's die je meestuurt. Alleen op je iPhone, en je wist ze zelf",
                             "Keep your chats, with the photos you send. Only on your iPhone, and you delete them yourself",
                             "Gespräche aufbewahren, mit den Fotos, die du mitschickst. Nur auf deinem iPhone, und du löschst sie selbst"), naarBuiten: nil))
    }
    if s.zoeken {
      d.append(Ding(tekst: t("Iets opzoeken op het web, pas nadat jij op de zoekterm tikt", "Look things up on the web, only after you tap the search term", "Etwas im Web nachschlagen, erst nachdem du auf den Suchbegriff tippst"),
                    naarBuiten: t("de zoekterm, naar DuckDuckGo", "the search term, to DuckDuckGo", "der Suchbegriff, an DuckDuckGo")))
    }
    if s.ns {
      d.append(Ding(tekst: t("Treinen van NS: vertrektijden, je reis en storingen", "NS trains: departures, your journey and disruptions", "NS-Züge: Abfahrten, deine Reise und Störungen"),
                    naarBuiten: t("de stations, via de server van Kamelo naar NS", "the stations, via Kamelo's server to NS", "die Bahnhöfe, über den Server von Kamelo an NS")))
    }
    if s.woning { d.append(Ding(tekst: t("Lampen in Woning aan- en uitzetten, na jouw Ja", "Turn lights in Home on and off, after your Yes", "Lampen in Home ein- und ausschalten, nach deinem Ja"), naarBuiten: nil)) }
    if s.plaatjes { d.append(Ding(tekst: t("Plaatjes maken met Image Playground, op je iPhone", "Make images with Image Playground, on your iPhone", "Bilder mit Image Playground machen, auf deinem iPhone"), naarBuiten: nil)) }
    if s.spraakgesprek { d.append(Ding(tekst: t("Een gesprek met je stem, zonder te tikken", "A conversation with your voice, without tapping", "Ein Gespräch mit deiner Stimme, ohne zu tippen"), naarBuiten: nil)) }
    if !s.proactief.isEmpty {
      let namen = s.proactief.map { p -> String in
        switch p {
        case "dagstart": t("je dag in de ochtend", "your day in the morning", "dein Tag am Morgen")
        case "regen": t("regen op komst", "rain on the way", "Regen im Anmarsch")
        case "vlucht": t("je vlucht", "your flight", "dein Flug")
        default: p
        }
      }
      d.append(Ding(tekst: t("Uit mezelf een melding: ", "A heads-up on my own: ", "Von selbst ein Hinweis: ") + namen.joined(separator: ", "), naarBuiten: nil))
    }
    if !s.connectors.isEmpty {
      d.append(Ding(tekst: t("Lezen uit ", "Read from ", "Lesen aus ") + s.connectors.joined(separator: ", "),
                    naarBuiten: t("ik haal het daar rechtstreeks op; niets gaat via Kamelo", "I fetch it there directly; nothing goes through Kamelo", "ich hole es dort direkt; nichts läuft über Kamelo")))
    }
    if s.whatsapp {
      d.append(Ding(tekst: t("Melo op WhatsApp", "Melo on WhatsApp", "Melo auf WhatsApp"),
                    naarBuiten: t("via WhatsApp en de server van Kamelo; daar staat een gesprek hooguit 24 uur", "via WhatsApp and Kamelo's server; a chat stays there at most 24 hours", "über WhatsApp und den Server von Kamelo; ein Gespräch liegt dort höchstens 24 Stunden")))
    }
    return d
  }
}
