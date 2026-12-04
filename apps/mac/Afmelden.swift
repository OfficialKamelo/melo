// Nieuwsbrieven afmelden (3 nov 2026: "kunnen we abonnementen beheren ook toevoegen aan melo? dit is namelijk echt
// een strakke feature", met een screenshot van Gmail › Abonnementen; plan: docs/melo-ios/ABONNEMENTEN.md in kamelo-prive).
// Melo leest in Mail alleen afzender, datum, gelezen ja/nee en de koppen List-Unsubscribe en List-Unsubscribe-Post, zet de
// afzenders op een rij en meldt je af na jouw tik:
// - kan de afzender het met één klik (RFC 8058): één POST vanaf deze Mac naar de link uit de kop;
// - anders een afmeldmail die Melo klaarzet in Mail (versturen doe jij), of de afmeldpagina in je browser.
// Melo volgt nooit een link uit de tekst van een mail, alleen uit de kop. Er zit geen server van Kamelo tussen.
import Foundation

/// De regels, los van Mail (toets-afmelden.sh).
enum AfmeldRegels {
  enum Route: Equatable {
    /// RFC 8058: een POST met "List-Unsubscribe=One-Click" naar deze https-link.
    case eenKlik(URL)
    /// Een afmeldmail naar dit mailto-adres.
    case mail(URL)
    /// Een afmeldpagina om in de browser te openen.
    case link(URL)
    case geen
  }  /// De vingerafdruk van een afmelding (16 nov, poort): de afzender en precies deze link.
  static func doel(_ adres: String, _ r: Route) -> String {
    let hoe: String = switch r {
    case .eenKlik(let u): "eenKlik:" + u.absoluteString
    case .mail(let u): "mail:" + u.absoluteString
    case .link(let u): "link:" + u.absoluteString
    case .geen: "geen"
    }
    return adres.lowercased() + "|" + hoe
  }


  /// De links uit een List-Unsubscribe-kop: "<mailto:a@b.nl?subject=unsubscribe>, <https://…>". Een gevouwen kop (met
  /// regeleinden) mag ook.
  static func links(_ kop: String) -> [URL] {
    let plat = kop.replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
    return plat.matches(of: #/<\s*([^<>]+?)\s*>/#).compactMap { m in
      let t = String(m.1).replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\t", with: "")
      guard let u = URL(string: t), let s = u.scheme?.lowercased(), ["https", "http", "mailto"].contains(s) else { return nil }
      return u
    }
  }

  /// De beste manier om je af te melden: één klik als de afzender dat ondersteunt (alleen https), dan een afmeldmail, dan de
  /// afmeldpagina.
  static func route(kop: String, post: String) -> Route {
    let l = links(kop)
    let https = l.first { $0.scheme?.lowercased() == "https" }
    if let https, post.replacingOccurrences(of: " ", with: "").lowercased().contains("list-unsubscribe=one-click") { return .eenKlik(https) }
    if let m = l.first(where: { $0.scheme?.lowercased() == "mailto" && !($0.absoluteString.dropFirst(7).isEmpty) }) { return .mail(m) }
    if let w = https ?? l.first(where: { $0.scheme?.lowercased() == "http" }) { return .link(w) }
    return .geen
  }

  /// Afzenders die nooit in de lijst komen, ook met een kop: je bank, de overheid, je zorgverzekeraar. Daar meld je je niet
  /// per ongeluk af van iets wat je nodig hebt.
  static func beschermd(_ adres: String) -> Bool {
    let domein = adres.lowercased().split(separator: "@").last.map(String.init) ?? ""
    let lijst = ["belastingdienst.nl", "overheid.nl", "mijnoverheid.nl", "rijksoverheid.nl", "digid.nl", "duo.nl", "svb.nl",
                 "uwv.nl", "cak.nl", "toeslagen.nl", "rdw.nl", "cjib.nl", "kvk.nl",
                 "rabobank.nl", "rabobank.com", "ing.nl", "ing.com", "abnamro.nl", "abnamro.com", "snsbank.nl", "asnbank.nl",
                 "regiobank.nl", "bunq.com", "knab.nl", "triodos.nl", "revolut.com", "n26.com",
                 "zilverenkruis.nl", "vgz.nl", "cz.nl", "menzis.nl", "dsw.nl", "zorgenzekerheid.nl", "ohra.nl", "fbto.nl",
                 "anwb.nl", "apple.com", "icloud.com", "id.apple.com"]
    if domein.hasSuffix(".gov") || domein.hasSuffix(".overheid.nl") || domein.contains("gemeente") { return true }
    return lijst.contains { domein == $0 || domein.hasSuffix("." + $0) }
  }

  struct Mail: Equatable {
    var id: String
    var afzender: String
    /// Hoeveel dagen geleden (0 = vandaag).
    var dagen: Int
    var gelezen: Bool
    var kop: String
    var post: String
  }

  struct Afzender: Identifiable, Equatable {
    var id: String { adres }
    var adres: String
    var naam: String
    var aantal: Int
    var geopend: Int
    /// De jongste mail, in dagen geleden.
    var laatste: Int
    var route: Route
    var mailIDs: [String]
  }

  /// De mails per afzenderadres, alleen met een List-Unsubscribe-kop en niet beschermd. De route komt uit de jongste mail.
  /// Gesorteerd op aantal, het meeste bovenaan (zoals Gmail).
  static func groepeer(_ mails: [Mail]) -> [Afzender] {
    var per: [String: Afzender] = [:], volgorde: [String] = []
    for m in mails.sorted(by: { $0.dagen < $1.dagen }) {
      guard !m.kop.trimmingCharacters(in: .whitespaces).isEmpty, let a = VoorstelRegels.adres(m.afzender)?.lowercased(),
            !beschermd(a) else { continue }
      if per[a] == nil {
        per[a] = Afzender(adres: a, naam: VoorstelRegels.naam(m.afzender), aantal: 0, geopend: 0, laatste: m.dagen,
                          route: route(kop: m.kop, post: m.post), mailIDs: [])
        volgorde.append(a)
      }
      per[a]!.aantal += 1
      if m.gelezen { per[a]!.geopend += 1 }
      per[a]!.mailIDs.append(m.id)
      if per[a]!.route == .geen { per[a]!.route = route(kop: m.kop, post: m.post) }
    }
    return volgorde.compactMap { per[$0] }.sorted { $0.aantal != $1.aantal ? $0.aantal > $1.aantal : $0.naam < $1.naam }
  }

  /// Een afzender die je veel stuurt en die je nooit opent: die stelt Melo zelf voor (Ja / Niet doen). Alleen met één klik,
  /// want dan kan Ja vanuit WhatsApp het ook afmaken als je niet achter je Mac zit.
  static func voorstelbaar(_ a: Afzender) -> Bool {
    guard case .eenKlik = a.route else { return false }
    return a.aantal >= 8 && a.geopend == 0
  }

  /// "12 mails, 0 geopend".
  static func regel(_ a: Afzender) -> String {
    let mails = a.aantal == 1 ? L("1 mail", "1 email") : L("\(a.aantal) mails", "\(a.aantal) emails")
    let open = a.geopend == a.aantal ? L("alles geopend", "all opened") : a.geopend == 0 ? L("geen geopend", "none opened") : L("\(a.geopend) geopend", "\(a.geopend) opened")
    return mails + ", " + open
  }

  /// RFC 8058: één POST met "List-Unsubscribe=One-Click", zonder cookies. Geeft de HTTP-code, nil zonder antwoord.
  static func eenKlik(_ url: URL, timeout: TimeInterval = 20) async -> Int? {
    var r = URLRequest(url: url, timeoutInterval: timeout)
    r.httpMethod = "POST"
    r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    r.httpBody = Data("List-Unsubscribe=One-Click".utf8)
    guard let (_, antwoord) = try? await URLSession(configuration: .ephemeral).data(for: r) else { return nil }
    return (antwoord as? HTTPURLResponse)?.statusCode
  }

  /// De velden van één record uit het AppleScript van `AfmeldMail.lees` (RS tussen mails, US tussen velden).
  static func lees(_ tekst: String) -> [Mail] {
    tekst.split(separator: "\u{1E}").compactMap { r in
      let d = r.split(separator: "\u{1F}", omittingEmptySubsequences: false).map(String.init)
      guard d.count == 6, let dagen = Int(d[2].trimmingCharacters(in: .whitespaces)) else { return nil }
      return Mail(id: d[0], afzender: d[1], dagen: max(0, dagen), gelezen: d[3] == "true", kop: d[4], post: d[5])
    }
  }
}

#if MELO_DIRECT
import SwiftUI
import AppKit

/// Mail lezen en afmelden. Alles op deze Mac.
enum AfmeldMail {
  /// De inkomende post van de laatste `dagen` dagen (hooguit `max` mails), met de twee koppen. Nil als Mail niet wil.
  static func lees(dagen: Int = 90, max: Int = 600) -> [AfmeldRegels.Mail]? {
    let bron = """
    tell application "Mail"
      set rs to character id 30
      set us to character id 31
      set uit to ""
      set n to 0
      set nu to current date
      repeat with m in (messages of inbox whose date received > (nu - (\(dagen) * days)))
        set n to n + 1
        if n > \(max) then exit repeat
        set k to ""
        set p to ""
        try
          set hs to (headers of m whose name is "list-unsubscribe")
          if (count of hs) > 0 then set k to content of item 1 of hs
        end try
        if k is not "" then
          try
            set ps to (headers of m whose name is "list-unsubscribe-post")
            if (count of ps) > 0 then set p to content of item 1 of ps
          end try
        end if
        set d to ((nu - (date received of m)) div days)
        set uit to uit & (message id of m) & us & (sender of m) & us & (d as text) & us & ((read status of m) as text) & us & k & us & p & rs
      end repeat
      return uit
    end tell
    """
    return MailLezen.voer(bron).map(AfmeldRegels.lees)
  }

  enum Uitkomst: Equatable { case klaar, mailKlaar, pagina, mislukt(String) }

  /// Afmelden met de route van deze afzender. Eén klik: een POST zonder cookies; de afzender ziet je IP-adres en dat je je
  /// afmeldt (je mailadres had hij al). Mail en pagina: Melo opent ze, jij doet de laatste stap.
  static func meldAf(_ route: AfmeldRegels.Route) async -> Uitkomst {
    switch route {
    case .eenKlik(let url):
      // Proef of toets (Droog, 16 nov): geen POST.
      if Droog.aan { print("[Droog] afmelden niet verstuurd: \(url.host ?? "")"); return .mislukt(L("proef: niets verstuurd", "test: nothing sent")) }
      switch await AfmeldRegels.eenKlik(url) {
      case .some(let code) where (200..<400).contains(code): return .klaar
      case .some(let code): return .mislukt(L("de afzender gaf fout \(code)", "the sender returned error \(code)"))
      case .none: return .mislukt(L("de afzender reageerde niet", "the sender didn’t respond"))
      }
    case .mail(let url):
      // Zonder onderwerp zet Mail een leeg onderwerp; "unsubscribe" is wat lijstservers verwachten.
      var c = URLComponents(url: url, resolvingAgainstBaseURL: false)
      let velden = c?.queryItems ?? []
      if !velden.contains(where: { $0.name.lowercased() == "subject" }) {
        c?.queryItems = velden + [.init(name: "subject", value: "unsubscribe")]
      }
      return await MainActor.run { NSWorkspace.shared.open(c?.url ?? url) } ? .mailKlaar : .mislukt(L("Mail opende niet", "Mail didn’t open"))
    case .link(let url):
      return await MainActor.run { NSWorkspace.shared.open(url) } ? .pagina : .mislukt(L("de browser opende niet", "the browser didn’t open"))
    case .geen:
      return .mislukt(L("deze afzender heeft geen afmeldlink", "this sender has no unsubscribe link"))
    }
  }
}

/// De lijst in Instellingen › Verbindingen › Mail › Nieuwsbrieven.
@MainActor final class Nieuwsbrieven: ObservableObject {
  static let gedeeld = Nieuwsbrieven()
  @Published private(set) var afzenders: [AfmeldRegels.Afzender] = []
  @Published private(set) var bezig = false
  @Published private(set) var fout: String?
  /// Per adres: wanneer je je afmeldde, en hoe (klaar / mailKlaar / pagina).
  @Published private(set) var afgemeld: [String: Date] = [:]
  @Published private(set) var gearchiveerd: Set<String> = []

  private init() {
    if let d = UserDefaults.standard.dictionary(forKey: "afgemeld") as? [String: Double] {
      afgemeld = d.mapValues { Date(timeIntervalSince1970: $0) }
    }
  }

  func laad() async {
    guard !bezig else { return }
    bezig = true; fout = nil
    let mails = await Task.detached { AfmeldMail.lees() }.value
    bezig = false
    guard let mails else {
      fout = L("Melo kan Mail niet lezen. Open Mail en sta toe dat Melo Mail bestuurt (Systeeminstellingen › Privacy en beveiliging › Automatisering).",
               "Melo can’t read Mail. Open Mail and allow Melo to control Mail (System Settings › Privacy & Security › Automation).")
      return
    }
    afzenders = AfmeldRegels.groepeer(mails)
  }

  /// Na het afmelden nog mail gekregen, ouder dan 7 dagen na het afmelden: dan werkte het niet.
  func komtNog(_ a: AfmeldRegels.Afzender, nu: Date = Date()) -> Bool {
    guard let d = afgemeld[a.adres] else { return false }
    let dagenSinds = Int(nu.timeIntervalSince(d) / 86400)
    return dagenSinds >= 7 && a.laatste < dagenSinds - 7
  }

  /// De poort (16 nov, release-review): afmelden en archiveren alleen met jouw tik voor precies deze afzender en deze link
  /// (de knop in Nieuwsbrieven, of Ja op het voorstel), één keer. In een proef niets.
  nonisolated static func handeling(_ a: AfmeldRegels.Afzender) -> Handeling {
    Handeling(soort: .versturen, dienst: "afmelden", doelen: [AfmeldRegels.doel(a.adres, a.route)], actie: "afmelden")
  }
  nonisolated static func archiveerHandeling(_ a: AfmeldRegels.Afzender) -> Handeling {
    Handeling(soort: .verplaatsen, dienst: "mail", doelen: a.mailIDs, actie: "archiveer")
  }

  func meldAf(_ a: AfmeldRegels.Afzender, toestemming: Toestemming?) async -> AfmeldMail.Uitkomst {
    switch Poort.mag(Self.handeling(a), toestemming) {
    case .nee(let z): return .mislukt(z)
    case .nep: return .mislukt(L("proef: niets verstuurd", "test: nothing sent"))
    case .ja: break
    }
    let uit = await AfmeldMail.meldAf(a.route)
    switch uit {
    case .klaar, .mailKlaar, .pagina:
      afgemeld[a.adres] = Date()
      UserDefaults.standard.set(afgemeld.mapValues { $0.timeIntervalSince1970 }, forKey: "afgemeld")
      Voorstellen.gedeeld.noteer(Self.logregel(a, uit))
    case .mislukt: break
    }
    return uit
  }

  func archiveer(_ a: AfmeldRegels.Afzender, toestemming: Toestemming?) async -> Int {
    guard Poort.mag(Self.archiveerHandeling(a), toestemming) == .ja else { return 0 }
    let ids = a.mailIDs
    let (n, map) = await Task.detached { MailLezen.archiveer(ids) }.value
    if n > 0 {
      gearchiveerd.insert(a.adres)
      Voorstellen.gedeeld.noteer(L("🧹 \(n) mails van \(a.naam) staan nu in ‘\(map)’ in Mail.", "🧹 \(n) emails from \(a.naam) are now in ‘\(map)’ in Mail."))
    }
    return n
  }

  nonisolated static func logregel(_ a: AfmeldRegels.Afzender, _ u: AfmeldMail.Uitkomst) -> String {
    switch u {
    case .klaar: return L("✅ Afgemeld bij \(a.naam). Het kan een paar dagen duren voordat de mail stopt.", "✅ Unsubscribed from \(a.naam). It can take a few days for the emails to stop.")
    case .mailKlaar: return L("✅ De afmeldmail aan \(a.naam) staat klaar in Mail. Verstuur hem zelf.", "✅ The unsubscribe email to \(a.naam) is ready in Mail. Send it yourself.")
    case .pagina: return L("✅ De afmeldpagina van \(a.naam) staat open in je browser.", "✅ \(a.naam)’s unsubscribe page is open in your browser.")
    case .mislukt(let w): return L("Afmelden bij \(a.naam) lukte niet: \(w).", "Unsubscribing from \(a.naam) didn’t work: \(w).")
    }
  }
}

/// Een rij in Instellingen › Verbindingen › Mail die de lijst opent.
struct InstNieuwsbrieven: View {
  @State private var open = false
  var body: some View {
    InstRij(titel: L("Nieuwsbrieven", "Newsletters"), uitleg: L("Afmelden met één tik.", "Unsubscribe with one tap.")) {
      Button(L("Bekijk", "View")) { open = true }
    }
    .sheet(isPresented: $open) { NieuwsbrievenScherm() }
  }
}

struct NieuwsbrievenScherm: View {
  @ObservedObject private var n = Nieuwsbrieven.gedeeld
  @Environment(\.dismiss) private var weg
  @State private var melding: [String: String] = [:]
  @State private var bezigMet: String?
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text(L("Nieuwsbrieven", "Newsletters")).font(.system(size: 20, weight: .semibold))
        Spacer()
        if n.bezig { ProgressView().controlSize(.small) }
        Button(L("Klaar", "Done")) { weg() }.keyboardShortcut(.defaultAction)
      }
      .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 6)
      Text(L("De laatste 90 dagen in je inkomende post. Je mail verlaat je Mac niet.", "The last 90 days in your inbox. Your email stays on your Mac."))
        .font(.system(size: 13)).foregroundStyle(.secondary).padding(.horizontal, 20).padding(.bottom, 10)
      if let f = n.fout {
        Text(f).font(.system(size: 13)).foregroundStyle(.red).padding(20)
      } else if n.afzenders.isEmpty {
        Text(n.bezig ? L("Melo kijkt in Mail…", "Melo is checking Mail…") : L("Geen nieuwsbrieven gevonden.", "No newsletters found."))
          .font(.system(size: 13)).foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        List(n.afzenders) { a in rij(a) }
      }
    }
    .frame(width: 560, height: 520)
    .task { await n.laad() }
  }

  @ViewBuilder private func rij(_ a: AfmeldRegels.Afzender) -> some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        Text(a.naam).font(.system(size: 14, weight: .medium)).lineLimit(1)
        Text(melding[a.adres] ?? (n.komtNog(a) ? L("Stuurt nog steeds mail", "Still sending email") : AfmeldRegels.regel(a)))
          .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2)
          .help(a.adres)
      }
      Spacer(minLength: 8)
      if bezigMet == a.adres {
        ProgressView().controlSize(.small)
      } else if n.afgemeld[a.adres] != nil && !n.komtNog(a) {
        if n.gearchiveerd.contains(a.adres) { InstStand(tekst: L("Afgemeld", "Unsubscribed")) }
        else { Button(L("Archiveer mails", "Archive emails")) { archiveer(a) }.help(L("Nooit verwijderen: terugzetten kan altijd.", "Never deleted: you can always move them back.")) }
      } else if a.route == .geen {
        Button(L("Archiveer mails", "Archive emails")) { archiveer(a) }
          .help(L("Deze afzender heeft geen afmeldlink. Archiveren kan wel.", "This sender has no unsubscribe link. You can archive."))
      } else {
        Button(L("Afmelden", "Unsubscribe")) { meldAf(a) }.help(uitleg(a.route))
      }
    }
    .padding(.vertical, 4)
  }

  private func uitleg(_ r: AfmeldRegels.Route) -> String {
    switch r {
    case .eenKlik: return L("Met één klik, vanaf je Mac.", "In one click, from your Mac.")
    case .mail: return L("Melo zet een afmeldmail klaar in Mail. Versturen doe jij.", "Melo puts an unsubscribe email ready in Mail. You send it.")
    case .link: return L("Melo opent de afmeldpagina in je browser.", "Melo opens the unsubscribe page in your browser.")
    case .geen: return ""
    }
  }

  private func meldAf(_ a: AfmeldRegels.Afzender) {
    bezigMet = a.adres
    Task {
      // Jouw klik op Afmelden is de tik, voor precies deze afzender en link.
      let u = await n.meldAf(a, toestemming: Poort.naTik(Nieuwsbrieven.handeling(a)))
      bezigMet = nil
      switch u {
      case .klaar: melding[a.adres] = L("Afgemeld. Het kan een paar dagen duren.", "Unsubscribed. It can take a few days.")
      case .mailKlaar: melding[a.adres] = L("Afmeldmail staat klaar in Mail.", "Unsubscribe email is ready in Mail.")
      case .pagina: melding[a.adres] = L("Afmeldpagina staat open in je browser.", "Unsubscribe page is open in your browser.")
      case .mislukt(let w): melding[a.adres] = L("Lukte niet: \(w).", "Didn’t work: \(w).")
      }
    }
  }

  private func archiveer(_ a: AfmeldRegels.Afzender) {
    bezigMet = a.adres
    Task {
      let k = await n.archiveer(a, toestemming: Poort.naTik(Nieuwsbrieven.archiveerHandeling(a)))
      bezigMet = nil
      melding[a.adres] = k > 0 ? L("\(k) mails gearchiveerd.", "\(k) emails archived.") : L("Archiveren lukte niet.", "Archiving didn’t work.")
    }
  }
}
#endif
