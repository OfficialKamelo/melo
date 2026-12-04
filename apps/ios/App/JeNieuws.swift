// Je nieuws elke ochtend op de iPhone (29 nov 2026, canvas Melo strakker v109 bord 14). De regels: Gedeeld/Ochtendnieuws.swift.
// 29 nov: "eerst intresses kiezen etc. en dan gaat gebaseerd op die intresses het news", "gebruik ook wel de foto's van het
// artikel", "dit moet melo automatisch ook kunnen".
// - Eerst kies je interesses (Interesses kiezen). Pas dan maakt Melo nieuws.
// - Ophalen: alle zeven NOS-feeds, voor iedereen hetzelfde, via Nieuws.haal (ephemeral, geen cookies, User-Agent "Melo").
// - Foto's: de foto die de NOS bij elk artikel in de feed zet. Melo haalt de foto's van álle verse koppen op (hooguit 120),
//   niet alleen van de gekozen. Zo zien de servers van de NOS niet wat Melo voor jou koos. Daarna blijven alleen de foto's van
//   jouw pagina bewaard; de rest is meteen weg.
// - Kiezen: OchtendRegels.kies, op de iPhone. Interesses en onderwerpen staan in Application Support (niet in iCloud, niet in de
//   back-up van UserDefaults) en gaan nergens heen.
// - Op tijd: een vast willekeurig moment in het uur vóór jouw tijd (BGAppRefreshTask via TakenLijst.plan), en anders zodra je
//   de app opent. Een stille melding "Je nieuws staat klaar"; een tik opent de pagina.
#if MELO_ZOEKEN
import SwiftUI
import UserNotifications
import CryptoKit

enum OchtendNieuwsSleutel {
  static let aan = "ochtendnieuws.aan", minuut = "ochtendnieuws.minuut", zaad = "ochtendnieuws.zaad"
}

/// Wat jij koos: je interesses, je eigen onderwerpen en wat Melo leerde. Alleen op dit toestel.
struct NieuwsKeuze: Codable, Equatable {
  var gekozen = false
  var interesses: [String] = []
  var onderwerpen = NieuwsOnderwerpen()
}

/// Een tik op de melding of op Je nieuws in het menu: de pagina open (zoals DagstartOpener).
@MainActor final class NieuwsOpener: ObservableObject {
  static let gedeeld = NieuwsOpener()
  @Published var open = false
}

@MainActor final class OchtendNieuws: ObservableObject {
  static let gedeeld = OchtendNieuws()

  nonisolated static var aan: Bool { UserDefaults.standard.bool(forKey: OchtendNieuwsSleutel.aan) }
  nonisolated static var minuut: Int { UserDefaults.standard.object(forKey: OchtendNieuwsSleutel.minuut) as? Int ?? 7 * 60 + 30 }
  /// Per toestel willekeurig, één keer gekozen: het ophaalmoment van elke dag (OchtendRegels.ophaalMoment).
  nonisolated static var zaad: UInt64 {
    let d = UserDefaults.standard
    if let z = d.string(forKey: OchtendNieuwsSleutel.zaad), let n = UInt64(z) { return n }
    let n = UInt64.random(in: 1...UInt64.max); d.set(String(n), forKey: OchtendNieuwsSleutel.zaad); return n
  }

  @Published private(set) var pagina: OchtendPagina?
  @Published private(set) var keuze = NieuwsKeuze()
  @Published private(set) var bezig = false

  nonisolated private static let map = URL.applicationSupportDirectory.appending(path: "Melo/nieuws", directoryHint: .isDirectory)
  nonisolated private static var paginaBestand: URL { map.appending(path: "pagina.json") }
  nonisolated private static var keuzeBestand: URL { map.appending(path: "keuze.json") }
  nonisolated static var fotoMap: URL { map.appending(path: "fotos", directoryHint: .isDirectory) }

  private init() {
    keuze = (try? Data(contentsOf: Self.keuzeBestand)).flatMap { try? JSONDecoder().decode(NieuwsKeuze.self, from: $0) } ?? NieuwsKeuze()
    pagina = (try? Data(contentsOf: Self.paginaBestand)).flatMap { try? JSONDecoder().decode(OchtendPagina.self, from: $0) }
    if let p = pagina, Date().timeIntervalSince(p.gemaakt) > OchtendRegels.bewaarDagen * 86_400 { wisPagina() }
  }

  var interesses: [NieuwsInteresse] { NieuwsInteresse.van(keuze.interesses) }

  // MARK: kiezen en instellen

  /// Na "Klaar" in Interesses kiezen: bewaren, elke ochtend aan, en meteen een eerste pagina.
  func kies(interesses ids: [String], minuut: Int) async {
    keuze.interesses = ids; keuze.gekozen = !ids.isEmpty || !keuze.onderwerpen.eigen.isEmpty
    bewaarKeuze()
    await zetAan(minuut: minuut)
    await maak()
  }

  func voegOnderwerpToe(_ w: String) {
    let t = w.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard t.count >= 2, !keuze.onderwerpen.eigen.contains(t) else { return }
    keuze.onderwerpen.eigen.append(t); keuze.gekozen = true; bewaarKeuze()
  }
  func haalOnderwerpWeg(_ w: String) {
    keuze.onderwerpen.eigen.removeAll { $0 == w }
    keuze.onderwerpen.geleerd[w] = nil
    bewaarKeuze()
  }

  /// Je stelde zelf een nieuwsvraag ("nieuws over Ajax"): de woorden van het onderwerp tellen één keer mee (Chat.stuur, alleen
  /// je eigen woorden). Na 2 keer staat het woord in "Melo leerde".
  func leer(uit vraag: String) {
    guard Patronen.aan, Nieuws.isVraag(vraag) else { return }
    let woorden = Set(Nieuws.onderwerp(vraag).filter(OchtendRegels.leerbaar))
    guard !woorden.isEmpty else { return }
    for w in woorden { keuze.onderwerpen.geleerd[w, default: 0] += 1 }
    bewaarKeuze()
  }

  func zetAan(minuut: Int) async {
    let d = UserDefaults.standard
    d.set(true, forKey: OchtendNieuwsSleutel.aan); d.set(minuut, forKey: OchtendNieuwsSleutel.minuut)
    objectWillChange.send()
    _ = await Meldingen.vraagToestemming()
    TakenLijst.gedeeld.plan()
  }
  func zetUit() {
    UserDefaults.standard.set(false, forKey: OchtendNieuwsSleutel.aan)
    objectWillChange.send()
    TakenLijst.gedeeld.plan()
  }
  func zetTijd(_ minuut: Int) {
    UserDefaults.standard.set(minuut, forKey: OchtendNieuwsSleutel.minuut)
    objectWillChange.send()
    TakenLijst.gedeeld.plan()
  }

  // MARK: op tijd

  /// Bij het openen van de app en op de achtergrond: is het tijd, dan de pagina van vandaag.
  func kijk(nu: Date = Date()) async {
    guard keuze.gekozen, OchtendRegels.nuMaken(aan: Self.aan, nu: nu, minuut: Self.minuut, zaad: Self.zaad, laatste: pagina?.gemaakt) else { return }
    await maak(nu: nu, melding: true)
  }

  /// Wanneer iOS de app weer moet wekken (TakenLijst.plan).
  nonisolated static func volgende(nu: Date = Date()) -> Date? {
    guard aan else { return nil }
    let laatste = (try? Data(contentsOf: paginaBestand)).flatMap { try? JSONDecoder().decode(OchtendPagina.self, from: $0) }?.gemaakt
    return OchtendRegels.volgende(aan: true, nu: nu, minuut: minuut, zaad: zaad, laatste: laatste)
  }

  // MARK: maken

  /// Alle feeds ophalen, kiezen op het toestel, foto's van alle verse koppen ophalen en alleen die van de pagina houden.
  func maak(nu: Date = Date(), melding: Bool = false) async {
    guard !bezig else { return }
    bezig = true; defer { bezig = false }
    var koppen: [OchtendKop] = []
    for r in Nieuws.Rubriek.allCases {
      for k in await Nieuws.haal(r, nu: nu) ?? [] {
        koppen.append(OchtendKop(titel: k.titel, adres: k.adres, tekst: k.tekst, tijd: k.tijd, rubriek: r.rawValue, foto: k.foto))
      }
    }
    guard !koppen.isEmpty else { return }
    let p = OchtendRegels.kies(koppen, interesses: interesses, onderwerpen: keuze.onderwerpen.actief, nu: nu)
    guard !p.leeg else { return }
    // Foto's: alle verse koppen met een foto, ook de koppen die niet op je pagina komen.
    let vers = koppen.filter { k in k.tijd.map { nu.timeIntervalSince($0) <= 24 * 3600 } ?? true }
    let allemaal = Array(Set(vers.compactMap(\.foto))).shuffled().prefix(120)
    let houden = Set(p.alles.compactMap(\.kop.foto))
    await Self.haalFotos(Array(allemaal), houden: houden)
    pagina = p
    try? FileManager.default.createDirectory(at: Self.map, withIntermediateDirectories: true)
    try? JSONEncoder().encode(p).write(to: Self.paginaBestand, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    TakenLijst.gedeeld.plan()
    if melding, let eerste = p.voorJou.first ?? p.belangrijk?.first { await Self.meld(eerste.kop.titel) }
  }

  /// De foto's op een rij van 6 tegelijk. Wat niet bewaard hoeft te worden, gaat niet naar schijf.
  private static func haalFotos(_ adressen: [String], houden: Set<String>) async {
    try? FileManager.default.createDirectory(at: fotoMap, withIntermediateDirectories: true)
    // De foto's van een oude pagina weg.
    let nieuw = Set(houden.map(fotoNaam))
    for f in (try? FileManager.default.contentsOfDirectory(atPath: fotoMap.path)) ?? [] where !nieuw.contains(f) {
      try? FileManager.default.removeItem(at: fotoMap.appending(path: f))
    }
    await withTaskGroup(of: Void.self) { g in
      var lopend = 0
      for a in adressen {
        guard let u = URL(string: a), u.scheme == "https" else { continue }
        if lopend >= 6 { await g.next(); lopend -= 1 }
        lopend += 1
        g.addTask {
          var v = URLRequest(url: u); v.setValue("Melo", forHTTPHeaderField: "User-Agent")
          guard let (data, a2) = try? await Nieuws.sessie.data(for: v), (a2 as? HTTPURLResponse)?.statusCode == 200,
                data.count < 3_000_000, houden.contains(a) else { return }
          try? data.write(to: fotoMap.appending(path: fotoNaam(a)), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
      }
    }
  }

  nonisolated static func fotoNaam(_ adres: String) -> String {
    SHA256.hash(data: Data(adres.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
  }

  private static func meld(_ eerste: String) async {
    if Droog.nep { return }
    let c = UNMutableNotificationContent()
    c.title = L("Je nieuws staat klaar", "Your news is ready", "Deine Nachrichten sind bereit")
    c.body = String(eerste.prefix(200))
    c.sound = nil
    c.interruptionLevel = .passive
    c.threadIdentifier = "melo-nieuws"
    c.userInfo = ["ochtendnieuws": "1"]
    let centrum = UNUserNotificationCenter.current()
    centrum.removeDeliveredNotifications(withIdentifiers: ["melo-ochtendnieuws"])
    try? await centrum.add(UNNotificationRequest(identifier: "melo-ochtendnieuws", content: c, trigger: nil))
  }

  // MARK: wissen

  private func wisPagina() {
    pagina = nil
    try? FileManager.default.removeItem(at: Self.paginaBestand)
    try? FileManager.default.removeItem(at: Self.fotoMap)
  }

  /// Alles weg: interesses, onderwerpen, de pagina en de foto's (Gegevens wissen, Wis wat Melo leerde).
  func wis() {
    if Droog.aan { return }   // proef: je interesses en onderwerpen blijven
    keuze = NieuwsKeuze(); wisPagina()
    try? FileManager.default.removeItem(at: Self.keuzeBestand)
    UserDefaults.standard.set(false, forKey: OchtendNieuwsSleutel.aan)
  }

  private func bewaarKeuze() {
    if Droog.aan { return }   // proef: je keuze op schijf blijft zoals hij was
    try? FileManager.default.createDirectory(at: Self.map, withIntermediateDirectories: true)
    try? JSONEncoder().encode(keuze).write(to: Self.keuzeBestand, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
  }
}

// MARK: - Schermen

/// De pagina (bord 14): datum en tijd, Je nieuws, Voor jou belangrijk, Misschien interessant, en onderaan de tijd met Aanpassen.
/// Nog geen interesses: eerst Interesses kiezen.
struct OchtendNieuwsScherm: View {
  @ObservedObject private var n = OchtendNieuws.gedeeld
  @Environment(\.dismiss) private var dicht
  @State private var aanpassen = false

  var body: some View {
    NavigationStack {
      Group {
        if !n.keuze.gekozen {
          InteressesKiezen(begin: n.keuze.interesses) { ids, m in Task { await n.kies(interesses: ids, minuut: m) } }
        } else {
          ScrollView { inhoud.padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.sectie) }
        }
      }
      .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L("Klaar", "Done", "Fertig")) { dicht() } } }
      .background(MeloKleur.kaart)
    }
    .sheet(isPresented: $aanpassen) { NieuwsAanpassen() }
    .task { if n.keuze.gekozen { await n.kijk() } }
  }

  private var vandaag: Bool { n.pagina.map { Calendar.current.isDateInToday($0.gemaakt) } ?? false }

  @ViewBuilder private var inhoud: some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(datumRegel).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs)
      Text(L("Je nieuws", "Your news", "Deine Nachrichten")).font(.system(size: meeschalend(30), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
        .padding(.top, Ruimte.tegen).accessibilityAddTraits(.isHeader)
      if let p = n.pagina {
        // 3 dec: eerst het belangrijkste voor iedereen, dan voor jou, dan per rubriek (een pagina van vóór 3 dec: alleen voor jou).
        if let b = p.belangrijk, !b.isEmpty { blok(L("HET BELANGRIJKSTE VANDAAG", "TODAY'S TOP STORIES", "DAS WICHTIGSTE HEUTE"), b) }
        if !p.voorJou.isEmpty { blok(L("VOOR JOU", "FOR YOU", "FÜR DICH"), p.voorJou) }
        ForEach(p.perRubriek ?? [], id: \.rubriek) { r in
          blok(OchtendRegels.rubriekNaam(r.rubriek).uppercased(), r.items)
        }
        if !p.misschien.isEmpty {
          kop(L("MISSCHIEN INTERESSANT", "MAYBE INTERESTING", "VIELLEICHT INTERESSANT"))
          ForEach(Array(p.misschien.enumerated()), id: \.element.id) { i, item in
            if i > 0 { Divider().overlay(MeloKleur.lijn) }
            rij(item)
          }
        }
        Text(L("Bron: NOS. Gekozen op deze iPhone.", "Source: NOS. Chosen on this iPhone.", "Quelle: NOS. Auf diesem iPhone ausgewählt."))
          .font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs).padding(.top, Ruimte.groep)
      } else {
        Text(n.bezig ? L("Ik zoek je nieuws…", "Finding your news…", "Ich suche deine Nachrichten…")
                     : L("Nog geen nieuws. Tik op Nu maken.", "No news yet. Tap Make it now.", "Noch keine Nachrichten. Tippe auf Jetzt machen."))
          .font(.system(size: meeschalend(17))).foregroundStyle(MeloKleur.grijs).padding(.top, Ruimte.sectie)
      }
      if !vandaag, !n.bezig {
        Button { Task { await n.maak() } } label: {
          Text(L("Nu maken", "Make it now", "Jetzt machen")).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(MeloKleur.opHoofd)
            .padding(.horizontal, 20).frame(height: 44).background(MeloKleur.hoofd, in: Capsule())
        }
        .buttonStyle(KaalKnop()).padding(.top, Ruimte.groep)
      }
      HStack(spacing: 4) {
        Text(voetRegel).foregroundStyle(MeloKleur.grijs)
        Text("·").foregroundStyle(MeloKleur.grijs)
        Button(L("Aanpassen", "Adjust", "Anpassen")) { aanpassen = true }.foregroundStyle(MeloKleur.tekst).fontWeight(.semibold)
          .accessibilityIdentifier("nieuwsAanpassen")
      }
      .font(.system(size: meeschalend(13))).padding(.top, Ruimte.bij)
    }
  }

  private var tijd: String { String(format: "%d:%02d", OchtendNieuws.minuut / 60, OchtendNieuws.minuut % 60) }
  /// "Over Tech, AI en Weer · elke ochtend om 7:30".
  private var voetRegel: String {
    let namen = n.interesses.map(\.naam) + n.keuze.onderwerpen.eigen
    let over = namen.count <= 1 ? namen.joined() : namen.dropLast().joined(separator: ", ") + L(" en ", " and ", " und ") + namen.last!
    let wanneer = OchtendNieuws.aan ? L("elke ochtend om \(tijd)", "every morning at \(tijd)", "jeden Morgen um \(tijd)") : L("staat uit", "off", "aus")
    return (over.isEmpty ? "" : L("Over ", "About ", "Über ") + over + " · ") + wanneer
  }
  private var datumRegel: String {
    let f = DateFormatter(); f.locale = Locale.current; f.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
    let d = n.pagina?.gemaakt ?? Date()
    let t = DateFormatter(); t.locale = Locale.current; t.timeStyle = .short
    return f.string(from: d).prefix(1).uppercased() + f.string(from: d).dropFirst() + " · " + t.string(from: d)
  }

  @ViewBuilder private func blok(_ titel: String, _ items: [OchtendItem]) -> some View {
    kop(titel)
    ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
      if i > 0 { Divider().overlay(MeloKleur.lijn) }
      rij(item)
    }
  }

  private func kop(_ t: String) -> some View {
    Text(t).font(.system(size: meeschalend(13), weight: .semibold)).foregroundStyle(MeloKleur.grijs).kerning(0.2)
      .padding(.top, 20).padding(.bottom, Ruimte.tegen).accessibilityAddTraits(.isHeader)
  }

  /// "Vraag iets over dit artikel": het blad dicht, een nieuw gesprek met het artikel als bericht van Melo (tekst van buiten,
  /// dus niet als jouw woorden) en jouw vraag erachter.
  private func vraagOver(_ item: OchtendItem, _ vraag: String) {
    let v = vraag.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !v.isEmpty else { return }
    let context = L("Artikel van de NOS: “\(item.kop.titel)”", "NOS article: “\(item.kop.titel)”", "NOS-Artikel: „\(item.kop.titel)“") + "\n\n" + String(item.kop.tekst.prefix(1500))
    dicht()
    Task {
      try? await Task.sleep(for: .milliseconds(400))
      let o = VraagOpener.gedeeld
      o.los = [(false, context)]; o.vervolg = v; o.gesprek = UUID()
    }
  }

  private func rij(_ item: OchtendItem) -> some View {
    NavigationLink { ArtikelScherm(item: item) { vraag in vraagOver(item, vraag) } } label: {
      HStack(alignment: .center, spacing: Ruimte.groep) {
        VStack(alignment: .leading, spacing: 4) {
          Text(item.kop.titel).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
          if let zin = eersteZin(item.kop.tekst) {
            Text(zin).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).lineLimit(2)
          }
          Text(regel(item)).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if item.kop.foto != nil {
          NieuwsFoto(adres: item.kop.foto).frame(width: 76, height: 76).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
      }
      .padding(.vertical, 14).contentShape(.rect)
    }
    .buttonStyle(KaalKnop())
  }

  private func regel(_ item: OchtendItem) -> String { [item.waarom, Nieuws.tijd(item.kop.tijd)].filter { !$0.isEmpty }.joined(separator: " · ") }
  private func eersteZin(_ t: String) -> String? {
    let z = t.split(separator: ".", maxSplits: 1).first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? ""
    return z.isEmpty ? nil : z + "."
  }
}

/// Meer lezen (canvas v114, Artikel): terug, de bron, de kop, de foto, In het kort (drie zinnen uit de feed van de NOS, niet
/// door een model geschreven, dus niets verzonnen), waarom je dit ziet, Lees het hele artikel en Vraag iets over dit artikel.
struct ArtikelScherm: View {
  let item: OchtendItem
  let vraag: (String) -> Void
  @State private var safari: OpzegPagina?
  @State private var tekst = ""
  @FocusState private var focus: Bool

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: Ruimte.groep) {
          Text(["NOS", OchtendRegels.rubriekNaam(item.kop.rubriek).capitalized, Nieuws.tijd(item.kop.tijd)].filter { !$0.isEmpty }.joined(separator: " · "))
            .font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs)
          Text(item.kop.titel).font(.system(size: meeschalend(28), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
          if item.kop.foto != nil {
            NieuwsFoto(adres: item.kop.foto).frame(height: 210).frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
          }
          let punten = Self.kort(item.kop.tekst)
          if !punten.isEmpty {
            VStack(alignment: .leading, spacing: Ruimte.bij) {
              Text(L("In het kort", "In short", "Kurz gesagt")).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
              ForEach(punten, id: \.self) { p in
                HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij) {
                  Circle().fill(MeloKleur.tekst).frame(width: 5, height: 5).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
                  Text(p).font(.system(size: meeschalend(17))).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
                }
              }
            }
          }
          Text(L("Je ziet dit omdat: \(item.waarom.lowercased()).", "You see this because: \(item.waarom.lowercased()).", "Du siehst das, weil: \(item.waarom.lowercased())."))
            .font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
          Button { if let u = URL(string: item.kop.adres), u.scheme == "https" { safari = OpzegPagina(url: u) } } label: {
            Text(L("Lees het hele artikel", "Read the whole article", "Ganzen Artikel lesen")).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.opHoofd)
              .frame(maxWidth: .infinity).frame(height: 52).background(MeloKleur.hoofd, in: Capsule())
          }
          .buttonStyle(KaalKnop()).padding(.top, Ruimte.bij)
        }
        .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
      }
      HStack(spacing: Ruimte.bij) {
        TextField(L("Vraag iets over dit artikel", "Ask something about this article", "Frag etwas zu diesem Artikel"), text: $tekst, axis: .vertical)
          .font(.system(size: meeschalend(17))).lineLimit(1...4).focused($focus).submitLabel(.send).onSubmit { vraag(tekst) }
        Button { vraag(tekst) } label: {
          Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold)).foregroundStyle(MeloKleur.opHoofd)
            .frame(width: 36, height: 36).background(tekst.isEmpty ? MeloKleur.uitKnop : MeloKleur.hoofd, in: Circle())
        }
        .buttonStyle(KaalKnop()).disabled(tekst.trimmingCharacters(in: .whitespaces).isEmpty)
        .accessibilityLabel(L("Vraag", "Ask", "Fragen"))
      }
      .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
      .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(MeloKleur.kaart).shadow(color: .black.opacity(0.08), radius: 8, y: 2))
      .padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.bij)
    }
    .background(MeloKleur.kaart)
    .navigationBarTitleDisplayMode(.inline)
    .sheet(item: $safari) { SafariPagina(url: $0.url).ignoresSafeArea() }
  }

  /// Hooguit drie zinnen uit de uitleg van de feed, elk hooguit 200 tekens. Geen model: niets erbij verzonnen.
  static func kort(_ t: String) -> [String] {
    var zinnen: [String] = []
    t.enumerateSubstrings(in: t.startIndex..., options: .bySentences) { z, _, _, stop in
      let s = (z ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      if s.count >= 20 { zinnen.append(s.count > 200 ? String(s.prefix(197)) + "…" : s) }
      if zinnen.count == 3 { stop = true }
    }
    return zinnen
  }
}

/// Een foto van de pagina, van schijf (OchtendNieuws.haalFotos). Geen foto: een rustig vlak.
/// Nieuws in de chat (3 dec: "moet meer zoals bij news"): dezelfde rij als Je nieuws (kop, één zin, NOS · tijd, foto
/// rechts). Tik opent het artikel. De foto zit in de kaart zelf (klein JPEG), zodat hij ook in een bewaard gesprek blijft.
struct NieuwsKaarten: View {
  let kaarten: [NieuwsKaart]
  @Environment(\.openURL) private var open
  var body: some View {
    VStack(spacing: 0) {
      ForEach(Array(kaarten.enumerated()), id: \.element.id) { i, k in
        if i > 0 { Divider().padding(.leading, Ruimte.groep) }
        Button { if let u = URL(string: k.adres), u.scheme == "https" { open(u) } } label: {
          HStack(alignment: .top, spacing: Ruimte.groep) {
            VStack(alignment: .leading, spacing: Ruimte.tegen) {
              Text(k.titel).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
              if !k.zin.isEmpty { Text(k.zin).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.grijs).lineLimit(2).multilineTextAlignment(.leading) }
              Text(k.regel).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
              if let d = k.foto, let b = UIImage(data: d) { Image(uiImage: b).resizable().scaledToFill() } else { Rectangle().fill(MeloKleur.vlak) }
            }
            .frame(width: 76, height: 76).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)).accessibilityHidden(true)
          }
          .padding(Ruimte.groep).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isLink)
      }
    }
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.vlak.opacity(0.6)))
  }
}

struct NieuwsFoto: View {
  let adres: String?
  var body: some View {
    if let a = adres, let b = UIImage(contentsOfFile: OchtendNieuws.fotoMap.appending(path: OchtendNieuws.fotoNaam(a)).path) {
      Image(uiImage: b).resizable().scaledToFill().accessibilityHidden(true)
    } else {
      Rectangle().fill(MeloKleur.vlak).accessibilityHidden(true)
    }
  }
}

/// Eerst je interesses (29 nov; canvas v113 bord 14): knopjes die zwart worden als ze aan staan, de tijd, en één zwarte
/// knop "Maak mijn nieuws".
struct InteressesKiezen: View {
  let begin: [String]
  let klaar: ([String], Int) -> Void
  @State private var gekozen: Set<String> = []
  @State private var tijd = Date()
  /// Je eigen onderwerpen (3 dec: "bij news moet het ook mogelijk zijn je eigen interesses toe te voegen"): hier direct,
  /// niet alleen onder Aanpassen. Een knopje per onderwerp; tik haalt het weg.
  @State private var eigen: [String] = []
  @State private var nieuw = ""
  @State private var typt = false
  @FocusState private var veld: Bool
  private var magKlaar: Bool { !gekozen.isEmpty || !eigen.isEmpty }

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      ScrollView {
        VStack(alignment: .leading, spacing: Ruimte.bij) {
          Text(L("Waar wil je over lezen?", "What do you want to read about?", "Worüber willst du lesen?"))
            .font(.system(size: meeschalend(30), weight: .semibold)).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
          Text(L("Kies wat je leuk vindt. Elke ochtend maakt \(StrakOpslag.naam) je nieuws hierover. Je keuze blijft op deze iPhone.",
                 "Pick what you like. Every morning \(StrakOpslag.naam) makes your news about it. Your choice stays on this iPhone.",
                 "Wähle, was du magst. Jeden Morgen macht \(StrakOpslag.naam) deine Nachrichten dazu. Deine Wahl bleibt auf diesem iPhone."))
            .font(.system(size: meeschalend(17))).foregroundStyle(MeloKleur.grijs).fixedSize(horizontal: false, vertical: true)
          StroomLayout(ruimte: 8) {
            ForEach(NieuwsInteresse.alle) { item in
              let aan = gekozen.contains(item.id)
              Button { withAnimation(Beweging.snel) { if aan { gekozen.remove(item.id) } else { gekozen.insert(item.id) } } } label: {
                Text(item.naam).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(aan ? MeloKleur.opHoofd : MeloKleur.tekst)
                  .padding(.horizontal, 18).frame(height: 44)
                  .background(Capsule().fill(aan ? MeloKleur.hoofd : MeloKleur.kaart))
                  .overlay(Capsule().strokeBorder(aan ? MeloKleur.hoofd : MeloKleur.lijn, lineWidth: 1))
              }
              .buttonStyle(KaalKnop())
              .accessibilityAddTraits(aan ? .isSelected : [])
            }
            ForEach(eigen, id: \.self) { w in
              Button { withAnimation(Beweging.snel) { eigen.removeAll { $0 == w } } } label: {
                HStack(spacing: Ruimte.tegen) {
                  Text(w.prefix(1).uppercased() + w.dropFirst()).font(.system(size: meeschalend(16), weight: .semibold))
                  Image(systemName: "xmark").font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(MeloKleur.opHoofd).padding(.horizontal, 16).frame(height: 44)
                .background(Capsule().fill(MeloKleur.hoofd))
              }
              .buttonStyle(KaalKnop())
              .accessibilityLabel(L("\(w), eigen onderwerp, tik om weg te halen", "\(w), your topic, tap to remove", "\(w), eigenes Thema, tippe zum Entfernen"))
            }
            if !typt {
              Button { withAnimation(Beweging.snel) { typt = true }; veld = true } label: {
                Label(L("Eigen onderwerp", "Your own topic", "Eigenes Thema"), systemImage: "plus")
                  .font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(MeloKleur.tekst)
                  .padding(.horizontal, 16).frame(height: 44)
                  .overlay(Capsule().strokeBorder(MeloKleur.lijn, style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
              }
              .buttonStyle(KaalKnop())
              .accessibilityIdentifier("eigenOnderwerp")
            }
          }
          .padding(.top, 12)
          if typt {
            HStack(spacing: Ruimte.bij) {
              TextField(L("Bijvoorbeeld Ajax, Utrecht of AI", "For example a team, a city or AI", "Zum Beispiel ein Verein, eine Stadt oder KI"), text: $nieuw)
                .focused($veld).submitLabel(.done).onSubmit(voegToe)
                .font(.system(size: meeschalend(17))).padding(.horizontal, Ruimte.groep).frame(height: 48)
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(MeloKleur.lijn, lineWidth: 1))
              Button(L("Voeg toe", "Add", "Hinzufügen"), action: voegToe)
                .font(.system(size: meeschalend(16), weight: .semibold)).disabled(nieuw.trimmingCharacters(in: .whitespaces).count < 2)
            }
            .padding(.top, Ruimte.bij)
          }
        }
        .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.sectie)
      }
      VStack(spacing: Ruimte.groep) {
        DatePicker(L("Elke ochtend om", "Every morning at", "Jeden Morgen um"), selection: $tijd, displayedComponents: .hourAndMinute)
          .font(.system(size: meeschalend(17))).padding(.horizontal, Ruimte.groep).frame(height: 52)
          .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(MeloKleur.lijn, lineWidth: 1))
        Button {
          // Eigen onderwerpen eerst bewaren (OchtendNieuws.voegOnderwerpToe), dan maakt `klaar` het nieuws met alles erin.
          let n = OchtendNieuws.gedeeld
          for w in n.keuze.onderwerpen.eigen where !eigen.contains(w) { n.haalOnderwerpWeg(w) }
          for w in eigen { n.voegOnderwerpToe(w) }
          klaar(NieuwsInteresse.alle.map(\.id).filter(gekozen.contains), minuut(tijd))
        } label: {
          Text(magKlaar ? L("Maak mijn nieuws", "Make my news", "Mach meine Nachrichten") : L("Kies eerst iets", "Pick something first", "Wähle erst etwas"))
            .font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(magKlaar ? MeloKleur.opHoofd : MeloKleur.grijs)
            .frame(maxWidth: .infinity).frame(height: 56).background(magKlaar ? MeloKleur.hoofd : MeloKleur.uitKnop, in: Capsule())
        }
        .buttonStyle(KaalKnop()).disabled(!magKlaar)
        .accessibilityIdentifier("interessesKlaar")
      }
      .padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.groep)
    }
    .onAppear {
      gekozen = Set(begin)
      eigen = OchtendNieuws.gedeeld.keuze.onderwerpen.eigen
      let m = OchtendNieuws.minuut
      tijd = Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
    }
  }

  private func voegToe() {
    let t = nieuw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard t.count >= 2, !eigen.contains(t) else { return }
    withAnimation(Beweging.snel) { eigen.append(t); nieuw = ""; typt = false }
  }
  private func minuut(_ d: Date) -> Int { let c = Calendar.current.dateComponents([.hour, .minute], from: d); return (c.hour ?? 7) * 60 + (c.minute ?? 30) }
}

/// Aanpassen: aan of uit, de tijd, je interesses, je eigen onderwerpen en wat Melo leerde.
struct NieuwsAanpassen: View {
  @ObservedObject private var n = OchtendNieuws.gedeeld
  @Environment(\.dismiss) private var dicht
  @State private var nieuw = ""
  @State private var tijd = Date()
  @State private var aan = false

  var body: some View {
    NavigationStack {
      Form {
        Section {
          Toggle(L("Elke ochtend", "Every morning", "Jeden Morgen"), isOn: $aan)
            .onChange(of: aan) { _, a in if a { Task { await n.zetAan(minuut: minuut(tijd)) } } else { n.zetUit() } }
          DatePicker(L("Klaar om", "Ready at", "Fertig um"), selection: $tijd, displayedComponents: .hourAndMinute)
            .onChange(of: tijd) { _, t in n.zetTijd(minuut(t)) }
        }
        Section(L("Interesses", "Interests", "Interessen")) {
          NavigationLink {
            InteressesKiezen(begin: n.keuze.interesses) { ids, m in Task { await n.kies(interesses: ids, minuut: m); dicht() } }
          } label: {
            Text(n.interesses.isEmpty ? L("Kies je interesses", "Pick your interests", "Wähle deine Interessen") : n.interesses.map(\.naam).joined(separator: ", "))
              .foregroundStyle(MeloKleur.tekst).lineLimit(2)
          }
        }
        Section {
          ForEach(n.keuze.onderwerpen.eigen, id: \.self) { w in Text(w) }
            .onDelete { i in for j in i { n.haalOnderwerpWeg(n.keuze.onderwerpen.eigen[j]) } }
          HStack {
            TextField(L("Bijvoorbeeld Ajax of Utrecht", "For example a team or a city", "Zum Beispiel ein Verein oder eine Stadt"), text: $nieuw)
              .onSubmit { n.voegOnderwerpToe(nieuw); nieuw = "" }
            Button(L("Voeg toe", "Add", "Hinzufügen")) { n.voegOnderwerpToe(nieuw); nieuw = "" }.disabled(nieuw.trimmingCharacters(in: .whitespaces).count < 2)
          }
        } header: { Text(L("Jouw onderwerpen", "Your topics", "Deine Themen")) }
        if !n.keuze.onderwerpen.alleenGeleerd.isEmpty {
          Section {
            ForEach(n.keuze.onderwerpen.alleenGeleerd, id: \.self) { w in Text(w) }
              .onDelete { i in for j in i { n.haalOnderwerpWeg(n.keuze.onderwerpen.alleenGeleerd[j]) } }
          } header: { Text(L("Melo leerde", "Melo learned", "Melo hat gelernt")) } footer: {
            Text(L("Uit je eigen nieuwsvragen, na twee keer. Veeg om weg te halen.", "From your own news questions, after two times. Swipe to remove.", "Aus deinen eigenen Nachrichtenfragen, nach zwei Mal. Wische zum Entfernen."))
          }
        }
        Section {
          Button(L("Wis je nieuws", "Clear your news", "Nachrichten löschen"), role: .destructive) { n.wis(); dicht() }
        } footer: {
          Text(L("Melo haalt elke ochtend al het nieuws van de NOS op, voor iedereen hetzelfde, en ook alle foto's. Wat bij jou past, kiest Melo op deze iPhone. Je interesses gaan nergens heen.",
                 "Every morning Melo fetches all NOS news, the same for everyone, and all photos too. Melo chooses what suits you on this iPhone. Your interests go nowhere.",
                 "Jeden Morgen holt Melo alle Nachrichten der NOS, für alle gleich, und auch alle Fotos. Was zu dir passt, wählt Melo auf diesem iPhone. Deine Interessen gehen nirgendwohin."))
        }
      }
      .navigationTitle(L("Je nieuws", "Your news", "Deine Nachrichten")).navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(L("Klaar", "Done", "Fertig")) { dicht() } } }
    }
    .onAppear {
      aan = OchtendNieuws.aan
      let m = OchtendNieuws.minuut
      tijd = Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
    }
  }

  private func minuut(_ d: Date) -> Int { let c = Calendar.current.dateComponents([.hour, .minute], from: d); return (c.hour ?? 7) * 60 + (c.minute ?? 30) }
}

/// Het blad Je nieuws op de chat, zoals OchtendBlad: een eigen modifier, zodat Chat.swift er één regel bij krijgt.
struct NieuwsBlad: ViewModifier {
  @State private var open = false
  func body(content: Content) -> some View {
    content
      .onReceive(NieuwsOpener.gedeeld.$open.filter { $0 }) { _ in NieuwsOpener.gedeeld.open = false; open = true }
      .sheet(isPresented: $open) { OchtendNieuwsScherm().presentationDragIndicator(.visible) }
  }
}
#endif
