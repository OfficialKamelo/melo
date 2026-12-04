// Treinen als kaart in de chat (4 nov 2026: "ik wil gwn een klein schermpje zien een soort pop up van de ns ritten van
// die tijd", "en dat ik dan kan zeggen welke ik wil of snel kan selecteren", "en dat melo me dan een herrinerring stuurt als ik
// moet vertrekken"). De ritten komen van de NS-connector (Gedeeld/Connectors.swift, NS.ritten). Tik op een rit, of zeg "de
// tweede" / "die van 8:04" (NS.kies): Melo zet een melding op het moment dat je moet gaan. Dat moment is de vertrektijd min de
// reistijd naar het station (Kaarten van Apple, vanaf waar je nu bent) min 5 minuten speling; zonder locatie 20 minuten ervoor.
// Kaal zoals de plankaart (1–2 nov): geen icoontegel of chips, een haarlijn en een zachte schaduw.
// Daarna houdt Melo de gekozen trein in de gaten (TreinWacht: "hij moet je ook up to date houden als er iets mis gaat"):
// vertraging, uitval of een ander spoor geeft een melding, bij uitval met de eerstvolgende trein, en de "tijd om te gaan" schuift
// mee met de vertraging. Zonder server kan dat alleen als de app draait of iOS hem wekt (TakenLijst.plan: rond 90, 30 en 10
// minuten voor vertrek); iOS kiest het precieze moment.
import SwiftUI
import MapKit
import UserNotifications

struct TreinKaart: View {
  let ritten: [NS.Reis]
  @State private var gekozen: String?
  @State private var bezig = false
  @State private var uitkomst: TreinHerinnering.Uitkomst?
  @Environment(\.colorScheme) private var schema

  private static let oranje = Color(hex: 0xF07C00)
  private static let rood = Color(hex: 0xDB0029)

  private var v: Vervoerder { Vervoerder.van(ritten.first) }
  /// Na een keuze alleen de gekozen rit; daarvoor alle.
  private var getoond: [(Int, NS.Reis)] {
    Array(ritten.enumerated()).filter { gekozen == nil || $0.element.id == gekozen }.map { ($0.offset, $0.element) }
  }

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      VStack(spacing: 0) {
        kop
        ForEach(getoond, id: \.1.id) { i, r in
          if r.id != getoond.first?.1.id { Divider().padding(.leading, Ruimte.groep) }
          Button { kies(r) } label: { rij(r) }
            .buttonStyle(.plain)
            .disabled(r.vervalt)
            .accessibilityIdentifier("rit.\(i)")
          if gekozen == r.id { band(r) }
        }
      }
      .background(Color(.systemBackground))
      .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
      .overlay { if schema == .dark { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5) } }
      .shadow(color: .black.opacity(schema == .dark ? 0.35 : 0.08), radius: 14, y: 4)
      Text(gekozen == nil
           ? L("Tik op je trein, dan zeg ik wanneer je moet gaan.", "Tap your train and I'll tell you when to leave.", "Tippe auf deinen Zug, dann sage ich dir, wann du los musst.")
           : L("Ik houd deze trein in de gaten. Bij vertraging of een ander spoor hoor je het.", "I'm keeping an eye on this train. If it's delayed or changes platform, you'll hear about it.", "Ich behalte diesen Zug im Blick. Bei Verspätung oder anderem Gleis sage ich dir Bescheid."))
        .font(.system(size: meeschalend(13, tot: 1.3))).foregroundStyle(.secondary).padding(.horizontal, Ruimte.tegen)
    }
  }

  // MARK: Kop in de kleur van de vervoerder

  @ViewBuilder private var kop: some View {
    if let r = ritten.first {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        HStack(alignment: .firstTextBaseline) {
          Text(verbatim: v.naam).font(.system(size: meeschalend(12, tot: 1.3), weight: .heavy)).tracking(0.3)
          Spacer(minLength: Ruimte.bij)
          Text(Self.dag(r.van)).font(.system(size: meeschalend(12, tot: 1.3), weight: .medium)).opacity(0.85)
        }
        if !r.vanStation.isEmpty, !r.naarStation.isEmpty {
          HStack(spacing: Ruimte.bij) {
            Text(verbatim: r.vanStation)
            Text(verbatim: "→").opacity(0.55)
            Text(verbatim: r.naarStation)
          }
          .font(.system(size: meeschalend(19, tot: 1.3), weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
        }
      }
      .foregroundStyle(Color(hex: v.tekst))
      .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.groep).padding(.bottom, Ruimte.groep)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(alignment: .bottomTrailing) {
        ZStack(alignment: .bottomTrailing) {
          Color(hex: v.kleur)
          Circle().fill(Color.white.opacity(0.18)).frame(width: 90, height: 90).offset(x: 28, y: 38).accessibilityHidden(true)
        }
      }
      .clipped()
    }
  }

  /// "vandaag", "morgen" of de dag voluit.
  static func dag(_ d: Date, nu: Date = Date()) -> String {
    let k = Calendar.current
    if k.isDate(d, inSameDayAs: nu) { return L("vandaag", "today", "heute") }
    if k.isDateInTomorrow(d) { return L("morgen", "tomorrow", "morgen") }
    return KaartOpmaak.dagLang(d)
  }

  // MARK: Een rit

  private func rij(_ r: NS.Reis) -> some View {
    let laat = r.vertraging > 0 && !r.vervalt
    return VStack(alignment: .leading, spacing: Ruimte.bij) {
      HStack(alignment: .center, spacing: Ruimte.bij) {
        // Vertrek: r.van is de geplande tijd, de echte is die plus de vertraging.
        tijd(gepland: laat ? r.van : nil, echt: r.van.addingTimeInterval(TimeInterval(r.vertraging * 60)), laat: laat, weg: r.vervalt)
        VStack(spacing: Ruimte.bij) {
          Text(r.vervalt ? L("Rijdt niet", "Cancelled", "Fällt aus") : "\(r.minuten) min · \(over(r))")
            .font(.system(size: meeschalend(12, tot: 1.3), weight: r.vervalt ? .semibold : .regular))
            .foregroundStyle(r.vervalt ? Self.rood : Color.secondary)
            .lineLimit(1).minimumScaleFactor(0.8)
          lijn
        }
        .frame(maxWidth: .infinity)
        // Aankomst: r.aan is al de echte tijd (NS geeft de geplande aankomst niet apart door).
        tijd(gepland: nil, echt: r.aan, laat: laat, weg: r.vervalt)
        spoor(r)
      }
      // Vervangend vervoer, een overstap die je niet haalt, een storing (NS' eigen kopje), in oranje zoals vertraging.
      if !r.vervalt, let a = r.afwijking {
        Text("⚠︎ \(a)").font(.system(size: meeschalend(12, tot: 1.3), weight: .semibold)).foregroundStyle(Self.oranje)
          .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    .background(gekozen == r.id ? Color(hex: v.kleur).opacity(0.14) : .clear)
    .opacity(r.vervalt ? 0.4 : 1)
    .contentShape(Rectangle())
    .accessibilityAddTraits(gekozen == r.id ? .isSelected : [])
  }

  private func tijd(gepland: Date?, echt: Date, laat: Bool, weg: Bool) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if let g = gepland {
        Text(NS.uur(g)).font(.system(size: meeschalend(11, tot: 1.3))).monospacedDigit().strikethrough().foregroundStyle(.secondary)
      }
      Text(NS.uur(echt)).font(.system(size: meeschalend(21, tot: 1.3), weight: .semibold)).monospacedDigit()
        .strikethrough(weg).foregroundStyle(laat ? Self.oranje : Color.primary)
    }
    .fixedSize()
  }

  /// Een lijn van 2 pt met een rondje aan elk eind.
  private var lijn: some View {
    HStack(spacing: 0) {
      Circle().fill(Color.secondary).frame(width: 6, height: 6)
      Rectangle().fill(Color.secondary.opacity(0.45)).frame(height: 2)
      Circle().fill(Color.secondary).frame(width: 6, height: 6)
    }
    .accessibilityHidden(true)
  }

  /// Het spoornummer in een dichte cirkel; grijs als de trein niet rijdt.
  @ViewBuilder private func spoor(_ r: NS.Reis) -> some View {
    if !r.spoor.isEmpty {
      Text(verbatim: r.spoor).font(.system(size: meeschalend(15, tot: 1.3), weight: .bold)).monospacedDigit()
        .lineLimit(1).minimumScaleFactor(0.5).padding(.horizontal, 3)
        .foregroundStyle(.white)
        .frame(width: 36, height: 36)
        .background(Circle().fill(r.vervalt ? Color.gray : Color(hex: schema == .dark ? v.donkerNacht : v.donker)))
        .accessibilityLabel(L("spoor \(r.spoor)", "platform \(r.spoor)", "Gleis \(r.spoor)"))
    } else {
      Color.clear.frame(width: 36, height: 36)
    }
  }

  // MARK: De band onder de gekozen rit

  private func band(_ r: NS.Reis) -> some View {
    HStack(alignment: .center, spacing: Ruimte.groep) {
      Image(systemName: "bell.fill").font(.system(size: meeschalend(15, tot: 1.3), weight: .semibold))
        .foregroundStyle(Color(hex: v.donker))
        .frame(width: 34, height: 34)
        .background(Circle().fill(Color(hex: v.kring)))
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        if bezig || uitkomst == nil {
          Text(L("Even kijken hoe lang je onderweg bent…", "Checking how long it takes you to get there…", "Ich schaue, wie lange du unterwegs bist…"))
            .font(.system(size: meeschalend(14, tot: 1.3), weight: .semibold)).fixedSize(horizontal: false, vertical: true)
        } else if let u = uitkomst, let gaan = u.gaan {
          Text(L("Vertrek om \(NS.uur(gaan))", "Leave at \(NS.uur(gaan))", "Los um \(NS.uur(gaan))")).font(.system(size: meeschalend(16, tot: 1.3), weight: .bold)).monospacedDigit()
          Text(waarom(u)).font(.system(size: meeschalend(12.5, tot: 1.3))).opacity(0.8).lineLimit(2)
        } else if let u = uitkomst {
          Text(u.zin).font(.system(size: meeschalend(14, tot: 1.3), weight: .semibold)).fixedSize(horizontal: false, vertical: true)
        }
      }
      Spacer(minLength: Ruimte.bij)
      if !bezig, let gaan = uitkomst?.gaan {
        TimelineView(.everyMinute) { ctx in
          let nog = max(0, Int((gaan.timeIntervalSince(ctx.date) / 60).rounded(.up)))
          VStack(alignment: .trailing, spacing: 0) {
            Text(L("nog", "in", "noch")).font(.system(size: meeschalend(11, tot: 1.3), weight: .medium)).opacity(0.8)
            Text(nog == 0 ? L("nu", "now", "jetzt") : "\(nog) min").font(.system(size: meeschalend(20, tot: 1.3), weight: .bold)).monospacedDigit()
          }
        }
      }
    }
    .foregroundStyle(.white)
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(Color(hex: v.donker))
    .accessibilityElement(children: .combine)
  }

  /// "14 min lopen + 5 min speling"; zonder locatie "15 min reistijd aangenomen + 5 min speling".
  private func waarom(_ u: TreinHerinnering.Uitkomst) -> String {
    guard let m = u.reisMinuten else { return L("15 min reistijd aangenomen + 5 min speling", "15 min travel time assumed + 5 min to spare", "15 Min. Anfahrt angenommen + 5 Min. Puffer") }
    return u.lopen ? L("\(m) min lopen + 5 min speling", "\(m) min walk + 5 min to spare", "\(m) Min. zu Fuß + 5 Min. Puffer")
                   : L("\(m) min met de auto + 5 min speling", "\(m) min by car + 5 min to spare", "\(m) Min. mit dem Auto + 5 Min. Puffer")
  }

  private func over(_ r: NS.Reis) -> String {
    r.overstappen == 0 ? L("direct", "direct", "direkt") : L("\(r.overstappen)× overstappen", "\(r.overstappen) change(s)", "\(r.overstappen)× umsteigen")
  }

  private func kies(_ r: NS.Reis) {
    withAnimation(Beweging.snel) { gekozen = r.id }
    bezig = true; uitkomst = nil
    Task {
      let u = await TreinHerinnering.zetMetTijd(r)
      guard gekozen == r.id else { return }
      uitkomst = u; bezig = false
    }
  }

  /// Een plek die geen station is ("het Concertgebouw"): Kaarten van Apple zoekt hem. Alleen de naam gaat naar Apple.
  static func plek(_ naam: String) async -> (lat: Double, lng: Double)? {
    Verstuurd.noteer(.ophalen)   // Kaarten of Weer van Apple (App/Verstuurd.swift)
    let z = MKLocalSearch.Request(); z.naturalLanguageQuery = naam
    z.region = MKCoordinateRegion(center: .init(latitude: 52.2, longitude: 5.3), latitudinalMeters: 350_000, longitudinalMeters: 350_000)
    guard let c = try? await MKLocalSearch(request: z).start().mapItems.first?.location.coordinate else { return nil }
    return (c.latitude, c.longitude)
  }
}

/// De melding "tijd om te gaan" voor een gekozen rit.
enum TreinHerinnering {
  /// Wat `zetMetTijd` teruggeeft: de zin, het moment om te gaan (nil als je nu al moet gaan) en hoe je er komt.
  struct Uitkomst {
    var zin: String
    var gaan: Date?
    /// Reistijd naar het station in minuten; nil zonder locatie (dan 15 minuten aangenomen).
    var reisMinuten: Int?
    var lopen = false
  }

  /// Zet de melding en zegt wanneer, in één zin voor onder de kaart of in de chat.
  @MainActor static func zet(_ r: NS.Reis, nu: Date = Date()) async -> String { await zetMetTijd(r, nu: nu).zin }

  /// Als `zet`, en ook het moment en de reistijd los: de treinkaart zet die in de blauwe band.
  @MainActor static func zetMetTijd(_ r: NS.Reis, nu: Date = Date()) async -> Uitkomst {
    if Droog.nep { return Uitkomst(zin: "(proef) geen melding gezet") }
    _ = await Meldingen.vraagToestemming()
    // Hooguit 6 seconden: Kaarten of je locatie kan blijven hangen (simulator, 4 nov); dan 15 minuten.
    let route = await binnen(6) { await reisNaar(r.vanStation) }
    let reis = route?.tijd
    let gaan = r.van.addingTimeInterval(-(reis ?? 15 * 60) - 5 * 60)
    let c = UNMutableNotificationContent()
    c.title = L("Tijd om te gaan", "Time to go", "Zeit zu gehen")
    c.body = L("Je trein van \(NS.uur(r.van)) naar \(r.naarStation) vertrekt van spoor \(r.spoor).", "Your \(NS.uur(r.van)) train to \(r.naarStation) leaves from platform \(r.spoor).", "Dein Zug um \(NS.uur(r.van)) nach \(r.naarStation) fährt von Gleis \(r.spoor).")
    c.sound = .default
    c.threadIdentifier = "melo-trein"
    c.zet(.vertrekken)   // Time Sensitive: komt ook door een Focus heen
    let id = "trein-\(r.id)"
    let centrum = UNUserNotificationCenter.current()
    centrum.removePendingNotificationRequests(withIdentifiers: (await centrum.pendingNotificationRequests()).map(\.identifier).filter { $0.hasPrefix("trein-") })
    if gaan <= nu {
      return Uitkomst(zin: L("Je moet nu al gaan: de trein vertrekt om \(NS.uur(r.van)).", "You need to leave now: the train leaves at \(NS.uur(r.van)).", "Du musst jetzt los: der Zug fährt um \(NS.uur(r.van))."), gaan: nil, reisMinuten: reis.map { Int($0 / 60) }, lopen: route?.lopen ?? false)
    }
    let d = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: gaan)
    try? await centrum.add(UNNotificationRequest(identifier: id, content: c, trigger: UNCalendarNotificationTrigger(dateMatching: d, repeats: false)))
    TreinWacht.volg(r, gaan: gaan)
    TakenLijst.gedeeld.plan()   // iOS laten weten wanneer het weer moet kijken
    let hoe = reis == nil ? L("15 min reistijd aangenomen", "assuming 15 min to get there", "15 Min. Anfahrt angenommen")
                          : L("\(Int(reis! / 60)) min naar \(r.vanStation)", "\(Int(reis! / 60)) min to \(r.vanStation)", "\(Int(reis! / 60)) Min. bis \(r.vanStation)")
    return Uitkomst(zin: L("Ik herinner je om \(NS.uur(gaan)) (\(hoe), plus 5 min speling).", "I'll remind you at \(NS.uur(gaan)) (\(hoe), plus 5 min to spare).", "Ich erinnere dich um \(NS.uur(gaan)) (\(hoe), plus 5 Min. Puffer)."), gaan: gaan, reisMinuten: reis.map { Int($0 / 60) }, lopen: route?.lopen ?? false)
  }

  /// Het antwoord van `f`, of nil als dat langer dan `s` seconden duurt (zonder te wachten tot `f` toch nog klaar is).
  @MainActor static func binnen<T>(_ s: Double, _ f: @escaping @MainActor () async -> T?) async -> T? {
    await withCheckedContinuation { (c: CheckedContinuation<T?, Never>) in
      var klaar = false
      Task { @MainActor in let v = await f(); if !klaar { klaar = true; c.resume(returning: v) } }
      Task { @MainActor in try? await Task.sleep(for: .seconds(s)); if !klaar { klaar = true; c.resume(returning: nil) } }
    }
  }

  /// Hoe lang je onderweg bent naar het station, vanaf waar je nu bent: lopen als het dichtbij is, anders met de auto.
  @MainActor static func reistijd(naar station: String) async -> TimeInterval? { await reisNaar(station)?.tijd }

  /// Als `reistijd`, en of het lopen is (dichtbij) of met de auto.
  @MainActor static func reisNaar(_ station: String) async -> (tijd: TimeInterval, lopen: Bool)? {
    guard !station.isEmpty, let hier = await Koppelingen.hier() else { return nil }
    Verstuurd.noteer(.ophalen)   // Kaarten of Weer van Apple (App/Verstuurd.swift)
    let z = MKLocalSearch.Request(); z.naturalLanguageQuery = "station " + station
    z.region = MKCoordinateRegion(center: hier.coordinate, latitudinalMeters: 300_000, longitudinalMeters: 300_000)
    guard let doel = try? await MKLocalSearch(request: z).start().mapItems.first else { return nil }
    Verstuurd.noteer(.ophalen)   // Kaarten of Weer van Apple (App/Verstuurd.swift)
    let r = MKDirections.Request()
    r.source = MKMapItem(location: hier, address: nil)
    r.destination = doel
    let lopen = hier.distance(from: doel.location) < 2_500
    r.transportType = lopen ? .walking : .automobile
    guard let t = try? await MKDirections(request: r).calculateETA().expectedTravelTime else { return nil }
    return (t, lopen)
  }
}

/// De gekozen trein in de gaten houden tot hij vertrokken is. De beslissing zelf staat in NS.wachtStap (te toetsen zonder netwerk).
enum TreinWacht {
  static let sleutel = "trein.gevolgd"

  static var gevolgd: NS.Wacht? {
    get { UserDefaults.standard.data(forKey: sleutel).flatMap { try? JSONDecoder().decode(NS.Wacht.self, from: $0) } }
    set { UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: sleutel) }
  }

  static func volg(_ r: TreinRit, gaan: Date) {
    guard r.vanCode != nil, r.naarCode != nil else { return }
    gevolgd = NS.Wacht(rit: r, laatst: r, gaan: gaan)
  }

  /// Wanneer iOS de app weer mag wekken om te kijken: rond 90, 30 en 10 minuten voor vertrek. Nil = niets meer te volgen.
  static func volgende(nu: Date = Date()) -> Date? {
    guard let g = gevolgd, g.rit.van.addingTimeInterval(TimeInterval(g.laatst.vertraging * 60)) > nu else { return nil }
    return [90, 30, 10].map { g.rit.van.addingTimeInterval(-Double($0) * 60) }.first { $0 > nu.addingTimeInterval(60) } ?? nu.addingTimeInterval(5 * 60)
  }

  /// Bij NS kijken (NS.wachtStap beslist); bij nieuws een melding, en de herinnering om te gaan schuift mee met de vertraging.
  /// Lukt het ophalen niet (geen internet, NS druk), dan blijft alles zoals het was en kijkt Melo de volgende keer weer.
  /// Loopt er al een ronde? De app kijkt bij naar voren komen én op de achtergrond; twee rondes tegelijk lazen dezelfde stand
  /// en stuurden dezelfde melding twee keer (audit 18 nov).
  nonisolated(unsafe) private static var bezig = false
  private static let slot = NSLock()

  static func kijk(nu: Date = Date()) async {
    if Droog.nep { return }
    guard slot.withLock({ () -> Bool in if bezig { return false }; bezig = true; return true }) else { return }
    defer { slot.withLock { bezig = false } }
    guard let g = gevolgd, NS.klaar, let van = g.rit.vanCode, let naar = g.rit.naarCode else { return }
    let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]
    let tijd = f.string(from: g.rit.van.addingTimeInterval(-60)).addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
    let ritten: [TreinRit]
    if g.rit.van.addingTimeInterval(TimeInterval(g.laatst.vertraging * 60 + 5 * 60)) < nu { ritten = [] }   // vertrokken: niet meer vragen
    else {
      guard let j = try? await NS.haal("/v3/trips?fromStation=\(van)&toStation=\(naar)&dateTime=\(tijd)") else { return }
      ritten = NS.reizen(uit: j)
    }
    let u = NS.wachtStap(g, ritten: ritten, nu: nu)
    gevolgd = u.wacht
    let centrum = UNUserNotificationCenter.current()
    if let zin = u.melding {
      let c = UNMutableNotificationContent()
      c.title = L("Je trein", "Your train", "Dein Zug")
      c.body = zin
      c.sound = .default
      c.threadIdentifier = "melo-trein"
      c.zet(.reisWijziging)
      // Vaste naam per trein en zin: komt dezelfde zin toch nog eens, dan vervangt iOS de melding in plaats van een tweede.
      let id = "treinwacht-\(van)-\(naar)-\(Int(g.rit.van.timeIntervalSince1970))-" + Poort.afdruk(zin)
      try? await centrum.add(UNNotificationRequest(identifier: id, content: c, trigger: nil))
    }
    let oud = await centrum.pendingNotificationRequests().first { $0.identifier.hasPrefix("trein-") }
    if u.wacht == nil, u.melding != nil, let oud { centrum.removePendingNotificationRequests(withIdentifiers: [oud.identifier]) }   // vervallen: niet meer "tijd om te gaan" voor die trein
    if let gaan = u.nieuwGaan, let oud {
      centrum.removePendingNotificationRequests(withIdentifiers: [oud.identifier])
      let d = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: gaan)
      try? await centrum.add(UNNotificationRequest(identifier: oud.identifier, content: oud.content, trigger: UNCalendarNotificationTrigger(dateMatching: d, repeats: false)))
    }
  }
}

/// Kleur en naam van de vervoerder, uit de naam van de eerste trein ("NS Intercity 3045", "Arriva Stoptrein"). Geen logo's.
/// Herkent Melo hem niet, dan Melo-blauw.
struct Vervoerder {
  var naam: String
  /// De kop.
  var kleur: UInt32
  /// Tekst op de kop.
  var tekst: UInt32
  /// De band en de spoorcirkel.
  var donker: UInt32
  /// De spoorcirkel in donkere modus.
  var donkerNacht: UInt32
  /// De cirkel met de bel in de band.
  var kring: UInt32

  static let ns = Vervoerder(naam: "NS", kleur: 0xFFC917, tekst: 0x003082, donker: 0x003082, donkerNacht: 0x2E5BD1, kring: 0xFFC917)
  /// Berekend, niet bewaard: de naam volgt de taal van de kaart.
  static var melo: Vervoerder { Vervoerder(naam: L("Trein", "Train", "Zug"), kleur: 0x1A8CFF, tekst: 0xFFFFFF, donker: 0x0A5FC0, donkerNacht: 0x3D8BF0, kring: 0xFFFFFF) }
  /// Op woorden in de naam van de trein; NS-producten zonder "NS" ervoor (Intercity, Sprinter) zijn ook NS.
  static let tabel: [(woorden: [String], v: Vervoerder)] = [
    (["arriva"], Vervoerder(naam: "Arriva", kleur: 0x00A9CE, tekst: 0xFFFFFF, donker: 0x00758F, donkerNacht: 0x1592AE, kring: 0xFFFFFF)),
    (["keolis", "blauwnet"], Vervoerder(naam: "Keolis", kleur: 0x0095D9, tekst: 0xFFFFFF, donker: 0x005F8C, donkerNacht: 0x1A7FBF, kring: 0xFFFFFF)),
    (["qbuzz"], Vervoerder(naam: "Qbuzz", kleur: 0xE3001B, tekst: 0xFFFFFF, donker: 0xA80014, donkerNacht: 0xC81A2E, kring: 0xFFFFFF)),
    (["ns", "intercity", "sprinter", "ic", "spr", "ice", "eurocity"], ns),
  ]

  static func van(_ r: NS.Reis?) -> Vervoerder {
    guard let r else { return melo }
    let woorden = (r.treinen.split(separator: ",").first.map(String.init) ?? "").lowercased()
      .split(whereSeparator: { !$0.isLetter && $0 != "-" }).map(String.init)
    return tabel.first { $0.woorden.contains { woorden.contains($0) } }?.v ?? melo
  }
}
