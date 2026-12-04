// Reiskaarten in de chat (7 nov 2026: "we moeten meer worden zoals muse.. plan flights en trips, maak reservations";
// daarna: "maak het mooier die kaarten. kijk naar hoe google, apple en chatgpt het doen"). Gegevens en links: Gedeeld/Reizen.swift.
//
// Vorm, per kaart naar een voorbeeld:
// - Vlucht en trein: zoals een instapkaart in Apple Wallet en de resultaten van Google Vluchten. Grote codes (AMS ✈ BCN), de
//   steden eronder, een stippellijn, dan Heen, Terug en Reizigers in drie kolommen. Geen prijs of maatschappij: die hebben we
//   niet, en verzinnen doen we niet.
// - Hotel en restaurant: zoals de plaatskaart van Apple Kaarten en de kaarten van Booking.com in ChatGPT. Bovenaan een beeld
//   (Look Around van het restaurant, een kaartje van de stad bij een hotel), eronder naam en regel. Bij het restaurant de knoppen
//   van Kaarten: even breed, icoon boven het woord.
// - Agenda: zoals Apple Agenda. Een datumtegel met de maand in rood.
// Alle kaarten even breed (280) en even hoog in een rij die opzij scrolt, hoek 22, een haarlijn en een zachte schaduw.
//
// Melo boekt en betaalt nooit: elke knop opent de site of app waar jij zelf boekt. Alleen "Zet in agenda" doet iets op je
// iPhone, en pas na jouw tik. De beelden komen van Kaarten van Apple: alleen de naam en de stad gaan naar Apple, net als bij Plekken.
import SwiftUI
import MapKit
import EventKit

struct ReisKaarten: View {
  let kaarten: [ReisKaartGegevens]
  var body: some View {
    // De kaarten met beeld in een rij; de agenda als smalle rij eronder (zoals de banner "Zet in agenda" bij Apple), anders
    // rekte hij mee met de hoge restaurantkaart en bleef er een leeg vlak over.
    let rij = kaarten.filter { $0.soort != .agenda }
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      if rij.count == 1 { ReisKaart(k: rij[0], breedte: nil) }
      else if rij.count > 1 {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(alignment: .top, spacing: Ruimte.groep) { ForEach(rij) { ReisKaart(k: $0, breedte: 280) } }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.bij)
        }
        .padding(.horizontal, -20).padding(.vertical, -6)
        .scrollClipDisabled()
      }
      ForEach(kaarten.filter { $0.soort == .agenda }) { AgendaRij(k: $0) }
    }
    .accessibilityIdentifier("reisKaarten")
  }
}

struct ReisKaart: View {
  let k: ReisKaartGegevens
  let breedte: CGFloat?
  @Environment(\.openURL) private var open
  @State private var plek: MKMapItem?
  @State private var beeld: UIImage?

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      switch k.soort {
      case .vlucht, .trein: route
      case .hotel: hotel
      case .tafel, .ticket: tafel
      case .agenda: AgendaRij(k: k)
      }
    }
    .frame(width: breedte, alignment: .topLeading)
    .frame(maxWidth: breedte == nil ? 360 : nil, maxHeight: breedte == nil ? nil : .infinity, alignment: .topLeading)
    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(.systemBackground)))
    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
    .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("reisKaart.\(k.soort.rawValue)")
    .task(id: k.id) { await laadBeeld() }
  }

  // MARK: vlucht en trein

  private var route: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      HStack(spacing: Ruimte.bij) {
        Image(systemName: k.soort == .vlucht ? "airplane" : "tram.fill").font(.system(size: macMaat(12), weight: .semibold))
        Text(k.soort == .vlucht ? (k.retour == nil && k.vertrek != nil ? L("Vlucht · enkele reis", "Flight · one way", "Flug · einfach") : L("Vlucht · retour", "Flight · return", "Flug · hin und zurück"))
             : L("Trein", "Train", "Zug"))
          .font(.system(size: macMaat(13), weight: .semibold))
      }
      .foregroundStyle(MeloGezicht.blauw)
      HStack(alignment: .top, spacing: Ruimte.bij) {
        plaats(code: k.vanCode, naam: k.van, links: true)
        VStack(spacing: 0) {
          HStack(spacing: Ruimte.tegen) {
            Stippel()
            Image(systemName: k.soort == .vlucht ? "airplane" : "tram.fill").font(.system(size: macMaat(14), weight: .semibold)).foregroundStyle(Color(.label))
            Stippel()
          }
          .frame(height: 34)
        }
        .frame(maxWidth: .infinity)
        plaats(code: k.naarCode, naam: k.naar, links: false)
      }
      Stippel().padding(.horizontal, -16)
      if k.vertrek == nil {
        // Zonder data geen streepjes, maar één eerlijke regel (Melo vraagt in de zin erboven naar de data).
        Text(L("Data kies je op de site, of zeg ze tegen Melo", "Pick the dates on the site, or tell Melo", "Daten wählst du auf der Seite, oder sag sie Melo"))
          .font(.system(size: macMaat(14))).foregroundStyle(Color(.secondaryLabel)).fixedSize(horizontal: false, vertical: true)
      } else {
        HStack(alignment: .top, spacing: 0) {
          veld(L("Heen", "Depart", "Hin"), Self.dag(k.vertrek!))
          if k.retour != nil { veld(L("Terug", "Return", "Zurück"), Self.dag(k.retour!)) }
          veld(L("Reizigers", "Travellers", "Reisende"), String(k.personen))
        }
      }
      Spacer(minLength: 0)
      VStack(spacing: Ruimte.bij) {
        if let u = k.url { volle(L("Bekijk op \(k.knop)", "View on \(k.knop)", "Auf \(k.knop) ansehen"), "arrow.up.right") { open(u) }.accessibilityIdentifier("reisOpen") }
        if let t = k.tweedeKnop, let u = k.tweedeURL {
          Button { open(u) } label: {
            Text(L("of vergelijk op \(t)", "or compare on \(t)", "oder vergleichen auf \(t)")).font(.system(size: macMaat(13), weight: .medium)).foregroundStyle(Color(.secondaryLabel))
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(.plain).accessibilityIdentifier("reisTweede")
        }
      }
    }
    .padding(Ruimte.groep)
  }

  /// "AMS" groot met "Amsterdam" eronder; zonder code de stad zelf, iets kleiner.
  private func plaats(code: String, naam: String, links: Bool) -> some View {
    VStack(alignment: links ? .leading : .trailing, spacing: Ruimte.tegen) {
      Text(code.isEmpty ? naam : code)
        .font(.system(size: macMaat(code.isEmpty ? 20 : 30), weight: .bold, design: .rounded)).foregroundStyle(Color(.label))
        .lineLimit(1).minimumScaleFactor(0.6)
      if !code.isEmpty { Text(naam).font(.system(size: macMaat(12))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1) }
    }
    .frame(minHeight: 34)
  }

  private func veld(_ kop: String, _ waarde: String) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.tegen) {
      Text(kop).font(.system(size: macMaat(11), weight: .medium)).foregroundStyle(Color(.secondaryLabel)).textCase(.uppercase)
      Text(waarde).font(.system(size: macMaat(15), weight: .semibold)).foregroundStyle(Color(.label)).lineLimit(1).minimumScaleFactor(0.8).monospacedDigit()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  // MARK: hotel

  private var hotel: some View {
    VStack(alignment: .leading, spacing: 0) {
      kop(hoogte: 128) {
        if let n = k.nachten {
          Text(n == 1 ? L("1 nacht", "1 night", "1 Nacht") : L("\(n) nachten", "\(n) nights", "\(n) Nächte"))
            .font(.system(size: macMaat(12), weight: .semibold)).foregroundStyle(Color(.label))
            .padding(.horizontal, 10).padding(.vertical, 5).background(Capsule().fill(.regularMaterial)).padding(10)
        }
      }
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(L("Hotels in \(k.naar)", "Hotels in \(k.naar)", "Hotels in \(k.naar)")).font(.system(size: macMaat(17), weight: .semibold)).foregroundStyle(Color(.label)).lineLimit(1)
        Text([k.vertrek.map { d in k.retour.map { Self.dag(d) + " – " + Self.dag($0) } ?? Self.dag(d) }, Reizen.aantal(k.personen)].compactMap { $0 }.joined(separator: " · "))
          .font(.system(size: macMaat(14))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1).monospacedDigit()
        if k.vertrek == nil { Text(L("Data kies je op de site", "Pick the dates on the site", "Daten wählst du auf der Seite")).font(.system(size: macMaat(13))).foregroundStyle(Color(.secondaryLabel)) }
        Spacer(minLength: Ruimte.groep)
        if let u = k.url { volle(L("Bekijk op \(k.knop)", "View on \(k.knop)", "Auf \(k.knop) ansehen"), "arrow.up.right") { open(u) }.accessibilityIdentifier("reisOpen") }
      }
      .padding(Ruimte.groep)
    }
  }

  // MARK: restaurant

  private var tafel: some View {
    VStack(alignment: .leading, spacing: 0) {
      kop(hoogte: 128) { EmptyView() }
      VStack(alignment: .leading, spacing: Ruimte.bij) {
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(k.titel).font(.system(size: macMaat(17), weight: .semibold)).foregroundStyle(Color(.label)).lineLimit(1)
          Text(adres ?? (k.soort == .ticket ? k.naar : k.naar.isEmpty ? L("Restaurant", "Restaurant", "Restaurant") : L("Restaurant in \(k.naar)", "Restaurant in \(k.naar)", "Restaurant in \(k.naar)")))
            .font(.system(size: macMaat(13))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1)
        }
        // De reservering zelf, als een zacht blauw vlak (zoals de tijdsloten bij Google en OpenTable).
        HStack(spacing: Ruimte.bij) {
          Image(systemName: "calendar").font(.system(size: macMaat(12), weight: .semibold))
          Text([k.vertrek.map(Self.dag) ?? (k.soort == .ticket ? L("datum kies je op hun site", "pick the date on their site", "Datum auf der Seite") : nil), k.tijd,
                k.soort == .ticket ? (k.personen == 1 ? L("1 kaartje", "1 ticket", "1 Karte") : L("\(k.personen) kaartjes", "\(k.personen) tickets", "\(k.personen) Karten")) : L("\(k.personen) pers.", "\(k.personen) ppl", "\(k.personen) Pers.")].compactMap { $0 }.joined(separator: " · "))
            .font(.system(size: macMaat(13), weight: .semibold)).monospacedDigit().lineLimit(1)
        }
        .foregroundStyle(MeloGezicht.blauw)
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(MeloGezicht.blauw.opacity(0.1)))
        Spacer(minLength: 0)
        if k.soort == .ticket {
          // Kaartjes: de eigen site van de plek (uit Kaarten), anders zoeken; jij koopt ze daar.
          HStack(spacing: Ruimte.bij) {
            actie(L("Tickets", "Tickets", "Tickets"), "ticket.fill", hoofd: true) { if let w = plek?.url { open(w) } else if let u = k.tweedeURL { open(u) } }
              .accessibilityIdentifier("reisTickets")
            actie(L("Route", "Directions", "Route"), "arrow.triangle.turn.up.right.diamond.fill") {
              if let p = plek { p.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault]) } else if let u = k.url { open(u) }
            }
            if let u = k.tweedeURL { actie(L("Zoek", "Search", "Suchen"), "magnifyingglass") { open(u) }.accessibilityIdentifier("reisZoek") }
          }
        } else {
        HStack(spacing: Ruimte.bij) {
          actie(L("Open in Kaarten", "Open in Maps", "In Karten öffnen"), "map", hoofd: true) { if let p = plek { p.openInMaps() } else if let u = k.url { open(u) } }
            .accessibilityIdentifier("reisReserveer")
          if let tel = plek?.phoneNumber, let u = URL(string: "tel:" + tel.filter { $0.isNumber || $0 == "+" }) {
            actie(L("Bel", "Call", "Anrufen"), "phone.fill") { open(u) }.accessibilityIdentifier("reisBel")
          }
          if let w = plek?.url { actie(L("Website", "Website", "Website"), "safari") { open(w) }.accessibilityIdentifier("reisWebsite") }
          else if let u = k.tweedeURL { actie(L("Zoek", "Search", "Suchen"), "magnifyingglass") { open(u) }.accessibilityIdentifier("reisZoek") }
          if let b = k.kopieer { KopieerActie(waarde: b) }
        }
        }
      }
      .padding(Ruimte.groep)
    }
  }

  /// "Kamerlingh Onnes Laan 3, Amsterdam" van Kaarten van Apple.
  private var adres: String? {
    guard let m = plek?.placemark, let straat = m.thoroughfare else { return nil }
    return [straat, m.subThoroughfare].compactMap { $0 }.joined(separator: " ") + (m.locality.map { ", " + $0 } ?? "")
  }

  // MARK: onderdelen

  /// Het beeld bovenaan: Look Around of een kaartje, met een zachte overgang; leeg vlak zolang het laadt.
  private func kop<Inhoud: View>(hoogte: CGFloat, @ViewBuilder _ inhoud: () -> Inhoud) -> some View {
    Rectangle().fill(Color(.tertiarySystemFill))
      .overlay {
        if let beeld { Image(uiImage: beeld).resizable().scaledToFill().transition(.opacity) }
        else { Image(systemName: k.soort == .tafel ? "fork.knife" : k.soort == .ticket ? "ticket" : "bed.double.fill").font(.system(size: 22)).foregroundStyle(.tertiary) }
      }
      .overlay(alignment: .bottomLeading) { inhoud() }
      .frame(height: hoogte).frame(maxWidth: .infinity)
      .clipped()
  }

  /// De hoofdknop over de hele breedte (zwart, wit in donker), of grijs.
  private func volle(_ tekst: String, _ icoon: String, grijs: Bool = false, actie: @escaping () -> Void) -> some View {
    Button(action: actie) {
      Label(tekst, systemImage: icoon).font(.system(size: macMaat(15), weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
        .foregroundStyle(grijs ? Color(.label) : Color(.systemBackground))
        .frame(maxWidth: .infinity).frame(height: 42)
        .background(Capsule().fill(grijs ? Color(.tertiarySystemFill) : Color(.label)))
    }
    .buttonStyle(.plain)
  }

  /// Een knop zoals in Apple Kaarten: even breed, icoon boven het woord.
  private func actie(_ tekst: String, _ icoon: String, hoofd: Bool = false, _ doe: @escaping () -> Void) -> some View {
    Button(action: doe) { ActieVlak(tekst: tekst, icoon: icoon, hoofd: hoofd) }.buttonStyle(.plain)
  }

  static func dag(_ d: Date) -> String { let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("EEEdMMM"); return f.string(from: d) }
  static func maand(_ d: Date) -> String { let f = DateFormatter(); f.locale = MeloTaal.nu.locale; f.setLocalizedDateFormatFromTemplate("MMM"); return f.string(from: d).uppercased().replacingOccurrences(of: ".", with: "") }
  static func dagNummer(_ d: Date) -> String { String(Calendar.current.component(.day, from: d)) }

  private func laadBeeld() async {
    // Op de Mac alleen met Zoeken aan (8 nov): Melo zegt hier dat wat je typt niet over internet gaat, en de naam van het
    // restaurant en de stad gaan voor het beeld naar Kaarten van Apple. Zonder Zoeken een icoon; de knoppen werken gewoon.
    guard Zoeken.aan else { return }
    switch k.soort {
    case .tafel, .ticket:
      plek = await Self.zoekRestaurant(k)
      if let p = plek { beeld = await Self.plaatje(van: p, meters: 300) }
    case .hotel:
      let r = MKLocalSearch.Request(); r.naturalLanguageQuery = k.plek; r.resultTypes = .address
      if let stad = try? await MKLocalSearch(request: r).start().mapItems.first { beeld = await Self.plaatje(van: stad, meters: 6000, alleenKaart: true) }
    default: break
    }
  }

  private static let geheugen = NSCache<NSString, UIImage>()
  /// Look Around van de plek (straatfoto), anders een kaartje van Apple. Bij een stad alleen het kaartje.
  static func plaatje(van item: MKMapItem, meters: Double, alleenKaart: Bool = false) async -> UIImage? {
    let c = item.placemark.coordinate
    let sleutel = "\(c.latitude),\(c.longitude),\(meters)" as NSString
    if let p = geheugen.object(forKey: sleutel) { return p }
    let maat = CGSize(width: 600, height: 280)
    var p: UIImage?
    if !alleenKaart, let scene = try? await MKLookAroundSceneRequest(mapItem: item).scene {
      let o = MKLookAroundSnapshotter.Options(); o.size = maat
      p = try? await MKLookAroundSnapshotter(scene: scene, options: o).snapshot.image
    }
    if p == nil {
      let o = MKMapSnapshotter.Options()
      o.region = MKCoordinateRegion(center: c, latitudinalMeters: meters, longitudinalMeters: meters)
      o.size = maat; o.pointOfInterestFilter = alleenKaart ? .excludingAll : .includingAll
      p = try? await MKMapSnapshotter(options: o).start().image
    }
    if let p { geheugen.setObject(p, forKey: sleutel) }
    return p
  }

  /// Het restaurant in Kaarten van Apple: naam plus stad uit de zoekterm. Nil als Apple niets eetbaars vindt.
  static func zoekRestaurant(_ k: ReisKaartGegevens) async -> MKMapItem? {
    guard !k.plek.isEmpty else { return nil }
    let r = MKLocalSearch.Request(); r.naturalLanguageQuery = k.plek; r.resultTypes = .pointOfInterest
    // Een restaurant: alleen eten en drinken; kaartjes: een museum, zaal of park, dus geen filter.
    if k.soort == .tafel { r.pointOfInterestFilter = MKPointOfInterestFilter(including: [.restaurant, .cafe, .bakery, .brewery, .winery, .nightlife]) }
    // Zonder stad: eerst in Nederland zoeken (Melo begint in Nederland), niet ergens op de wereld.
    r.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 52.2, longitude: 5.3), latitudinalMeters: 350_000, longitudinalMeters: 350_000)
    return try? await MKLocalSearch(request: r).start().mapItems.first
  }
}

/// Het vlak van een knop zoals in Apple Kaarten.
struct ActieVlak: View {
  let tekst: String
  let icoon: String
  var hoofd = false
  var body: some View {
    VStack(spacing: Ruimte.tegen) {
      Image(systemName: icoon).font(.system(size: macMaat(15), weight: .semibold))
      Text(tekst).font(.system(size: macMaat(11), weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
    }
    .padding(.horizontal, Ruimte.tegen)
    .foregroundStyle(hoofd ? Color(.systemBackground) : MeloGezicht.blauw)
    .frame(maxWidth: .infinity).frame(height: 54)
    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(hoofd ? Color(.label) : Color(.tertiarySystemFill)))
  }
}

/// Kopieer het reserveringsbericht, met even "Gekopieerd".
struct KopieerActie: View {
  let waarde: String
  @State private var gekopieerd = false
  var body: some View {
    Button {
      NSPasteboard.general.clearContents(); NSPasteboard.general.setString(waarde, forType: .string)
      withAnimation(Beweging.snel) { gekopieerd = true }
      Task { try? await Task.sleep(for: .seconds(1.5)); withAnimation(Beweging.snel) { gekopieerd = false } }
    } label: {
      ActieVlak(tekst: gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Bericht", "Message", "Nachricht"), icoon: gekopieerd ? "checkmark" : "text.bubble")
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("reisKopieer")
  }
}

/// Een stippellijn, zoals op een instapkaart.
struct Stippel: View {
  var body: some View {
    GeometryReader { g in
      Path { p in p.move(to: CGPoint(x: 0, y: 0.5)); p.addLine(to: CGPoint(x: g.size.width, y: 0.5)) }
        .stroke(Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
    }
    .frame(height: 1)
  }
}

/// De agenda als smalle rij: datumtegel zoals Apple Agenda, titel en tijd, en rechts Zet erin.
struct AgendaRij: View {
  let k: ReisKaartGegevens
  @State private var inAgenda: Bool?

  var body: some View {
    HStack(spacing: Ruimte.groep) {
      if let d = k.begin {
        VStack(spacing: 0) {
          Text(ReisKaart.maand(d)).font(.system(size: macMaat(10), weight: .bold)).foregroundStyle(.white)
            .frame(maxWidth: .infinity).frame(height: 15).background(Color.red)
          Text(ReisKaart.dagNummer(d)).font(.system(size: macMaat(19), weight: .semibold, design: .rounded)).foregroundStyle(Color(.label))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 42, height: 46)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityHidden(true)
      }
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(k.agendaTitel).font(.system(size: macMaat(15), weight: .semibold)).foregroundStyle(Color(.label)).lineLimit(1)
        Text(regel).font(.system(size: macMaat(13))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1).monospacedDigit()
      }
      Spacer(minLength: 0)
      Button(action: zetErin) {
        Group {
          switch inAgenda {
          case true?: Label(L("Staat erin", "Added", "Eingetragen"), systemImage: "checkmark")
          case false?: Label(L("Geen toegang", "No access", "Kein Zugriff"), systemImage: "exclamationmark.triangle")
          case nil: Label(L("Zet erin", "Add", "Eintragen"), systemImage: "calendar.badge.plus")
          }
        }
        .font(.system(size: macMaat(14), weight: .semibold)).lineLimit(1).fixedSize()
        .foregroundStyle(inAgenda == true ? Color.green : Color(.label))
        .padding(.horizontal, 14).frame(height: 34)
        .background(Capsule().fill(Color(.tertiarySystemFill)))
      }
      .buttonStyle(.plain).disabled(inAgenda == true).accessibilityIdentifier("reisAgenda")
    }
    .padding(Ruimte.groep)
    .frame(maxWidth: 360, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(.systemBackground)))
    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
    .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("reisKaart.agenda")
  }

  private var regel: String {
    guard let b = k.begin else { return "" }
    if !k.heleDag, let t = k.tijd { return ReisKaart.dag(b) + " · " + t }
    let laatste = k.eind.flatMap { Calendar.current.date(byAdding: .day, value: -1, to: $0) }
    if let l = laatste, l > b { return ReisKaart.dag(b) + " – " + ReisKaart.dag(l) }
    return ReisKaart.dag(b) + " · " + L("hele dag", "all day", "ganztägig")
  }

  /// Pas na jouw tik: de reis of de tafel in Agenda (alleen schrijven; Melo leest je agenda hiervoor niet).
  private func zetErin() {
    guard let begin = k.begin, let eind = k.eind else { return }
    Task {
      let w = EKEventStore()
      guard (try? await w.requestWriteOnlyAccessToEvents()) == true else { withAnimation(Beweging.snel) { inAgenda = false }; return }
      let e = EKEvent(eventStore: w)
      e.title = k.agendaTitel; e.startDate = begin; e.endDate = eind; e.isAllDay = k.heleDag; e.location = k.plek
      e.calendar = w.defaultCalendarForNewEvents
      do { try w.save(e, span: .thisEvent); withAnimation(Beweging.groei) { inAgenda = true } } catch { withAnimation(Beweging.snel) { inAgenda = false } }
    }
  }

}
