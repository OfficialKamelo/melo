// De Feed en de Ochtendkrant in de app (28 nov 2026, Muse-functies stap 4). De regels staan in Feed.swift.
// Mail: dezelfde koppen die Je ochtend al ophaalt (StartReizen), niets extra. Nieuws: alleen als jij het aanzet en Zoeken op
// internet aan staat; de zoektermen zijn jouw interesses, rechtstreeks van deze Mac naar DuckDuckGo, zonder je naam.
// De krant: elke ochtend vanaf 6:00 één pdf in het gesprek "Ochtendkrant" (zo staat hij ook in Artefacten).
import SwiftUI

@MainActor final class FeedLader: ObservableObject {
  static let gedeeld = FeedLader()
  @Published private(set) var items: [FeedItem] = []
  @Published private(set) var bezig = false

  var mailItems: [FeedItem] {
    let alle = StartReizen.gedeeld.mail?.alle ?? []
    return FeedRegels.uitMail(alle.map { m in
      (id: FeedRegels.vastID(m.van + "\n" + m.onderwerp), van: m.van, onderwerp: m.onderwerp, datum: m.datum,
       verdacht: Oplichting.ontvangen(m.onderwerp, taal: MeloTaal.nu.rawValue) != nil)
    })
  }

  func laad() async {
    guard !bezig else { return }
    bezig = true; defer { bezig = false }
    await StartReizen.gedeeld.laad()
    let s = MuseStand.gedeeld.w
    var nieuws: [FeedItem] = []
    if s.nieuwsAan, Zoeken.aan, !FeedRegels.pasToe(s.feedInstructie, op: [FeedItem(id: "", soort: .nieuws, titel: "", regel: "", datum: Date())]).isEmpty {
      let sessie = URLSession(configuration: .ephemeral)
      for term in FeedRegels.zoektermen(s.interesses) {
        let r = (try? await DuckDuckGo.zoek(term, taal: "nl-NL", land: "nl", max: 2, sessie: sessie)) ?? []
        nieuws += r.map { FeedItem(id: "nieuws:" + $0.adres, soort: .nieuws, titel: $0.titel, regel: URL(string: $0.adres)?.host() ?? "", datum: Date(), adres: $0.adres) }
      }
    }
    // Een nieuwe editie: de bewaarde instructie gaat nu gelden.
    MuseStand.gedeeld.nieuweEditie()
    items = FeedRegels.pasToe(MuseStand.gedeeld.w.feedInstructieNu, op: FeedRegels.editie(mail: mailItems, nieuws: nieuws, verborgen: Set(s.verborgen)))
  }
}

struct FeedPagina: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject private var lader = FeedLader.gedeeld
  @ObservedObject private var stand = MuseStand.gedeeld
  @State private var instructie = ""
  @State private var bewaard: String?
  @State private var interesse = ""
  @Environment(\.openURL) private var openURL

  var body: some View {
    MusePagina(titel: L("Feed", "Feed")) {
      VStack(alignment: .leading, spacing: 0) {
        // Inbox tot wat telt (28 nov, stap 7, InboxSectie.swift): de mail die jou nodig heeft, nieuwsbrieven stil.
        InboxSectie().padding(.bottom, Ruimte.sectie)
        // De instructie bovenaan de feed.
        Text(L("Wat wil je zien?", "What do you want to see?")).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).padding(.bottom, Ruimte.bij)
        HStack(spacing: Ruimte.bij) {
          TextField(L("Bijvoorbeeld: alleen sport en pakketjes", "For example: only sports and parcels"), text: $instructie)
            .textFieldStyle(.plain).font(.system(size: 15)).padding(.vertical, Ruimte.bij)
            .onSubmit { bewaar() }
          MuseKnop(titel: L("Bewaar", "Save")) { bewaar() }
        }
        Rectangle().fill(MeloKleur.lijn).frame(height: 0.5)
        if let bewaard { Text(bewaard).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).padding(.top, Ruimte.bij) }

        MuseKop(titel: L("Vandaag", "Today")).padding(.top, Ruimte.sectie)
        if lader.items.isEmpty {
          MuseLeeg(tekst: lader.bezig ? L("Even kijken…", "Looking…") : L("Niets dat om je vraagt.", "Nothing that needs you."))
        }
        ForEach(lader.items) { i in
          MuseRij(titel: i.titel, regel: [i.soortNaam, i.regel].filter { !$0.isEmpty }.joined(separator: " · "),
                  tik: { if let a = i.adres, let u = URL(string: a) { openURL(u) } }) {
            HStack(spacing: Ruimte.bij) {
              MuseKnop(titel: L("Bespreek", "Discuss")) { bespreek(i) }
              Button { stand.werk { $0.verborgen = Array(($0.verborgen + [i.id]).suffix(300)) }; Task { await lader.laad() } } label: {
                Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(MeloKleur.grijs).frame(width: 24, height: 24)
              }.buttonStyle(.plain).help(L("Niet meer tonen", "Don't show again")).accessibilityLabel(L("Niet meer tonen", "Don't show again"))
            }
          }
        }

        MuseKop(titel: L("Nieuws over je interesses", "News on your interests"), klein: true).padding(.top, Ruimte.sectie)
        Toggle(isOn: Binding(get: { stand.w.nieuwsAan }, set: { a in stand.werk { $0.nieuwsAan = a }; Task { await lader.laad() } })) {
          Text(L("Zoek nieuws", "Search news")).font(.system(size: 15))
        }
        .toggleStyle(.switch).padding(.vertical, Ruimte.bij)
        Text(L("De zoekterm gaat van deze Mac naar DuckDuckGo, zonder je naam. Alleen wat je hieronder zet.", "The query goes from this Mac to DuckDuckGo, without your name. Only what you add below."))
          .font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
        if stand.w.nieuwsAan && !Zoeken.aan {
          Text(L("Zoeken op internet staat uit (Instellingen › Privacy).", "Web search is off (Settings › Privacy).")).font(.system(size: 13)).foregroundStyle(MeloKleur.tekst).padding(.top, Ruimte.bij)
        }
        ForEach(stand.w.interesses, id: \.self) { t in
          MuseRij(titel: t) {
            Button { stand.werk { $0.interesses.removeAll { $0 == t } } } label: { Image(systemName: "minus.circle").foregroundStyle(MeloKleur.grijs) }
              .buttonStyle(.plain).accessibilityLabel(L("Haal weg", "Remove"))
          }
        }
        HStack(spacing: Ruimte.bij) {
          TextField(L("Interesse, bijvoorbeeld Ajax", "Interest, for example football"), text: $interesse).textFieldStyle(.plain).font(.system(size: 15))
            .onSubmit { voegInteresseToe() }
          MuseKnop(titel: L("Voeg toe", "Add")) { voegInteresseToe() }
        }
        .padding(.vertical, Ruimte.bij)
      }
    }
    .task { instructie = stand.w.feedInstructie; await lader.laad() }
  }

  func bewaar() { bewaard = stand.bewaarInstructie(instructie) }
  func voegInteresseToe() {
    let t = interesse.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !t.isEmpty else { return }
    stand.werk { if !$0.interesses.contains(t), $0.interesses.count < 5 { $0.interesses.append(String(t.prefix(40))) } }
    interesse = ""
  }
  /// Bespreek: een nieuw gesprek met het item in het veld. Niets wordt vanzelf verstuurd.
  func bespreek(_ i: FeedItem) {
    melo.nieuw()
    melo.huidig?.concept = i.bespreek
  }
}

/// Maakt de ochtendkrant als het tijd is (vanaf 6:00, één keer per dag, alleen als hij aan staat).
@MainActor enum KrantMaker {
  static func start(_ melo: Melo) {
    Task { @MainActor in
      while true {
        await maakAlsHetTijdIs(melo)
        try? await Task.sleep(for: .seconds(15 * 60))
      }
    }
  }

  static func maakAlsHetTijdIs(_ melo: Melo, nu: Date = Date()) async {
    let s = MuseStand.gedeeld.w
    guard Ochtendkrant.moetMaken(aan: s.krantAan, laatst: s.krantLaatst, nu: nu) else { return }
    let lader = OchtendLader()
    await lader.laad(nu: nu)
    await StartLader.gedeeld.laad()
    await FeedLader.gedeeld.laad()
    let feed = FeedLader.gedeeld.items
    let weer = StartLader.gedeeld.g.weer.map { "\($0.temp)° · \($0.regel)" }
    let afspraken = lader.afspraken.map { a in (tijd: a.heleDag ? "" : a.begin.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)), titel: a.titel) }
    let mail = Ochtend.kiesMail(StartReizen.gedeeld.mail?.alle ?? [], nu: nu).map { $0.van + ": " + $0.onderwerp }
    let tekst = Ochtendkrant.tekst(datum: nu, afspraken: afspraken,
                                   deadlines: feed.filter { $0.soort == .deadline }.map { $0.titel + ($0.regel.isEmpty ? "" : " (\($0.regel))") },
                                   pakketten: feed.filter { $0.soort == .pakket }.map(\.titel), weer: weer, mail: mail,
                                   taal: MeloTaal.toestel == .nl ? "nl" : "en")
    guard let pdf = try? Bestanden.maak(.pdf, tekst: tekst, titel: L("Ochtendkrant", "Morning paper")) else { return }
    let c = Chat(geheugen: melo.geheugen)
    c.eigenTitel = L("Ochtendkrant", "Morning paper") + " " + nu.formatted(.dateTime.day().month(.abbreviated))
    c.msgs = [Msg(me: true, text: L("Ochtendkrant van vandaag", "Today's morning paper"))]
    var m = Msg(me: false, text: tekst); m.bestand = pdf
    c.msgs.append(m)
    melo.gesprekken.insert(c, at: 0)
    melo.bewaarGesprekken()
    MuseStand.gedeeld.werk { $0.krantLaatst = nu }
  }
}

/// Op Je ochtend: de schakelaar voor de krant.
struct KrantSchakelaar: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject private var stand = MuseStand.gedeeld
  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.tegen) {
      Toggle(isOn: Binding(get: { stand.w.krantAan }, set: { a in
        stand.werk { $0.krantAan = a }
        if a { Task { await KrantMaker.maakAlsHetTijdIs(melo) } }
      })) { Text(L("Elke ochtend een krant als pdf", "A morning paper as a PDF every day")).font(.system(size: 15)) }
        .toggleStyle(.switch)
      Text(L("Agenda, deadlines, pakketjes en het weer op één pagina. Staat in Artefacten.", "Calendar, deadlines, parcels and the weather on one page. In Artifacts."))
        .font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: 560, alignment: .leading)
  }
}
