// Openingstijden als lijst zoals "Plaatsen" bij Google (7 nov 2026: "dit is toch nogsteeds niet goed... op google komt
// het clean", met een screenshot): bovenaan een kaartje met een speld per vestiging, daaronder per vestiging één rij met een
// foto, de naam en "adres · Open tot 18:00". Tik op een rij: de week (vandaag vet) en Route, Bel en Website klappen open.
// Geen beoordelingen: die hebben we niet. Eén keer onderaan waar de tijden vandaan komen.
// Beelden van Kaarten van Apple (Look Around, anders een kaartje); alleen coördinaten gaan naar Apple, zoals bij Plekken.
import SwiftUI
import MapKit

struct OpeningstijdenKaarten: View {
  let plekken: [OpenPlek]
  @State private var open: String?

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    VStack(alignment: .leading, spacing: 0) {
      PlekkenKaartje(plekken: plekken) { id in withAnimation(Beweging.groei) { open = id } }.frame(height: 170).clipped()
      ForEach(Array(plekken.enumerated()), id: \.element.id) { i, p in
        if i > 0 { Divider().padding(.leading, Ruimte.groep) }
        OpeningstijdenRij(p: p, nummer: plekken.count > 1 ? i + 1 : nil, open: open == p.id || plekken.count == 1) {
          withAnimation(Beweging.groei) { open = open == p.id ? nil : p.id }
        }
      }
      if let bron = plekken.first(where: { !$0.bron.isEmpty })?.bron {
        Text(L("Tijden van \(bron). Op feestdagen kan het anders zijn.", "Hours from \(bron). May differ on holidays.", "Zeiten von \(bron). An Feiertagen kann es abweichen."))
          .font(.system(size: meeschalend(15))).foregroundStyle(Color(.tertiaryLabel))
          .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.bij)
          .frame(maxWidth: .infinity, alignment: .leading)
          .overlay(alignment: .top) { Divider() }
      }
    }
    .frame(maxWidth: 420, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(.systemBackground)))
    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
    .shadow(color: .black.opacity(0.05), radius: 10, y: 3)
    .accessibilityIdentifier("openingstijdenKaarten")
  }
}

/// Eén vestiging: foto, naam, "adres · Open tot 18:00"; open geklapt de week en de knoppen.
struct OpeningstijdenRij: View {
  let p: OpenPlek
  let nummer: Int?
  let open: Bool
  let tik: () -> Void
  @Environment(\.openURL) private var url

  private var vandaag: Int { var k = Calendar(identifier: .gregorian); k.timeZone = p.zone; return k.component(.weekday, from: Date()) }

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      Button(action: tik) {
        HStack(spacing: Ruimte.groep) {
          PlekFoto(p: p).frame(width: 64, height: 64).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(p.naam).font(.system(size: meeschalend(16), weight: .semibold)).foregroundStyle(Color(.label)).lineLimit(1)
            Text(p.adres.components(separatedBy: ",").first ?? p.adres).font(.system(size: meeschalend(14))).foregroundStyle(Color(.secondaryLabel)).lineLimit(1)
            stand.lineLimit(1)
          }
          Spacer(minLength: 0)
          if let nummer {
            Text("\(nummer)").font(.system(size: meeschalend(15), weight: .bold)).foregroundStyle(.white)
              .frame(width: 22, height: 22).background(Circle().fill(Color.red))
              .accessibilityHidden(true)
          }
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("openRij")
      if open {
        if let w = p.week {
          VStack(spacing: Ruimte.tegen) {
            ForEach(Openingstijden.volgorde(), id: \.self) { d in
              HStack {
                Text(Openingstijden.dagNaam(d).capitalized)
                Spacer(minLength: Ruimte.bij)
                Text(Openingstijden.blokken(w.dagen[d])).monospacedDigit()
              }
              .font(.system(size: meeschalend(14), weight: d == vandaag ? .semibold : .regular))
              .foregroundStyle(d == vandaag ? Color(.label) : Color(.secondaryLabel))
            }
          }
          .padding(.leading, 64 + Ruimte.groep)   // onder de naam: de foto (64) plus de ruimte
        }
        HStack(spacing: Ruimte.bij) {
          knop(L("Route", "Directions", "Route"), "arrow.triangle.turn.up.right.diamond.fill", hoofd: true, actie: route)
          if let tel = p.telefoon, let u = URL(string: "tel:" + tel.filter { $0.isNumber || $0 == "+" }) { knop(L("Bel", "Call", "Anrufen"), "phone.fill") { url(u) } }
          if let s = p.site { knop(L("Website", "Website", "Website"), "safari") { url(s) } }
        }
      }
    }
    .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.groep)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("openingstijdenKaart")
  }

  /// "Open · tot 18:00" (Open in groen), "Dicht · opent ma 11:00" (Dicht in rood), of "Tijden niet gevonden".
  private var stand: some View {
    let s = p.stand()
    guard p.week != nil else {
      return Text(L("Tijden niet gevonden", "Hours not found", "Zeiten nicht gefunden"))
        .font(.system(size: meeschalend(14))).foregroundStyle(Color(.secondaryLabel))
    }
    let delen = Openingstijden.standTekst(s).components(separatedBy: " · ")
    let kleur: Color = { if case .open = s { return .green }; if case .onbekend = s { return Color(.secondaryLabel) }; return .red }()
    return (Text(delen[0]).foregroundStyle(kleur).fontWeight(.semibold) + Text(delen.count > 1 ? " · " + delen[1] : "").foregroundStyle(Color(.secondaryLabel)))
      .font(.system(size: meeschalend(14))).monospacedDigit()
  }

  private func knop(_ tekst: String, _ icoon: String, hoofd: Bool = false, actie: @escaping () -> Void) -> some View {
    Button(action: actie) {
      Label(tekst, systemImage: icoon).font(.system(size: meeschalend(14), weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
        .foregroundStyle(hoofd ? Color(.systemBackground) : Color(.label))
        .padding(.horizontal, 12).frame(height: 34)
        .frame(maxWidth: .infinity)
        .background(Capsule().fill(hoofd ? Color(.label) : Color(.tertiarySystemFill)))
    }
    .buttonStyle(.plain)
  }

  /// Met tijden de route; zonder tijden de plaatskaart in Kaarten (daar staan ze vaak wel).
  private func route() {
    let item = MKMapItem(location: CLLocation(latitude: p.breedte, longitude: p.lengte), address: nil)
    item.name = p.naam
    item.openInMaps(launchOptions: p.week == nil ? nil : [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault])
  }
}

/// Een straatfoto van Look Around bij de vestiging, anders een kaartje.
struct PlekFoto: View {
  let p: OpenPlek
  @State private var beeld: UIImage?
  private static let geheugen = NSCache<NSString, UIImage>()
  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    Rectangle().fill(Color(.tertiarySystemFill))
      .overlay {
        if let beeld { Image(uiImage: beeld).resizable().scaledToFill().transition(.opacity) }
        else { Image(systemName: "storefront").font(.system(size: meeschalend(18, tot: 1.3))).foregroundStyle(.tertiary) }
      }
      .clipped()
      .task(id: p.id) {
        let sleutel = "\(p.breedte),\(p.lengte)" as NSString
        if let b = Self.geheugen.object(forKey: sleutel) { beeld = b; return }
        let c = CLLocationCoordinate2D(latitude: p.breedte, longitude: p.lengte)
        var b: UIImage?
        if let scene = try? await MKLookAroundSceneRequest(coordinate: c).scene {
          let o = MKLookAroundSnapshotter.Options(); o.size = CGSize(width: 200, height: 200)
          b = try? await MKLookAroundSnapshotter(scene: scene, options: o).snapshot.image
        }
        if b == nil {
          let o = MKMapSnapshotter.Options(); o.region = MKCoordinateRegion(center: c, latitudinalMeters: 300, longitudinalMeters: 300); o.size = CGSize(width: 200, height: 200)
          b = try? await MKMapSnapshotter(options: o).start().image
        }
        if let b { Self.geheugen.setObject(b, forKey: sleutel); withAnimation(Beweging.snel) { beeld = b } }
      }
  }
}

/// De kaart bovenaan met een genummerde speld per vestiging (zoals bij Google). Een echte kaart van Apple: in- en uitzoomen
/// met twee vingers en schuiven (7 nov: "die google maps moet je wel kunnen in en uitzoemen"). Tik op een speld: die
/// vestiging klapt open in de lijst.
struct PlekkenKaartje: View {
  let plekken: [OpenPlek]
  var kies: ((String) -> Void)? = nil
  @State private var camera: MapCameraPosition = .automatic

  var body: some View { InKaartTaal { kaartInhoud } }
  @ViewBuilder private var kaartInhoud: some View {
    Map(position: $camera, interactionModes: [.zoom, .pan]) {
      ForEach(Array(plekken.enumerated()), id: \.element.id) { i, p in
        Annotation(p.straat.isEmpty ? p.naam : p.straat, coordinate: CLLocationCoordinate2D(latitude: p.breedte, longitude: p.lengte), anchor: .center) {
          Button { kies?(p.id) } label: {
            Text(plekken.count > 1 ? "\(i + 1)" : "")
              .font(.system(size: meeschalend(12, tot: 1.3), weight: .bold)).foregroundStyle(.white)
              .frame(width: 24, height: 24).background(Circle().fill(Color.red))
              .overlay(Circle().strokeBorder(.white, lineWidth: 2))
              .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
          }
          .buttonStyle(.plain)
        }
        .annotationTitles(.hidden)
      }
    }
    .mapStyle(.standard(pointsOfInterest: .excludingAll))
    .mapControls { MapCompass().mapControlVisibility(.hidden) }
    .onAppear { camera = .region(gebied) }
    .accessibilityLabel(L("Kaart met \(plekken.count) vestigingen", "Map with \(plekken.count) locations", "Karte mit \(plekken.count) Filialen"))
  }

  /// Alle spelden in beeld, met wat ruimte eromheen.
  private var gebied: MKCoordinateRegion {
    let lat = plekken.map(\.breedte), lon = plekken.map(\.lengte)
    let midden = CLLocationCoordinate2D(latitude: (lat.min()! + lat.max()!) / 2, longitude: (lon.min()! + lon.max()!) / 2)
    return MKCoordinateRegion(center: midden, span: MKCoordinateSpan(latitudeDelta: max(0.008, (lat.max()! - lat.min()!) * 1.6), longitudeDelta: max(0.012, (lon.max()! - lon.min()!) * 1.6)))
  }
}
