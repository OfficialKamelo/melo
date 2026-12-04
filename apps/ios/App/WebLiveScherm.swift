// Live meekijken met de browser van Melo op de iPhone (28 nov 2026, Muse-functies stap 11-ios). De maker: "Live meekijken terwijl
// Melo zelf winkelt … kan dit wel?" Ja, met de browser altijd in beeld:
//   - Zolang een webklus loopt staat een blad over het gesprek met precies de browser van Melo (half of heel scherm, nooit weg).
//     Melo doet alleen een stap als dat blad in beeld is (WebLive.inBeeld). Zolang Melo rijdt gaan je tikken niet naar de pagina.
//   - Neem over: jij rijdt zelf in hetzelfde blad en Melo wacht bij zijn volgende stap; Geef terug: Melo gaat verder. Stop taak:
//     de klus houdt op en de browser gaat weg (ook uit het geheugen).
//   - Elke klik die iets verandert (In mijn mandje) vraagt eerst je ja op de kaart; die staat onderaan het blad. Bij de kassa stopt
//     Melo: afrekenen en Betaal doe jij.
//   - In het gesprek een kaart met de site, Open browser, Neem over en Stop taak.
//   - Gaat Melo naar de achtergrond: nog even de korte achtergrondtijd van iOS, dan staat Melo stil en komt er een melding "Melo is
//     gepauzeerd. Open Melo om verder te gaan." Melo zegt nooit dat hij doorging. Terug in Melo: Verder of Stop.
// Eén browser tegelijk; na de klus weg.
import SwiftUI
import UIKit
import WebKit
import UserNotifications

struct WebLiveBlad: View {
  @ObservedObject private var live = WebLive.gedeeld
  var body: some View {
    VStack(spacing: 0) {
      kop
      ZStack {
        if let z = live.zandbak { WebHouder(web: z.web).id(ObjectIdentifier(z)) }
        // Zolang Melo rijdt: kijken, niet tikken (zoals AlleenKijken op de Mac).
        if live.stand == .bezig { Color.clear.contentShape(Rectangle()).onTapGesture {} }
      }
      balk
    }
    .onAppear { live.inBeeld = true }
    .onDisappear { live.inBeeld = false }
    .museWacht()
    .alert(L("Melo stond stil", "Melo paused", "Melo hat pausiert"), isPresented: $live.vraagVerder) {
      Button(L("Verder", "Continue", "Weiter")) { live.verder() }
      Button(L("Stop taak", "Stop task", "Aufgabe stoppen"), role: .destructive) { live.stop() }
    } message: {
      Text(L("Melo deed niets terwijl de app op de achtergrond stond. Verder op deze pagina?", "Melo did nothing while the app was in the background. Continue on this page?", "Melo hat nichts gemacht, während die App im Hintergrund war. Weiter?"))
    }
  }

  private var kop: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(titel).font(.system(size: meeschalend(17), weight: .semibold))
      Text(live.host.isEmpty ? L("Even laden…", "Loading…", "Lädt…") : live.host).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).lineLimit(1)
    }
    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 8)
  }
  private var titel: String {
    switch live.stand {
    case .bezig: L("Melo werkt in de browser", "Melo is working in the browser", "Melo arbeitet im Browser")
    case .overgenomen: L("Jij bent aan de beurt", "Your turn", "Du bist dran")
    case .gepauzeerd: L("Melo staat stil", "Melo is paused", "Melo pausiert")
    case .gestopt: L("Gestopt", "Stopped", "Gestoppt")
    case .uit: L("Afrekenen doe jij", "You do the checkout", "Bezahlen machst du")
    }
  }

  private var balk: some View {
    HStack(spacing: 8) {
      switch live.stand {
      case .bezig:
        knop(L("Neem over", "Take over", "Übernehmen"), hoofd: false) { live.neemOver() }
        knop(L("Stop taak", "Stop task", "Stoppen"), hoofd: true) { live.stop() }
      case .overgenomen:
        knop(L("Geef terug", "Hand back", "Zurückgeben"), hoofd: true) { live.geefTerug() }
        knop(L("Stop taak", "Stop task", "Stoppen"), hoofd: false) { live.stop() }
      case .gepauzeerd:
        knop(L("Verder", "Continue", "Weiter"), hoofd: true) { live.verder() }
        knop(L("Stop taak", "Stop task", "Stoppen"), hoofd: false) { live.stop() }
      case .uit, .gestopt:
        knop(L("Sluit", "Close", "Schließen"), hoofd: true) { live.sluit() }
      }
    }
    .padding(16).background(.bar)
  }
  private func knop(_ t: String, hoofd: Bool, _ doe: @escaping () -> Void) -> some View {
    Button(action: doe) {
      Text(t).font(.system(size: meeschalend(17), weight: .semibold)).foregroundStyle(hoofd ? Color(.systemBackground) : .primary)
        .frame(maxWidth: .infinity, minHeight: 48).background(Capsule().fill(hoofd ? Color.primary : Color(.secondarySystemBackground)))
    }
    .buttonStyle(.plain)
  }
}

/// De WKWebView van de zandbak in het blad (dezelfde, geen kopie).
private struct WebHouder: UIViewRepresentable {
  let web: WKWebView
  func makeUIView(context: Context) -> UIView {
    let v = UIView()
    web.translatesAutoresizingMaskIntoConstraints = false
    v.addSubview(web)
    NSLayoutConstraint.activate([web.leadingAnchor.constraint(equalTo: v.leadingAnchor), web.trailingAnchor.constraint(equalTo: v.trailingAnchor),
                                 web.topAnchor.constraint(equalTo: v.topAnchor), web.bottomAnchor.constraint(equalTo: v.bottomAnchor)])
    return v
  }
  func updateUIView(_ v: UIView, context: Context) {}
  static func dismantleUIView(_ v: UIView, coordinator: ()) { v.subviews.forEach { $0.removeFromSuperview() } }
}

/// De kaart in het gesprek, zolang er een browser is.
struct WebLiveKaart: View {
  @ObservedObject private var live = WebLive.gedeeld
  let open: () -> Void
  var body: some View {
    if live.zandbak != nil {
      VStack(alignment: .leading, spacing: 8) {
        Text(live.stand == .overgenomen ? L("Jij bent aan de beurt in de browser", "You're driving the browser", "Du bist im Browser dran") : L("Melo werkt in de browser", "Melo is working in the browser", "Melo arbeitet im Browser"))
          .font(.system(size: meeschalend(15), weight: .semibold))
        Text(live.host).font(.system(size: meeschalend(13))).foregroundStyle(.secondary).lineLimit(1)
        HStack(spacing: 16) {
          Button(L("Open browser", "Open browser", "Browser öffnen"), action: open)
          if live.stand == .bezig { Button(L("Neem over", "Take over", "Übernehmen")) { live.neemOver(); open() } }
          Spacer()
          Button(L("Stop taak", "Stop task", "Stoppen"), role: .destructive) { live.stop() }
        }
        .font(.system(size: meeschalend(15), weight: .semibold))
      }
      .padding(16).frame(maxWidth: .infinity, alignment: .leading)
      .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
      .padding(.horizontal, 16).padding(.bottom, 8)
    }
  }
}

/// Naar de achtergrond: nog even de korte tijd die iOS geeft, dan pauze en een melding. Terug: jij kiest Verder of Stop.
@MainActor final class WebLiveAchtergrond {
  static let gedeeld = WebLiveAchtergrond()
  private var taak: UIBackgroundTaskIdentifier = .invalid
  private var klok: Task<Void, Never>?
  /// Hoe lang Melo op de achtergrond nog mag afmaken waar hij mee bezig was (iOS geeft rond de 30 seconden).
  static let uitloop: Double = 20

  func start() {
    let nc = NotificationCenter.default
    nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { self.weg() } }
    nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { self.terug() } }
  }

  private func weg() {
    let live = WebLive.gedeeld
    guard live.stand == .bezig || live.stand == .overgenomen else { return }
    taak = UIApplication.shared.beginBackgroundTask(withName: "melo-browser") { [weak self] in MainActor.assumeIsolated { self?.pauze() } }
    klok = Task { [weak self] in
      try? await Task.sleep(for: .seconds(Self.uitloop))
      guard !Task.isCancelled else { return }
      self?.pauze()
    }
  }

  private func pauze() {
    klok?.cancel(); klok = nil
    let live = WebLive.gedeeld
    if live.stand == .bezig || live.stand == .overgenomen {
      live.pauzeer()
      let c = UNMutableNotificationContent()
      c.title = L("Melo is gepauzeerd", "Melo is paused", "Melo pausiert")
      c.body = L("Open Melo om verder te gaan.", "Open Melo to continue.", "Öffne Melo, um weiterzumachen.")
      c.threadIdentifier = "melo-browser"
      if !Droog.aan { UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "melo-browser-pauze", content: c, trigger: nil)) }   // proef: geen melding
    }
    if taak != .invalid { UIApplication.shared.endBackgroundTask(taak); taak = .invalid }
  }

  private func terug() {
    klok?.cancel(); klok = nil
    if taak != .invalid { UIApplication.shared.endBackgroundTask(taak); taak = .invalid }
    UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["melo-browser-pauze"])
    WebLive.gedeeld.terug()
  }
}

extension Webklusjes {
  /// Bij het starten van de app: de teksten in de taal van de app, de kaart voor In mijn mandje.
  static func start() {
    map = Opslag.lijsten
    // De kluis (stap 12-ios) en de kaart voor "Bewaar deze login?" en "Inloggen met de kluis?".
    Inloggen.gedeeld.kluis = Inlogkluis.gedeeld
    Inloggen.vraagJa = { zin, waar in await Goedkeuring.gedeeld.vraag(.init(soort: .wijzig, waar: waar, wat: zin)) }
    WebTekst.vertaal = { L($0, $1, $2) }
    Winkelhulp.vraagJa = { waar, wat, ja, h in
      var v = Goedkeuring.Verzoek(soort: .wijzig, waar: waar, wat: wat, handeling: h)
      v.jaTekst = ja
      return await Goedkeuring.gedeeld.vraagMetTik(v)
    }
  }

}

extension Inlogkluis {
  /// De kluis van de app: Application Support/Melo/kluis (versleuteld, .completeFileProtection, niet in de back-up); geheimen in
  /// de Sleutelhanger van alleen deze iPhone.
  static let gedeeld: Inlogkluis = {
    let map = URL.applicationSupportDirectory.appending(path: "Melo/kluis", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: map, withIntermediateDirectories: true)
    Opslag.geenBackup(map)
    return Inlogkluis(map: map, opslag: KluisSleutelhanger())
  }()
}

/// Melo doet › Kluis (stap 12-ios): je logins (naam, site, gebruikersnaam; nooit het wachtwoord), per login "zonder vragen" en
/// wissen. Een login komt erin na jouw eigen inloggen in de browser van Melo, op jouw ja.
struct KluisBlad: View {
  @State private var logins = Inlogkluis.gedeeld.logins
  var body: some View {
    List {
      if logins.isEmpty {
        Text(L("Nog geen logins. Zeg \"log in op\" en een site; na je eigen inloggen vraagt Melo of hij de login mag bewaren.",
               "No logins yet. Say \"sign in to\" and a site; after you sign in, Melo asks whether to save the login.", "Noch keine Logins."))
          .foregroundStyle(.secondary)
      }
      ForEach(logins) { l in
        VStack(alignment: .leading, spacing: 4) {
          Text(l.naam.isEmpty ? l.site : l.naam).font(.system(size: meeschalend(17), weight: .semibold))
          Text(l.host + " · " + l.gebruiker).font(.system(size: meeschalend(13))).foregroundStyle(.secondary)
          Toggle(L("Inloggen zonder kaart (Face ID blijft)", "Sign in without card (Face ID stays)", "Ohne Karte anmelden (Face ID bleibt)"),
                 isOn: Binding(get: { l.zonderVragen }, set: { Inlogkluis.gedeeld.zetZonderVragen(l.id, $0); logins = Inlogkluis.gedeeld.logins }))
            .font(.system(size: meeschalend(15)))
        }
        .swipeActions { Button(L("Wis", "Delete", "Löschen"), role: .destructive) { Inlogkluis.gedeeld.wis(l.id); logins = Inlogkluis.gedeeld.logins } }
      }
      Section { } footer: {
        Text(L("Wachtwoorden staan in de Sleutelhanger van deze iPhone, niet in iCloud. Melo vult ze pas in na Face ID, en zijn AI ziet ze nooit. Banken, PayPal en DigiD komen er niet in.",
               "Passwords are in this iPhone's keychain, not in iCloud. Melo fills them in only after Face ID, and its AI never sees them. Banks, PayPal and DigiD are never stored.",
               "Passwörter im Schlüsselbund dieses iPhone, nicht in iCloud. Erst nach Face ID."))
      }
    }
    .navigationTitle(L("Kluis", "Vault", "Tresor")).navigationBarTitleDisplayMode(.inline)
  }
}
