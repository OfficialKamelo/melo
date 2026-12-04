// Feed en Ochtendkrant op de iPhone (28 nov 2026, Muse-functies stap 4; regels in Gedeeld/Feed.swift, gelijk aan de Mac).
// Mail: dezelfde koppen als het startscherm (StartLader), niets extra. Nieuws alleen als jij het aanzet: jouw interesses gaan
// rechtstreeks van deze iPhone naar DuckDuckGo, zonder je naam. De krant: vanaf 6:00 één pdf per dag in je Melo-map
// (Documenten), gemaakt als je Melo opent; de iPhone draait niet de hele nacht door.
import SwiftUI

@MainActor final class FeedLader: ObservableObject {
  static let gedeeld = FeedLader()
  @Published private(set) var items: [FeedItem] = []
  @Published private(set) var bezig = false

  var mailItems: [FeedItem] {
    FeedRegels.uitMail((StartLader.gedeeld.g.mail?.rijen ?? []).map { m in
      (id: FeedRegels.vastID(m.van + "\n" + m.onderwerp), van: m.van, onderwerp: m.onderwerp, datum: m.datum,
       verdacht: Oplichting.ontvangen(m.onderwerp, taal: MeloTaal.nu.rawValue) != nil)
    })
  }

  func laad() async {
    guard !bezig else { return }
    bezig = true; defer { bezig = false }
    await StartLader.gedeeld.laad()
    let s = MuseStand.gedeeld.w
    var nieuws: [FeedItem] = []
    if s.nieuwsAan, Zoeken.aan, !FeedRegels.pasToe(s.feedInstructie, op: [FeedItem(id: "", soort: .nieuws, titel: "", regel: "", datum: Date())]).isEmpty {
      let sessie = URLSession(configuration: .ephemeral)
      for term in FeedRegels.zoektermen(s.interesses) {
        let r = (try? await DuckDuckGo.zoek(term, taal: "nl-NL", land: "nl", max: 2, sessie: sessie)) ?? []
        nieuws += r.map { FeedItem(id: "nieuws:" + $0.adres, soort: .nieuws, titel: $0.titel, regel: URL(string: $0.adres)?.host() ?? "", datum: Date(), adres: $0.adres) }
      }
    }
    MuseStand.gedeeld.nieuweEditie()
    items = FeedRegels.pasToe(MuseStand.gedeeld.w.feedInstructieNu, op: FeedRegels.editie(mail: mailItems, nieuws: nieuws, verborgen: Set(s.verborgen)))
  }
}

struct FeedScherm: View {
  @ObservedObject private var lader = FeedLader.gedeeld
  @ObservedObject private var stand = MuseStand.gedeeld
  @State private var instructie = ""
  @State private var bewaard: String?
  @State private var interesse = ""
  @State private var bespreek: FeedItem?
  @State private var winkelUitslag: String?
  @Environment(\.openURL) private var openURL
  /// Inbox tot wat telt (28 nov, stap 7, Gedeeld/InboxTelt.swift): uit dezelfde mailkoppen, met de labels van MailRegels.
  var inbox: InboxStand {
    InboxTelt.stand((StartLader.gedeeld.g.mail?.rijen ?? []).map { m in
      InboxMail(id: FeedRegels.vastID(m.van + "\n" + m.onderwerp), van: m.van, onderwerp: m.onderwerp, datum: m.datum,
                label: MailRegels.label(afzender: m.van, onderwerp: m.onderwerp, stukje: "", belangrijk: false).rawValue)
    })
  }

  var body: some View {
    List {
      let st = inbox
      Section {
        if st.rijen.isEmpty { Text(L("Niets dat op je wacht.", "Nothing waiting for you.", "Nichts wartet auf dich.")).foregroundStyle(MeloKleur.grijs) }
        ForEach(st.rijen) { r in
          VStack(alignment: .leading, spacing: 4) {
            Text(r.mail.onderwerp).font(.system(size: meeschalend(15)))
            Text(r.mail.van + " · " + r.waarom).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
          }
        }
      } header: { Text(L("Mail die telt", "Mail that matters", "Wichtige Mail")) } footer: { if !st.regel.isEmpty { Text(st.regel) } }
      Section {
        TextField(L("Wat wil je zien? Bijvoorbeeld: alleen pakketjes", "What do you want to see?", "Was willst du sehen?"), text: $instructie)
          .onSubmit { bewaard = stand.bewaarInstructie(instructie) }
        Button(L("Bewaar", "Save", "Sichern")) { bewaard = stand.bewaarInstructie(instructie) }
      } footer: { if let bewaard { Text(bewaard) } }
      Section(L("Vandaag", "Today", "Heute")) {
        if lader.items.isEmpty { Text(lader.bezig ? L("Even kijken…", "Looking…", "Moment…") : L("Niets dat om je vraagt.", "Nothing that needs you.", "Nichts.")).foregroundStyle(MeloKleur.grijs) }
        ForEach(lader.items) { i in
          VStack(alignment: .leading, spacing: 4) {
            Text(i.titel).font(.system(size: meeschalend(15)))
            Text([i.soortNaam, i.regel].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
          }
          .contentShape(Rectangle())
          .onTapGesture { if let a = i.adres, let u = URL(string: a) { openURL(u) } }
          // Na de aankoop (28 nov, stap 18, Gedeeld/NaAankoopRegels.swift): bedenktijd in de agenda via de gewone agendakaart,
          // en retourlabel of een vraag aan de winkel, elk met een eigen kaart met wat er naar de winkel gaat.
          .contextMenu {
            if i.soort == .bestelling, NaAankoop.stand(i.titel) == .bezorgd {
              Button(L("Bedenktijd in agenda", "Return deadline in calendar", "Widerrufsfrist in den Kalender")) {
                NotificationCenter.default.post(name: .meloProbeer, object: NaAankoop.agendaZin(winkel: i.regel, product: L("je bestelling", "your order", "deine Bestellung"), ontvangen: i.datum, taal: MeloTaal.nu.rawValue))
              }
            }
            if i.soort == .bestelling, let nr = NaAankoop.bestelnummer(uitOnderwerp: i.titel) {
              Button(L("Retourlabel vragen", "Ask for a return label", "Retourenetikett anfragen")) { contact(.retourlabel, i, nr) }
              Button(L("Vraag de winkel", "Ask the shop", "Den Shop fragen")) { contact(.vraag, i, nr) }
            }
          }
          .swipeActions {
            Button(L("Bespreek", "Discuss", "Besprechen")) { bespreek = i }.tint(.gray)
            Button(L("Weg", "Hide", "Weg"), role: .destructive) { stand.werk { $0.verborgen = Array(($0.verborgen + [i.id]).suffix(300)) }; Task { await lader.laad() } }
          }
        }
      }
      Section {
        Toggle(L("Elke ochtend een krant als pdf", "A morning paper as a PDF every day", "Jeden Morgen eine Zeitung als PDF"), isOn: Binding(get: { stand.w.krantAan }, set: { a in
          stand.werk { $0.krantAan = a }
          if a { Task { await KrantMaker.maakAlsHetTijdIs() } }
        }))
      } footer: { Text(L("Agenda, deadlines, pakketjes en het weer op één pagina, in je Melo-map.", "Calendar, deadlines, parcels and the weather on one page, in your Melo folder.", "Auf einer Seite.")) }
      Section {
        Toggle(L("Zoek nieuws over je interesses", "Search news on your interests", "Nachrichten suchen"), isOn: Binding(get: { stand.w.nieuwsAan }, set: { a in stand.werk { $0.nieuwsAan = a }; Task { await lader.laad() } }))
        ForEach(stand.w.interesses, id: \.self) { t in Text(t) }
          .onDelete { ix in stand.werk { $0.interesses.remove(atOffsets: ix) } }
        HStack {
          TextField(L("Interesse, bijvoorbeeld Ajax", "Interest", "Interesse"), text: $interesse).onSubmit(voegToe)
          Button(L("Voeg toe", "Add", "Hinzufügen"), action: voegToe)
        }
      } footer: { Text(L("De zoekterm gaat van deze iPhone naar DuckDuckGo, zonder je naam. Alleen wat je hier zet.", "The query goes from this iPhone to DuckDuckGo, without your name.", "Ohne deinen Namen.")) }
    }
    .listStyle(.insetGrouped)
    .task { instructie = stand.w.feedInstructie; await lader.laad() }
    .refreshable { await lader.laad() }
    .alert(L("Bespreken met Melo?", "Discuss with Melo?", "Mit Melo besprechen?"), isPresented: Binding(get: { bespreek != nil }, set: { if !$0 { bespreek = nil } })) {
      Button(L("Kopieer", "Copy", "Kopieren")) { UIPasteboard.general.string = bespreek?.bespreek; bespreek = nil }
      Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) { bespreek = nil }
    } message: { Text(L("Kopieer het en plak het in een nieuw gesprek.", "Copy it and paste it into a new chat.", "Kopieren und in ein Gespräch einfügen.")) }
    .alert(winkelUitslag ?? "", isPresented: Binding(get: { winkelUitslag != nil }, set: { if !$0 { winkelUitslag = nil } })) { Button("OK") {} }
  }
  /// Retourlabel of een vraag: de kaart van WinkelContact, daarna de uitslag.
  func contact(_ soort: NaAankoop.Contact.Soort, _ i: FeedItem, _ nr: String) {
    let winkel = i.regel.components(separatedBy: " · ").last ?? i.regel
    let c = NaAankoop.Contact(soort: soort, winkel: winkel, bestelnummer: nr, naam: Geheugen.gedeeld.profiel.naam, adres: "",
                              vraag: soort == .vraag ? L("Waar is mijn bestelling?", "Where is my order?", "Wo ist meine Bestellung?") : "")
    Task { winkelUitslag = await WinkelContact.vraag(c, open: { openURL($0) }) }
  }
  func voegToe() {
    let t = interesse.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return }
    stand.werk { if !$0.interesses.contains(t), $0.interesses.count < 5 { $0.interesses.append(String(t.prefix(40))) } }
    interesse = ""
  }
}

/// Retourlabel vragen en de winkel iets vragen (28 nov 2026, Muse-functies stap 18, gelijk aan de Mac). Een eigen kaart door de
/// poort met precies wat er naar de winkel gaat (bestelnummer, naam, adres of je vraag). Na je ja zet Melo de mail klaar in
/// Mail; jij vult het adres van de winkel in en verstuurt. Melo verstuurt niets.
@MainActor enum WinkelContact {
  static func vraag(_ c: NaAankoop.Contact, open: (URL) -> Void) async -> String {
    var v = Goedkeuring.Verzoek(soort: .verstuur, waar: c.winkel, wat: L("Dit gaat naar \(c.winkel):", "This goes to \(c.winkel):", "Das geht an \(c.winkel):"),
                                detail: c.gegevens.joined(separator: "\n"), handeling: c.handeling)
    v.titel = c.titel
    v.jaTekst = L("Ja, zet de mail klaar", "Yes, prepare the email", "Ja, Mail vorbereiten")
    v.neeTekst = L("Niet doen", "Don't", "Nicht machen")
    guard let t = await Goedkeuring.gedeeld.vraagMetTik(v) else { return L("Goed, ik zet niets klaar.", "OK, I won't prepare anything.", "Gut, ich bereite nichts vor.") }
    switch Poort.mag(c.handeling, t) {
    case .nee(let z): return z
    case .nep: return L("Proef: ik deed alsof.", "Test: I pretended.", "Probe: nur so getan.")
    case .ja: break
    }
    var u = URLComponents(); u.scheme = "mailto"; u.path = ""
    u.queryItems = [URLQueryItem(name: "subject", value: c.mail.onderwerp), URLQueryItem(name: "body", value: c.mail.tekst)]
    if let url = u.url { open(url) }
    return L("De mail staat klaar in Mail. Vul het adres van \(c.winkel) in en verstuur hem zelf.", "The email is ready in Mail. Add \(c.winkel)'s address and send it yourself.", "Die Mail liegt in Mail bereit. Trag die Adresse von \(c.winkel) ein und sende sie selbst.")
  }
}

@MainActor enum KrantMaker {
  /// Bij het openen van de app en van de Feed: vanaf 6:00, één keer per dag, alleen als hij aan staat.
  static func maakAlsHetTijdIs(nu: Date = Date()) async {
    let s = MuseStand.gedeeld.w
    guard Ochtendkrant.moetMaken(aan: s.krantAan, laatst: s.krantLaatst, nu: nu) else { return }
    await StartLader.gedeeld.laad()
    await FeedLader.gedeeld.laad()
    let g = StartLader.gedeeld.g, feed = FeedLader.gedeeld.items
    let tekst = Ochtendkrant.tekst(datum: nu,
      afspraken: g.afspraken.map { (tijd: $0.heleDag ? "" : $0.begin.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)), titel: $0.titel) },
      deadlines: feed.filter { $0.soort == .deadline }.map { $0.titel + ($0.regel.isEmpty ? "" : " (\($0.regel))") },
      pakketten: (g.pakketten?.rijen.map(\.titel) ?? []) + feed.filter { $0.soort == .pakket }.map(\.titel),
      weer: g.weer.map { "\($0.temp)° · \($0.regel)" }, mail: (g.mail?.rijen ?? []).map { $0.van + ": " + $0.onderwerp },
      taal: MeloTaal.toestel == .nl ? "nl" : "en")
    guard let pdf = try? Bestanden.maak(.pdf, tekst: tekst, titel: L("Ochtendkrant", "Morning paper", "Morgenzeitung")),
          (try? MeloMap.kopieer(pdf.url, titel: L("Ochtendkrant ", "Morning paper ", "Morgenzeitung ") + Gegevensdatum.dag(nu), vak: .documenten)) != nil else { return }
    MuseStand.gedeeld.werk { $0.krantLaatst = nu }
  }
}

enum Gegevensdatum { static func dag(_ d: Date) -> String { d.formatted(.iso8601.year().month().day()) } }
