// Reserveren op de eigen site van het restaurant, in Melo (17 nov 2026, de maker koos A). Een venster over de chat met de site
// van het restaurant (uit Kaarten van Apple). Melo vult alleen datum, tijd en personen in (Reserveerinvul, Gedeeld/
// Reserveersite.swift); naam, telefoon en de knop Bevestig doe jij. Melo leest daarna de pagina (Reserveerbewijs) en zegt pas
// "Gereserveerd" bij een bevestiging van het restaurant. Een aanvraag die het restaurant later bevestigt, heet een aanvraag.
// Het venster:
//   - blijft op de site van het restaurant en bekende reserveringssystemen (Reserveerdomein); een andere link gaat niet open;
//   - bewaart niets: geen cookies of inlog na het sluiten (niet-blijvende opslag);
//   - stuurt niets naar Melo's servers: de tekst van de pagina blijft op je iPhone.
// De uitkomst gaat in het taakjournaal (Taakjournaal), zodat de kaart hem na een herstart nog toont.
import SwiftUI
import WebKit

/// Wat er op de site gebeurde, voor de kaart.
struct SiteUitkomst: Equatable, Sendable {
  var stand: Reserveerbewijs.Stand
  var referentie: String?
}

/// Het journaal van reserveringen op een site: één taak per restaurant, dag, tijd en aantal.
@MainActor enum SiteReservering {
  static let journaal: Taakjournaal? = try? Taakjournaal()

  static func taakID(_ k: ReisKaartGegevens) -> String {
    "site|" + [k.plek, k.vertrek.map { String(Int($0.timeIntervalSince1970)) } ?? "", k.tijd ?? "", String(k.personen)].joined(separator: "|")
  }

  /// Wat het journaal over deze kaart weet (na een herstart).
  static func uitkomst(_ k: ReisKaartGegevens) -> SiteUitkomst? {
    guard let t = try? journaal?.lees(taakID(k)) else { return nil }
    switch t.toestand {
    case .bevestigd: return SiteUitkomst(stand: .bevestigd, referentie: t.extern == "-" ? nil : t.extern)
    case .uitkomst_onbekend: return SiteUitkomst(stand: t.reden == "aanvraag" ? .aanvraag : .niets, referentie: nil)
    default: return nil
    }
  }

  /// Het venster gaat open: de taak staat in het journaal als bezig (één taak per kaart; een bevestigde blijft bevestigd).
  static func begin(_ k: ReisKaartGegevens, site: URL) {
    guard let j = journaal else { return }
    let id = taakID(k)
    if let t = try? j.lees(id), t.toestand == .bevestigd { return }
    let v = Actievoorstel(taakID: id, soort: .tafel, versie: 1, uitvoerder: "iphone",
                          velden: ["route": "site", "site": site.host ?? "", "restaurant": k.titel, "plek": k.plek,
                                   "datum": k.vertrek.map { Reizen.iso($0) } ?? "", "tijd": k.tijd ?? "", "personen": String(k.personen)],
                          knop: L("Reserveer in Melo", "Book in Melo", "In Melo reservieren"), gemaakt: Date(), geldig: 3600)
    // Een eerdere poging zonder bevestiging: opnieuw beginnen mag (jij doet de laatste stap zelf, er is geen dubbele boeking
    // door Melo mogelijk).
    if let t = try? j.lees(id), t.toestand == .uitkomst_onbekend { _ = try? j.naar(id, .mislukt, reden: "opnieuw geopend") }
    _ = try? j.zet(v)
    _ = try? j.begin(id, afdruk: v.afdruk, sleutel: id)
  }

  /// Het venster gaat dicht: bevestigd met (of zonder) referentie, of uitkomst onbekend.
  static func einde(_ k: ReisKaartGegevens, _ u: SiteUitkomst?) {
    guard let j = journaal else { return }
    let id = taakID(k)
    if u?.stand == .bevestigd { _ = try? j.naar(id, .bevestigd, extern: u?.referentie ?? "-", reden: "bevestigingspagina") }
    else { _ = try? j.naar(id, .uitkomst_onbekend, reden: u?.stand == .aanvraag ? "aanvraag" : "geen bevestiging gezien") }
  }
}

struct ReserveerSite: View {
  let site: URL
  let k: ReisKaartGegevens
  let klaar: (SiteUitkomst?) -> Void
  @Environment(\.dismiss) private var dicht
  @State private var ingevuld: [String: Bool] = [:]
  @State private var uitkomst: SiteUitkomst?

  var body: some View {
    NavigationStack {
      VStack(spacing: 0) {
        SiteWeergave(site: site, script: Reserveerinvul.script(datum: k.vertrek, tijd: k.tijd, personen: k.personen),
                     ingevuld: { ingevuld = $0 }, tekst: { t, eerste in
                       let u = Reserveerbewijs.lees(t, begin: eerste)
                       // Alleen omhoog: een bevestiging gaat niet weg als de site daarna een andere pagina laat zien.
                       if u.stand == .bevestigd || (u.stand == .aanvraag && uitkomst?.stand != .bevestigd) {
                         uitkomst = SiteUitkomst(stand: u.stand, referentie: u.referentie ?? uitkomst?.referentie)
                       }
                     })
        balk
      }
      .navigationTitle(site.host ?? k.titel)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(L("Sluit", "Close", "Schließen")) { klaar(uitkomst); dicht() }
        }
      }
    }
    .interactiveDismissDisabled(false)
    .onDisappear { klaar(uitkomst) }
  }

  /// Onderaan: wat Melo invulde, wat jij nog doet, en de uitkomst zodra de site hem toont.
  private var balk: some View {
    VStack(alignment: .leading, spacing: 4) {
      if let u = uitkomst, u.stand == .bevestigd {
        Label(L("Bevestigd door het restaurant", "Confirmed by the restaurant", "Vom Restaurant bestätigt"), systemImage: "checkmark.circle.fill")
          .font(.subheadline.weight(.semibold)).foregroundStyle(.green)
        if let r = u.referentie { Text(L("Referentie \(r)", "Reference \(r)", "Referenz \(r)")).font(.caption).foregroundStyle(.secondary) }
      } else if uitkomst?.stand == .aanvraag {
        Label(L("Aanvraag verstuurd. Het restaurant bevestigt nog.", "Request sent. The restaurant still has to confirm.", "Anfrage gesendet. Das Restaurant bestätigt noch."), systemImage: "clock")
          .font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
      } else {
        Text(L("Melo vult in: ", "Melo fills in: ", "Melo füllt aus: ") + wens).font(.subheadline.weight(.semibold))
        Text(L("Controleer het en tik op hun site zelf op Bevestig. Naam en telefoon vul je zelf in.",
               "Check it and tap Confirm on their site yourself. You fill in your name and phone.",
               "Prüfe es und tippe selbst auf ihrer Seite auf Bestätigen. Name und Telefon füllst du selbst aus."))
          .font(.caption).foregroundStyle(.secondary)
        if !ingevuld.isEmpty, !(ingevuld.values.allSatisfy { $0 }) {
          Text(L("Niet alles lukte: kies \(nogKiezen) zelf op de site.", "Not everything worked: pick \(nogKiezen) yourself on the site.", "Nicht alles klappte: wähle \(nogKiezen) selbst auf der Seite."))
            .font(.caption).foregroundStyle(.orange)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 16).padding(.vertical, 10)
    .background(.bar)
  }

  private var wens: String {
    [k.vertrek.map(ReisKaart.dag), k.tijd, L("\(k.personen) personen", "\(k.personen) people", "\(k.personen) Personen")].compactMap { $0 }.joined(separator: " · ")
  }
  private var nogKiezen: String {
    [ingevuld["datum"] == false && k.vertrek != nil ? L("de dag", "the day", "den Tag") : nil,
     ingevuld["tijd"] == false && k.tijd != nil ? L("de tijd", "the time", "die Uhrzeit") : nil,
     ingevuld["personen"] == false ? L("het aantal personen", "the number of people", "die Personenzahl") : nil].compactMap { $0 }.joined(separator: ", ")
  }
}

/// De site zelf: WKWebView zonder blijvende opslag, met het invulscript in elk frame.
private struct SiteWeergave: UIViewRepresentable {
  let site: URL
  let script: String
  let ingevuld: ([String: Bool]) -> Void
  /// De tekst van de pagina, en de tekst toen hij net openging.
  let tekst: (String, String?) -> Void

  func makeCoordinator() -> Regelaar { Regelaar(self) }

  func makeUIView(context: Context) -> WKWebView {
    let c = WKWebViewConfiguration()
    c.websiteDataStore = .nonPersistent()
    c.userContentController.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: false))
    c.userContentController.add(context.coordinator, name: "melo")
    let w = WKWebView(frame: .zero, configuration: c)
    w.navigationDelegate = context.coordinator
    w.uiDelegate = context.coordinator
    w.allowsBackForwardNavigationGestures = true
    w.load(URLRequest(url: site))
    return w
  }
  func updateUIView(_ w: WKWebView, context: Context) {}
  static func dismantleUIView(_ w: WKWebView, coordinator: Regelaar) {
    w.configuration.userContentController.removeScriptMessageHandler(forName: "melo")
  }

  final class Regelaar: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
    let ouder: SiteWeergave
    private var eerste: String?
    init(_ o: SiteWeergave) { ouder = o }

    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
      guard let d = m.body as? [String: Any], let soort = d["soort"] as? String else { return }
      if soort == "ingevuld" {
        ouder.ingevuld(["datum": d["datum"] as? Bool ?? false, "tijd": d["tijd"] as? Bool ?? false, "personen": d["personen"] as? Bool ?? false])
      } else if soort == "tekst", let t = d["tekst"] as? String {
        // De eerste tekst van het hoofdvenster is de beginpagina: die telt nooit als bevestiging.
        if eerste == nil, m.frameInfo.isMainFrame { eerste = t; return }
        ouder.tekst(t, eerste)
      }
    }

    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy {
      guard let u = a.request.url else { return .cancel }
      // Een iframe (het reserveringssysteem) mag laden; het hoofdvenster blijft op de site en bekende systemen.
      if a.targetFrame?.isMainFrame == false { return u.scheme == "https" || u.scheme == "about" ? .allow : .cancel }
      if u.scheme == "tel" || u.scheme == "mailto" { await UIApplication.shared.open(u); return .cancel }
      return Reserveerdomein.mag(u, start: ouder.site) ? .allow : .cancel
    }

    /// Een link die een nieuw venster wil (target=_blank): in hetzelfde venster, als hij mag.
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
      if let u = a.request.url, Reserveerdomein.mag(u, start: ouder.site) { w.load(URLRequest(url: u)) }
      return nil
    }
  }
}
