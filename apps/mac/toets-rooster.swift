// Toets Rooster (30 nov 2026): schoolrooster via de agenda-link (Rooster.swift, op de Mac en de iPhone hetzelfde bestand).
// Geschreven door een aparte agent (docs/testen/TOETS-EERST.md), zonder de app-code aan te passen.
// - link(in:): webcal/webcals/https naar .ics, ical, /calendar, /agenda, /feed, format=ics of naar Magister/Somtoday/Zermelo,
//   ook midden in tekst en met leestekens erachter; geen http, javascript, ftp, links zonder host of punt, gewone webpagina's.
// - webcal(): alleen het schema verandert. bron(): de drie merken.
// - isVraag: koppelvragen true, roostervragen over de inhoud false; grensgevallen met hun HUIDIGE uitkomst (⚠).
// - zonderLink: elke agenda-link wordt [agenda-link], andere links en tekst blijven staan; daarna vindt link(in:) niets meer.
// - bericht/uitBericht heen en terug.
// - Willekeurige invoer (vast zaad, ZAAD=… voor een ander): geen crash, en zonderLink(x) laat nooit een link over die link(in:) vindt.
// Compileren: toets-rooster.sh (Rooster.swift + een stub voor L).
import Foundation

nonisolated(unsafe) var goed = 0, fout = 0
nonisolated(unsafe) var grens: [String] = []
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("✗ \(naam)") } }
func grensVraag(_ t: String, _ nu: Bool, _ waarom: String) {
  let echt = Rooster.isVraag(t)
  check(echt == nu, "grensgeval isVraag veranderd: \"\(t)\" gaf \(echt), vastgelegd \(nu)")
  grens.append("isVraag(\"\(t)\") = \(echt): \(waarom)")
}
func grensLink(_ t: String, _ nu: Bool, _ waarom: String) {
  let echt = Rooster.link(in: t) != nil
  check(echt == nu, "grensgeval link veranderd: \"\(t)\" gaf \(echt), vastgelegd \(nu)")
  grens.append("link(in: \"\(t)\") \(echt ? "vindt een link" : "vindt niets"): \(waarom)")
}

struct Zaadreeks { var s: UInt64
  mutating func volgende() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var z = s; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
  mutating func tot(_ n: Int) -> Int { n <= 0 ? 0 : Int(volgende() % UInt64(n)) }
  mutating func kies<T>(_ a: [T]) -> T { a[tot(a.count)] }
  mutating func kans(_ p: Int) -> Bool { tot(100) < p }
}

// MARK: link(in:)

func linkToetsen() {
  // Wat een agenda-link is (sinds 30 nov strenger): webcal/webcals altijd; https bij een pad op .ics, format=ics/ical in de query,
  // of een host onder magister.net, somtoday.nl, som.today, zportal.nl of zermelo.nl mét ical/calendar/agenda/rooster/feed/ics in het pad.
  let ja: [(String, String)] = [
    ("webcal://rooster.school.nl/abc123", "webcal://rooster.school.nl/abc123"),
    ("webcals://rooster.school.nl/abc123", "webcals://rooster.school.nl/abc123"),
    ("WEBCAL://Rooster.School.nl/X", "WEBCAL://Rooster.School.nl/X"),
    ("webcal://a.nl/x", "webcal://a.nl/x"),
    ("https://example.com/rooster.ics", "https://example.com/rooster.ics"),
    ("https://example.com/ROOSTER.ICS", "https://example.com/ROOSTER.ICS"),
    ("https://example.com/r.ics?token=abc", "https://example.com/r.ics?token=abc"),
    ("https://example.com/export?format=ics", "https://example.com/export?format=ics"),
    ("https://example.com/export?x=1&format=ical", "https://example.com/export?x=1&format=ical"),
    ("https://school.magister.net/api/ical/123", "https://school.magister.net/api/ical/123"),
    ("https://school.magister.net/agenda/feed", "https://school.magister.net/agenda/feed"),
    ("https://magister.net/calendar/x", "https://magister.net/calendar/x"),
    ("https://api.somtoday.nl/rooster/x", "https://api.somtoday.nl/rooster/x"),
    ("https://som.today/feed/x", "https://som.today/feed/x"),
    ("https://school.zportal.nl/api/v3/ical?token=x", "https://school.zportal.nl/api/v3/ical?token=x"),
    ("https://school.zermelo.nl/calendar", "https://school.zermelo.nl/calendar"),
  ]
  for (t, verwacht) in ja { check(Rooster.link(in: t)?.absoluteString == verwacht, "link hoort \(verwacht): \"\(t)\" gaf \(Rooster.link(in: t)?.absoluteString ?? "nil")") }

  // Midden in tekst, met leestekens erachter.
  let midden: [(String, String)] = [
    ("Hier is mijn rooster: webcal://rooster.school.nl/abc123 kun je die koppelen?", "webcal://rooster.school.nl/abc123"),
    ("link webcal://rooster.school.nl/abc123.", "webcal://rooster.school.nl/abc123"),
    ("link webcal://rooster.school.nl/abc123,", "webcal://rooster.school.nl/abc123"),
    ("(webcal://rooster.school.nl/abc123)", "webcal://rooster.school.nl/abc123"),
    ("[webcal://rooster.school.nl/abc123]", "webcal://rooster.school.nl/abc123"),
    ("{webcal://rooster.school.nl/abc123}", "webcal://rooster.school.nl/abc123"),
    ("wat?webcal://rooster.school.nl/abc123!?", "webcal://rooster.school.nl/abc123"),
    ("mijn rooster https://example.com/rooster.ics.", "https://example.com/rooster.ics"),
    ("mijn rooster (https://example.com/rooster.ics)", "https://example.com/rooster.ics"),
    ("mijn rooster https://example.com/rooster.ics;", "https://example.com/rooster.ics"),
    ("mijn rooster https://example.com/rooster.ics), toch?", "https://example.com/rooster.ics"),
    ("\"https://example.com/rooster.ics\"", "https://example.com/rooster.ics"),
    ("<https://example.com/rooster.ics>", "https://example.com/rooster.ics"),
    ("eerst https://nos.nl/nieuws en dan https://example.com/r.ics", "https://example.com/r.ics"),
    ("regel 1\nhttps://school.magister.net/ical/abc\nregel 3", "https://school.magister.net/ical/abc"),
    ("tab\thttps://api.somtoday.nl/rooster/x\tklaar", "https://api.somtoday.nl/rooster/x"),
    ("rooster:webcal://a.nl/x", "webcal://a.nl/x"),
  ]
  for (t, verwacht) in midden { check(Rooster.link(in: t)?.absoluteString == verwacht, "link midden in tekst hoort \(verwacht): \"\(t)\" gaf \(Rooster.link(in: t)?.absoluteString ?? "nil")") }

  let nee = [
    "http://example.com/rooster.ics", "http://school.magister.net/ical/x", "HTTP://example.com/r.ics",
    "javascript:alert(1)", "javascript://example.com/rooster.ics", "javascript://%0Aalert(1)//.ics",
    "ftp://example.com/rooster.ics", "file:///Users/x/rooster.ics", "data:text/calendar,BEGIN:VCALENDAR",
    "webcal://", "webcal:///pad.ics", "webcal://localhost/rooster", "https://localhost/r.ics", "https:///r.ics",
    "webcal://rooster/abc", "https://intranet/calendar", "webcal://a.b", "webcal://.nl/x", "https://.nl/r.ics",
    "https://nos.nl/nieuws", "https://www.google.com/", "https://example.com/blog/post-1", "https://example.com/?q=hallo",
    "geen link hier", "", "www.example.com/rooster.ics", "example.com/rooster.ics",
    "mailto:juf@school.nl", "tel:+31612345678",
    // Eerst wel een agenda-link, sinds 30 nov niet meer: gewone webpagina's met een agenda-achtig woord.
    "https://www.example.com/blog/agenda-voor-de-vergadering", "https://www.example.com/feed", "https://www.example.com/rss/feed.xml",
    "https://github.com/x/y/blob/main/ical.md", "https://www.thuisarts.nl/medical-info", "https://example.com/technical/docs",
    "https://calendar.google.com/calendar/u/0/r", "https://example.com/calendar/123", "https://example.com/export/ical/123",
    // Een host met een merknaam erin is geen bron meer (alleen het echte domein).
    "https://magisterium.example.org/blog", "https://magisterium.example.org/ical", "https://somtoday.evil.example/rooster",
    "https://evilmagister.net/ical", "https://magister.net.evil.example/ical", "https://zermelo.nl.evil.example/calendar",
    // Wel het domein, maar geen roosterpad.
    "https://school.magister.net/", "https://school.magister.net/api/personen", "https://som.today/x", "https://school.zportal.nl/",
  ]
  for t in nee { check(Rooster.link(in: t) == nil, "link hoort nil: \"\(t)\" gaf \(Rooster.link(in: t)?.absoluteString ?? "nil")") }

  // Grensgevallen: zo werkt het nu.
  grensLink("xhttps://example.com/r.ics", false, "\\b ervoor: geen woordgrens tussen x en https, dus niets gevonden")
  grensLink("https://example.com/download?file=rooster.ics", false, "een .ics in de query (niet in het pad) en geen format=ics: geen agenda-link")
  // Sinds 30 nov: 'ics' alleen als /ics of .ics, en 'afspraken' telt als roosterwoord.
  for t in ["https://school.magister.net/api/personen/123/afspraken", "https://api.somtoday.nl/leerling/afspraken", "https://school.magister.net/ics/123",
            "https://school.zportal.nl/x.ics/feed"] {
    check(Rooster.link(in: t) != nil, "link hoort een agenda-link: \"\(t)\"")
  }
  for t in ["https://school.magister.net/statistics", "https://school.magister.net/physics", "https://api.somtoday.nl/lyrics",
            "https://school.zportal.nl/topics/x", "https://som.today/basics"] {
    check(Rooster.link(in: t) == nil, "link hoort nil (ics als losse letters): \"\(t)\" gaf \(Rooster.link(in: t)?.absoluteString ?? "nil")")
  }
  grensLink("https://example.com/r.ics", true, "elke https-host met een pad op .ics telt (niet alleen schoolsystemen); dat is de bedoeling")
}

// MARK: webcal, bron

func webcalToetsen() {
  let ins = [
    "https://example.com/r.ics?token=abc&x=1", "webcal://rooster.school.nl/abc123", "webcals://ab.nl/c?d=e",
    "https://school.magister.net/api/personen/123/afspraken.ics?van=2026-01-01#x", "https://user@example.com:8443/feed/a%20b?q=%2F",
    "https://example.com/pad/met%C3%A9/r.ics",
  ]
  for s in ins {
    guard let u = URL(string: s), let w = Rooster.webcal(u) else { check(false, "webcal gaf nil voor \(s)"); continue }
    check(w.scheme == "webcal", "webcal zet schema om: \(s) gaf \(w.scheme ?? "nil")")
    let a = URLComponents(url: u, resolvingAgainstBaseURL: false)!, b = URLComponents(url: w, resolvingAgainstBaseURL: false)!
    check(a.percentEncodedHost == b.percentEncodedHost, "webcal houdt host: \(s)")
    check(a.percentEncodedPath == b.percentEncodedPath, "webcal houdt pad: \(s)")
    check(a.percentEncodedQuery == b.percentEncodedQuery, "webcal houdt query: \(s)")
    check(a.port == b.port && a.user == b.user && a.fragment == b.fragment, "webcal houdt poort/gebruiker/fragment: \(s)")
    check(Rooster.isAgendaLink(w), "na webcal() is het nog steeds een agenda-link: \(s)")
  }
  if let u = URL(string: "webcals://a.b/c"), let w = Rooster.webcal(u) {
    grens.append("webcal(webcals://…) = \(w.absoluteString): de 's' (versleuteld) valt weg; https wordt ook webcal://. Of Agenda dat daarna echt via https ophaalt, staat alleen in de opmerking in de code, niet in een toets")
  }

  let bronnen: [(String, Rooster.Bron)] = [
    ("https://school.magister.net/x", .magister), ("webcal://MAGISTER.net/x", .magister), ("https://magister.net/x", .magister),
    ("https://api.somtoday.nl/x", .somtoday), ("https://som.today/x", .somtoday), ("webcal://SomToday.nl/x", .somtoday),
    ("https://school.zportal.nl/x", .zermelo), ("https://school.zermelo.nl/x", .zermelo), ("webcals://ZERMELO.nl/x", .zermelo),
    ("https://example.com/r.ics", .anders), ("webcal://rooster.school.nl/x", .anders),
    ("https://magisterium.example.org/x", .anders), ("https://somtoday.evil.example/x", .anders), ("https://evilmagister.net/x", .anders),
    ("https://magister.net.evil.example/x", .anders), ("https://notzportal.nl/x", .anders), ("https://som.today.evil.example/x", .anders),
  ]
  for (s, b) in bronnen { check(Rooster.bron(URL(string: s)!) == b, "bron(\(s)) hoort \(b), gaf \(Rooster.bron(URL(string: s)!))") }
}

// MARK: isVraag

func vraagToetsen() {
  let ja = ["koppel mijn schoolrooster", "Koppel mijn schoolrooster", "zet Magister in Melo", "mijn rooster van Somtoday in mijn agenda",
            "Kun je mijn lesrooster toevoegen?", "verbind zermelo met mijn agenda", "Ik wil mijn rooster koppelen", "rooster in melo zetten",
            "Somtoday agenda", "add magister to my calendar", "sync somtoday", "MAGISTER KOPPELEN"]
  for t in ja { check(Rooster.isVraag(t), "isVraag hoort true: \"\(t)\"") }
  let nee = ["wat heb ik morgen", "hoe laat begint school", "wat heb ik morgen het eerste uur", "heb ik morgen gym?",
             "ik heb morgen een toets wiskunde", "hoe laat is het", "zet een wekker om 7 uur", "voeg melk toe aan mijn lijstje",
             "wat staat er in mijn agenda vandaag", "koppel mijn Google-account", "", "magister", "wat is somtoday?"]
  for t in nee { check(!Rooster.isVraag(t), "isVraag hoort false: \"\(t)\"") }

  grensVraag("wat staat er morgen op mijn schoolrooster", true, "elke zin met 'schoolrooster' of 'lesrooster' wordt de koppelkaart, ook een vraag over wat je morgen hebt")
  grensVraag("lesrooster van morgen?", true, "zelfde: 'lesrooster' alleen is genoeg")
  grensVraag("staat mijn toets in de magister agenda?", true, "merk + 'agenda' telt als koppelvraag, ook als je naar de inhoud vraagt")
  grensVraag("ik verzet mijn afspraak, staat dat in magister?", true, "'verzet' bevat 'zet'; merk + 'zet' = koppelvraag")
  grensVraag("Magister roostert mijn toetsen verkeerd", true, "'roostert' bevat 'rooster'")
  grensVraag("hoe log ik in op magister, de link werkt niet", true, "'link' als doe-woord: een inlogvraag wordt de koppelkaart")
  grensVraag("add my school timetable to my calendar", false, "Engels zonder merknaam: 'timetable'/'schedule' kent isVraag niet")
  grensVraag("connect my school schedule", false, "zelfde, Engels zonder merknaam")
  grensVraag("Stundenplan in meinen Kalender", false, "Duits kent isVraag niet")
  grensVraag("mijn rooster van mijn werk in mijn agenda zetten", true, "elk rooster (ook werk of sport) + 'in mijn agenda' wordt de schoolroosterkaart")
  grensVraag("wat heb ik morgen volgens mijn rooster", false, "'rooster' zonder doe-woord: goed, gaat naar het model")
}

// MARK: zonderLink

func zonderLinkToetsen() {
  let gevallen: [(String, String)] = [
    ("koppel webcal://rooster.school.nl/abc123 alsjeblieft", "koppel [agenda-link] alsjeblieft"),
    ("https://example.com/r.ics", "[agenda-link]"),
    ("twee: webcal://a.nl/1 en webcals://b.nl/2", "twee: [agenda-link] en [agenda-link]"),
    ("nieuws https://nos.nl/nieuws en rooster https://api.somtoday.nl/rooster/x", "nieuws https://nos.nl/nieuws en rooster [agenda-link]"),
    ("blog https://www.example.com/feed en https://www.thuisarts.nl/medical-info blijven", "blog https://www.example.com/feed en https://www.thuisarts.nl/medical-info blijven"),
    ("mijn rooster: https://example.com/rooster.ics.", "mijn rooster: [agenda-link]."),
    ("mijn rooster (https://example.com/rooster.ics)", "mijn rooster ([agenda-link])"),
    ("https://example.com/r.ics), toch?", "[agenda-link]), toch?"),
    ("onveilig http://example.com/r.ics blijft", "onveilig http://example.com/r.ics blijft"),
    ("geen link 🎒 é ü 日本", "geen link 🎒 é ü 日本"),
    ("👩‍👩‍👧 webcal://a.nl/x 👍🏽", "👩‍👩‍👧 [agenda-link] 👍🏽"),
    ("", ""),
  ]
  for (in_, uit) in gevallen { check(Rooster.zonderLink(in_) == uit, "zonderLink(\"\(in_)\") hoort \"\(uit)\", gaf \"\(Rooster.zonderLink(in_))\"") }

  // Met leestekens erachter: link(in:) vindt hem (die knipt de leestekens eraf), dus zonderLink moet hem ook weghalen.
  let leestekens = ["mijn rooster: https://example.com/rooster.ics.", "mijn rooster (https://example.com/rooster.ics)",
                    "https://example.com/rooster.ics, toch?", "webcal://a.nl/x.", "zie https://school.magister.net/ical/x)", "\"https://example.com/r.ics\"", "'webcal://a.nl/x'", "https://example.com/r.ics>",
                    "https://example.com/r.ics!", "https://example.com/r.ics?", "[https://example.com/r.ics]"]
  for t in leestekens {
    let z = Rooster.zonderLink(t)
    check(Rooster.link(in: z) == nil, "na zonderLink vindt link(in:) nog iets in \"\(t)\" → \"\(z)\" (link \(Rooster.link(in: z)?.absoluteString ?? ""))")
    check(z.contains("[agenda-link]"), "zonderLink haalt de link weg in \"\(t)\" → \"\(z)\"")
  }
}

// MARK: bericht

func berichtToetsen() {
  let links = ["webcal://rooster.school.nl/abc123", "https://example.com/r.ics?token=abc&x=1", "https://school.magister.net/ical/y",
               "webcals://a.nl/%C3%A9.ics"]
  for s in links {
    let u = URL(string: s)!
    let b = Rooster.bericht(link: u)
    check(b.hasPrefix(Rooster.merk), "bericht begint met het merk: \(s)")
    check(Rooster.uitBericht(b)?.link == u, "heen en terug geeft dezelfde link: \(s) → \(Rooster.uitBericht(b)?.link?.absoluteString ?? "nil")")
  }
  let leeg = Rooster.bericht(link: nil)
  check(leeg == Rooster.merk, "bericht zonder link is alleen het merk")
  if let r = Rooster.uitBericht(leeg) { check(r.link == nil, "zonder link: nil-link") } else { check(false, "uitBericht(merk) gaf nil") }
  check(Rooster.uitBericht("hallo webcal://a.nl/x") == nil, "tekst zonder merk → nil")
  check(Rooster.uitBericht("") == nil, "lege tekst → nil")
  check(Rooster.uitBericht(" " + Rooster.merk + "\nwebcal://a.nl/x") == nil, "merk niet vooraan → nil")
  if let r = Rooster.uitBericht(Rooster.merk + "\nhttp://a.nl/x.ics") { check(r.link == nil, "merk met http-link → nil-link") } else { check(false, "merk met http-link gaf nil") }
}

// MARK: willekeurig

func willekeurig(_ zaad: UInt64) {
  var r = Zaadreeks(s: zaad)
  let schema = ["webcal://", "webcals://", "https://", "http://", "HTTPS://", "WebCal://", "javascript:", "ftp://", "https:/", "https:///", "webcal:", ""]
  let host = ["a.nl", "school.magister.net", "api.somtoday.nl", "som.today", "x.zermelo.nl", "localhost", "a", "日本.jp", "xn--e1a.xn--p1ai",
              "a..b", ".nl", "a.nl:443", "user:pw@a.nl", "[::1]", "1.2.3.4", "ä.de", ""]
  let pad = ["", "/", "/r.ics", "/r.ics?t=1", "/ical", "/calendar/x", "/agenda", "/feed", "/x?format=ics", "/%", "/%zz", "/a b", "/é", "/🎒",
             "/a\"b", "/a'b", "/a<b", "/a`b", "/..", "/x#frag", "/x?y=%20", "/" + String(repeating: "a", count: 300), "/x.ics.", "/x.ics)", "/x.ics),"]
  let staart = ["", ".", ",", ";", ":", "!", "?", ")", "]", "}", ").", "...", "?!", "\u{200B}", "\u{FEFF}", "\u{0301}", "️", "\n", " ", "’", "»"]
  let los = ["koppel", "mijn", "rooster", " ", "\n", "\t", "(", ")", "[", "<", ">", "\"", "'", "`", "🎒", "é", "日本語", "\u{202E}", "\0", "\\",
             "%", "#", "?", "&", "=", "://", "webcal", "https", ".ics", "magister", "[agenda-link]", "\u{1F469}\u{200D}\u{1F469}\u{200D}\u{1F467}"]
  var gevonden = 0, lekken: [String] = [], gezien = 0, leesteken = 0
  var anders: [String] = []
  for _ in 0..<20000 {
    var t = ""
    for _ in 0..<(1 + r.tot(6)) {
      if r.kans(55) { t += r.kies(schema) + r.kies(host) + r.kies(pad) + r.kies(staart) }
      else { t += r.kies(los) }
      if r.kans(30) { t += " " }
    }
    // Soms een willekeurig stuk unicode.
    if r.kans(15) { for _ in 0..<r.tot(8) { if let s = Unicode.Scalar(UInt32(r.tot(0x2FFFF))) { t.unicodeScalars.append(s) } } }
    gezien += 1
    if Rooster.link(in: t) != nil { gevonden += 1 }
    _ = Rooster.isVraag(t)
    _ = Rooster.uitBericht(Rooster.merk + "\n" + t)
    let z = Rooster.zonderLink(t)
    if let l = Rooster.link(in: z) {
      // Komt het lek doordat de ruwe treffer leestekens aan het eind heeft (die link(in:) wel en zonderLink niet afknipt)?
      let ruw = Rooster.linkPatroon.matches(in: z, range: NSRange(z.startIndex..., in: z)).compactMap { Range($0.range, in: z).map { String(z[$0]) } }
      if ruw.contains(where: { $0 != l.absoluteString && $0.hasPrefix(l.absoluteString) }) { leesteken += 1 } else { anders.append("\(t.debugDescription) → \(z.debugDescription) → \(l.absoluteString)") }
      lekken.append("\"\(t.debugDescription)\" → link \(l.absoluteString)")
    }
    if let u = Rooster.link(in: t) {
      let w = Rooster.webcal(u)
      if w?.scheme != "webcal" { lekken.append("webcal() faalt voor \(u.absoluteString)") }
      if Rooster.uitBericht(Rooster.bericht(link: u))?.link != u { lekken.append("heen en terug anders voor \(u.absoluteString)") }
    }
  }
  check(lekken.isEmpty, "willekeurig: \(lekken.count) van \(gezien) teksten houden na zonderLink een link die link(in:) vindt (of heen-en-terug faalt); eerste: \(lekken.prefix(5).joined(separator: "\n    "))")
  check(gevonden > 1000, "willekeurig: genoeg teksten met een agenda-link (\(gevonden))")
  print("willekeurig: \(gezien) teksten, \(gevonden) met een agenda-link, \(lekken.count) lekken, waarvan \(leesteken) door leestekens achter de link (zaad \(zaad))")
  if lekken.count > leesteken { print("lekken door iets anders dan leestekens: \(lekken.count - leesteken), bijvoorbeeld:"); for a in anders.prefix(6) { print("    " + a) } }
}

@main struct Toets {
  static func main() {
    linkToetsen(); webcalToetsen(); vraagToetsen(); zonderLinkToetsen(); berichtToetsen()
    let zaad = ProcessInfo.processInfo.environment["ZAAD"].flatMap(UInt64.init) ?? 20261130
    willekeurig(zaad)
    if !grens.isEmpty { print("\n⚠ grensgevallen (vastgelegd zoals het nu werkt):"); for g in grens { print("  - \(g)") } }
    print("\nRooster: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
