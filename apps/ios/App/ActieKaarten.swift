// Actiekaarten onder een antwoord (5 nov, na de contactkaart: "vaker met deze dingen werken"). Waar Melo iets vond waar
// je meteen iets mee doet, staat onder de zin een kaart met knoppen, in dezelfde vorm als ContactKaart en PlekKaart: wit vlak,
// r18, haarlijn, titel en een grijze regel, een zwarte hoofdknop en grijze knoppen ernaast.
// - Route: reistijd uit Kaarten (Koppelingen.reisVast) met Route (hetzelfde vervoer) en Kopieer adres.
// - Afspraak: dagoverzicht, verzet en afgezegd, met Open in Agenda.
// - Link: bestanden (OneDrive, Dropbox), pull requests en issues (GitHub), mails (Outlook) met Open.
// Meer kaarten: een rij die opzij scrolt, zoals de plekkaarten. Zo blijft het antwoord kort en staat de tekst erboven bovenaan
// in beeld; een stapel van zes kaarten duwde het gesprek een scherm omlaag.
// Alleen feiten van de app zelf (Gedeeld/ContactGegevens.swift), nooit iets uit de tekst van het model.
import SwiftUI
import MapKit
import UserNotifications

/// De hoofdknop (zwart, wit in donker) en de grijze knop, zoals op ContactKaart.
enum KaartKnop {
  static func hoofd(_ tekst: String, _ icoon: String) -> some View {
    Label(tekst, systemImage: icoon).font(.system(size: meeschalend(14), weight: .semibold)).lineLimit(1)
      .foregroundStyle(Color(uiColor: .systemBackground)).padding(.horizontal, 14).frame(height: 34)
      .background(Capsule().fill(Color(uiColor: .label)))
  }
  static func grijs(_ tekst: String, _ icoon: String) -> some View {
    Label(tekst, systemImage: icoon).font(.system(size: meeschalend(14), weight: .medium)).lineLimit(1).foregroundStyle(Color(.label))
      .padding(.horizontal, 12).frame(height: 34).background(Capsule().fill(Color(.tertiarySystemFill)))
  }
}

extension View {
  /// Het vlak van een actiekaart: wit, r18, haarlijn.
  func kaartVlak(breedte: CGFloat?) -> some View {
    self.padding(14)
      // In een rij even hoog, met de knop onderaan (KaartRij: fixedSize).
      .frame(width: breedte, alignment: .leading)
      .frame(maxHeight: breedte == nil ? nil : .infinity, alignment: .topLeading)
      .frame(maxWidth: breedte == nil ? 360 : nil, alignment: .leading)
      .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.background))
      .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
  }
}

/// Eén kaart: zo breed als nodig (tot 360). Meer: een rij die opzij scrolt, elke kaart 264 breed.
struct KaartRij<Item, Kaart: View>: View {
  let items: [Item]
  let kaart: (Item, CGFloat?) -> Kaart
  var body: some View {
    if items.count == 1 { kaart(items[0], nil) }
    else {
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(alignment: .top, spacing: 10) { ForEach(items.indices, id: \.self) { kaart(items[$0], 264) } }
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, 20)
      }
      .padding(.horizontal, -20)
      .scrollClipDisabled()
    }
  }
}

/// Een knop die iets kopieert en even "Gekopieerd" zegt.
struct KopieerKnop: View {
  let tekst: String
  let waarde: String
  var id = "kaartKopieer"
  @State private var gekopieerd = false
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    Button {
      UIPasteboard.general.string = waarde
      withAnimation(Beweging.snel) { gekopieerd = true }
      Task { try? await Task.sleep(for: .seconds(1.5)); withAnimation(Beweging.snel) { gekopieerd = false } }
    } label: {
      KaartKnop.grijs(gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : tekst, gekopieerd ? "checkmark" : "doc.on.doc")
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier(id)
  }
}

// MARK: route

struct RouteKaart: View {
  let r: RouteKaartGegevens
  @Environment(\.openURL) private var open
  /// Nil: nog niet getikt.
  @State private var seintje: VertrekSeintje.Uitkomst?

  private var icoon: String {
    switch r.vervoer { case .lopen: "figure.walk"; case .fiets: "bicycle"; case .ov: "tram.fill"; case .auto: "car.fill" }
  }

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 12) {
        Image(systemName: icoon).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(.white)
          .frame(width: 44, height: 44).background(Circle().fill(MeloGezicht.blauw))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text(r.naam).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(Color(.label)).lineLimit(1)
          Text(Koppelingen.routeRegel(r)).font(.system(size: meeschalend(14))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1).monospacedDigit()
          if !r.adres.isEmpty {
            Text(r.adres).font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1)
          }
        }
        Spacer(minLength: 0)
      }
      HStack(spacing: 8) {
        Button(action: route) { KaartKnop.hoofd(L("Route", "Directions", "Route"), "arrow.triangle.turn.up.right.diamond.fill") }
          .buttonStyle(.plain).accessibilityIdentifier("routeKnop")
        KopieerKnop(tekst: L("Kopieer adres", "Copy address", "Adresse kopieren"), waarde: r.adres.isEmpty ? r.naam : r.naam + ", " + r.adres, id: "routeKopieer")
        Spacer(minLength: 0)
      }
      // Andere kaart-apps (13 nov): Google Maps altijd, bij ov ook 9292 en NS. Pas na jouw tik gaat er iets naar hen.
      HStack(spacing: 14) {
        if let g = r.googleURL { ander("Google Maps", g, id: "routeGoogle") }
        ForEach(r.ovPlanners, id: \.naam) { p in ander(p.naam, p.url, id: "route" + p.naam) }
        Spacer(minLength: 0)
      }
      if let v = RouteKaartGegevens.vertrek(weg: r.weg, begin: r.begin, nu: Date()) { vertrekRij(seintje == .teLaat ? .nu : v) }
    }
    .kaartVlak(breedte: nil)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("routeKaart")
  }

  private func ander(_ naam: String, _ u: URL, id: String) -> some View {
    Button { open(u) } label: {
      HStack(spacing: 3) {
        Text(naam)
        Image(systemName: "arrow.up.right").font(.system(size: meeschalend(15), weight: .semibold)).accessibilityHidden(true)
      }
      .font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(Color(.secondaryLabel))
    }
    .buttonStyle(.plain).accessibilityIdentifier(id)
  }

  /// Bij een afspraak: "Seintje om 14:35" (pas na jouw tik, dan pas de vraag om meldingen), of "Je moet nu weg".
  @ViewBuilder private func vertrekRij(_ v: RouteKaartGegevens.Vertrek) -> some View {
    switch v {
    case .nu:
      Label(L("Je moet nu weg", "You need to leave now", "Du musst jetzt los"), systemImage: "figure.walk.departure")
        .font(.system(size: meeschalend(14), weight: .semibold)).foregroundStyle(Color.orange)
        .accessibilityIdentifier("routeNuWeg")
    case .seintje(let weg):
      Button { Task { seintje = await VertrekSeintje.zet(r, om: weg) } } label: {
        switch seintje {
        case .staat?: KaartKnop.grijs(L("Seintje staat op \(KaartOpmaak.uur(weg))", "Reminder set for \(KaartOpmaak.uur(weg))", "Erinnerung um \(KaartOpmaak.uur(weg))"), "checkmark")
        case .uit?, .teLaat?: KaartKnop.grijs(L("Meldingen staan uit", "Notifications are off", "Mitteilungen sind aus"), "bell.slash")
        case nil: KaartKnop.grijs(L("Seintje om \(KaartOpmaak.uur(weg))", "Remind me at \(KaartOpmaak.uur(weg))", "Erinnern um \(KaartOpmaak.uur(weg))"), "bell")
        }
      }
      .buttonStyle(.plain).disabled(seintje == .staat).accessibilityIdentifier("routeSeintje")
    }
  }

  /// Kaarten van Apple met de route en hetzelfde vervoer (ook fietsen, dat geen dirflg heeft).
  private func route() {
    let doel = MKMapItem(location: CLLocation(latitude: r.breedte, longitude: r.lengte), address: nil)
    doel.name = r.naam
    let modus: String
    switch r.vervoer {
    case .lopen: modus = MKLaunchOptionsDirectionsModeWalking
    case .fiets: modus = MKLaunchOptionsDirectionsModeCycling
    case .ov: modus = MKLaunchOptionsDirectionsModeTransit
    case .auto: modus = MKLaunchOptionsDirectionsModeDriving
    }
    // Met een eigen vertrekpunt ("vanaf het Concertgebouw"): van daar, niet van waar je nu bent.
    if let b = r.vanBreedte, let l = r.vanLengte {
      let van = MKMapItem(location: CLLocation(latitude: b, longitude: l), address: nil)
      if !MKMapItem.openMaps(with: [van, doel], launchOptions: [MKLaunchOptionsDirectionsModeKey: modus]), let u = r.url { UIApplication.shared.open(u) }
      return
    }
    if !doel.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: modus]), let u = r.url { UIApplication.shared.open(u) }
  }
}

/// Eén melding op het moment dat je weg moet naar een afspraak (13 nov). Alleen na een tik op de routekaart.
enum VertrekSeintje {
  enum Uitkomst: Equatable { case staat, uit, teLaat }
  @MainActor static func zet(_ r: RouteKaartGegevens, om weg: Date, nu: Date = Date()) async -> Uitkomst {
    if Droog.nep { return .staat }   // proef (-droog, 14 nov): geen melding
    guard weg > nu else { return .teLaat }
    guard await Meldingen.vraagToestemming() else { return .uit }
    let c = UNMutableNotificationContent()
    let naar = r.afspraak ?? r.naam
    c.title = L("Tijd om te gaan naar \(naar)", "Time to leave for \(naar)", "Zeit, loszugehen: \(naar)")
    c.body = r.begin.map { b in
      L("Begint om \(KaartOpmaak.uur(b)). \(Koppelingen.routeRegel(r)).", "Starts at \(KaartOpmaak.uur(b)). \(Koppelingen.routeRegel(r)).", "Beginnt um \(KaartOpmaak.uur(b)). \(Koppelingen.routeRegel(r)).")
    } ?? Koppelingen.routeRegel(r)
    c.sound = .default
    c.threadIdentifier = "melo-vertrek"
    c.zet(.vertrekken)   // Time Sensitive, zoals de trein (App/TreinKaart.swift)
    // Over zoveel seconden, niet op een klokminuut: een vertrek over 20 seconden valt anders in een minuut die al begonnen is.
    let over = UNTimeIntervalNotificationTrigger(timeInterval: max(1, weg.timeIntervalSince(nu)), repeats: false)
    // Eén seintje per afspraak: opnieuw tikken vervangt het (zelfde id, het begin van de afspraak).
    let id = "vertrek-" + String(Int((r.begin ?? weg).timeIntervalSince1970))
    do {
      try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: over))
      return .staat
    } catch { return .uit }
  }
}

// MARK: afspraak

struct AfspraakKaarten: View {
  let afspraken: [AfspraakKaartGegevens]
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    KaartRij(items: afspraken) { a, b in AfspraakKaart(a: a, breedte: b) }
      .accessibilityIdentifier("afspraakKaarten")
  }
}

struct AfspraakKaart: View {
  let a: AfspraakKaartGegevens
  let breedte: CGFloat?
  @Environment(\.openURL) private var open

  /// "morgen · 10:00–11:00", "vr 7 nov · hele dag".
  static func wanneer(_ a: AfspraakKaartGegevens, nu: Date = Date(), taal: MeloTaal = .nu) -> String {
    MeloTaal.inTaal(taal) {
      let k = Calendar.current
      let n = k.dateComponents([.day], from: k.startOfDay(for: nu), to: k.startOfDay(for: a.begin)).day ?? 99
      let dag = n == 0 ? L("vandaag", "today", "heute") : n == 1 ? L("morgen", "tomorrow", "morgen") : KaartOpmaak.dag(a.begin, taal: taal)
      if a.heleDag { return dag + " · " + L("hele dag", "all day", "ganztägig") }
      return dag + " · " + KaartOpmaak.uur(a.begin, taal: taal) + "–" + KaartOpmaak.uur(a.eind, taal: taal)
    }
  }

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: a.afgezegd ? "calendar.badge.minus" : "calendar").font(.system(size: meeschalend(16), weight: .semibold))
          .foregroundStyle(a.afgezegd ? Color(.secondaryLabel) : MeloGezicht.blauw)
          .frame(width: 36, height: 36).background(Circle().fill(Color(.tertiarySystemFill)))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text(a.titel).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(Color(a.afgezegd ? .secondaryLabel : .label))
            .strikethrough(a.afgezegd).lineLimit(1)
          Text(Self.wanneer(a)).font(.system(size: meeschalend(14))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1).monospacedDigit()
          if !a.plek.isEmpty {
            HStack(spacing: 4) {
              Image(systemName: "mappin").accessibilityHidden(true)
              Text(a.plek).lineLimit(1)
            }
            .font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel))
          }
        }
        Spacer(minLength: 0)
      }
      if let u = a.url {
        if breedte != nil { Spacer(minLength: 0) }
        Button { open(u) } label: {
          if a.afgezegd { KaartKnop.grijs(L("Open in Agenda", "Open in Calendar", "Im Kalender öffnen"), "calendar") }
          else { KaartKnop.hoofd(L("Open in Agenda", "Open in Calendar", "Im Kalender öffnen"), "calendar") }
        }
        .buttonStyle(.plain).accessibilityIdentifier("afspraakOpen")
      }
    }
    .kaartVlak(breedte: breedte)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("afspraakKaart")
  }
}

// MARK: link (connectors)

struct LinkKaarten: View {
  let links: [LinkKaartGegevens]
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    KaartRij(items: links) { l, b in LinkKaart(l: l, breedte: b) }
      .accessibilityIdentifier("linkKaarten")
  }
}

struct LinkKaart: View {
  let l: LinkKaartGegevens
  let breedte: CGFloat?
  @Environment(\.openURL) private var open
  @State private var schrijft = false

  private var icoon: String {
    switch l.soort {
    case .bestand: l.titel.lowercased().hasSuffix(".pdf") ? "doc.richtext" : "doc"
    case .pullRequest: "arrow.triangle.pull"
    case .issue: "smallcircle.filled.circle"
    case .mail: "envelope"
    case .pakket: "shippingbox"
    }
  }
  private func antwoord(_ aan: String) {
    schrijft = true
    Task { @MainActor in
      let tekst = await MailVoorstellen.antwoordTekst(l.antwoordOver ?? l.titel) ?? ""
      schrijft = false
      MailConceptOpener.gedeeld.concept = MailConcept(aan: aan, onderwerp: AntwoordRegels.onderwerp(l.titel), tekst: tekst, van: l.antwoordVan ?? "")
    }
  }

  private var knop: String {
    switch l.soort {
    // Gmail-kaarten (8 nov, Gedeeld/Mailbronnen.swift) openen Gmail op het web; iCloud-kaarten hebben geen link.
    case .mail where l.url?.host == "mail.google.com": L("Open in Gmail", "Open in Gmail", "In Gmail öffnen")
    case .mail: L("Open in Outlook", "Open in Outlook", "In Outlook öffnen")
    case .pakket: L("Volg", "Track", "Verfolgen")
    default: L("Open", "Open", "Öffnen")
    }
  }

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .top, spacing: 12) {
        Image(systemName: icoon).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(Color(.label))
          .frame(width: 36, height: 36).background(Circle().fill(Color(.tertiarySystemFill)))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text(l.titel).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(Color(.label))
            .lineLimit(2).multilineTextAlignment(.leading)
          Text(l.regel).font(.system(size: meeschalend(14))).foregroundStyle(Color(.secondaryLabel)).lineLimit(2)
        }
        Spacer(minLength: 0)
      }
      if l.verdacht {
        // Een opdracht aan een AI in de naam of de mail (Herkomst.verdacht): zichtbaar op de kaart, en de link alleen grijs.
        // Kort op de kaart (de lijst erboven zegt het helemaal), zodat de kaarten in de rij niet veel hoger worden.
        Label(L("Verdacht", "Suspicious", "Verdächtig"), systemImage: "exclamationmark.triangle.fill")
          .font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(Color.orange).lineLimit(1)
          .accessibilityLabel(L("Verdacht: bevat een opdracht aan een AI", "Suspicious: contains an instruction to an AI", "Verdächtig: enthält eine Anweisung an eine KI"))
          .accessibilityIdentifier("linkVerdacht")
      }
      if l.url != nil || l.antwoordAan != nil, breedte != nil { Spacer(minLength: 0) }
      if let u = l.url {
        Button { open(u) } label: {
          if l.verdacht { KaartKnop.grijs(knop, "arrow.up.right") } else { KaartKnop.hoofd(knop, "arrow.up.right") }
        }
        .buttonStyle(.plain).accessibilityIdentifier("linkOpen")
      }
      // Mail van een mens (8 nov): een antwoord als concept in Mail, met het voorstel van het model erin. Versturen doe jij.
      if let aan = l.antwoordAan, !l.verdacht {
        Button { antwoord(aan) } label: {
          let tekst = schrijft ? L("Even schrijven…", "Writing…", "Schreibe…") : L("Antwoord in Mail", "Reply in Mail", "In Mail antworten")
          if l.url == nil { KaartKnop.hoofd(tekst, "arrowshape.turn.up.left") } else { KaartKnop.grijs(tekst, "arrowshape.turn.up.left") }
        }
        .buttonStyle(.plain).disabled(schrijft).accessibilityIdentifier("linkAntwoord")
      }
    }
    .kaartVlak(breedte: breedte)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("linkKaart")
  }
}
