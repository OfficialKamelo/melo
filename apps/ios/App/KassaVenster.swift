// De kassa in Melo (28 nov 2026, kaart-betalen-ios; regels in Gedeeld/Kaartbetalen.swift). Een zichtbaar venster met de site
// van de winkel die jij noemde ("reken af op bol.com"). Jij zet je mandje klaar en gaat naar de kassa; daar tik je op Betaal met
// Melo. Dan de betaalkaart (BetaalKaart.swift), jouw ja en Face ID, en vult Melo je kaart in zonder CVC. Op Betaal druk jij.
// Melo kijkt mee tot de winkel een bestelnummer laat zien.
// Het venster bewaart niets na het sluiten (niet-blijvende opslag) en stuurt niets naar Melo's servers. Alleen met de schakelaar
// je kaart in Melo staat (Melo doet › Je kaart).
import SwiftUI
import WebKit

/// Een kassa om te openen (sheet(item:)).
struct KassaOpen: Identifiable, Equatable { let url: URL; var id: String { url.absoluteString } }

@MainActor final class KassaStand: ObservableObject {
  let start: URL
  /// Het domein waar je begon (C): de winkel van deze klus. Daar en alleen daar vult Melo iets in.
  let winkel: String
  weak var web: WKWebView?
  @Published var regel: String?
  @Published var bezig = false
  @Published var kassa = false
  var dicht = false
  /// De toets zet hier zijn eigen schema (melotoets).
  var toetsSchema: String?
  /// Hoe lang Melo meekijkt tot de winkel (en je bank) bevestigt: vijf minuten (SCA).
  var kijkTot: Double = 5 * 60

  init(start: URL) { self.start = start; winkel = start.host(percentEncoded: false)?.lowercased() ?? "" }

  /// De pagina zoals Melo hem ziet, uit Melo's eigen JS-wereld, alleen het hoofdframe.
  func lees() async -> KassaPagina? {
    guard let web else { return nil }
    let js = Kassascript.lees
    guard let d = try? await web.callAsyncJavaScript(js, arguments: [:], in: nil, contentWorld: .defaultClient) as? [String: Any] else { return nil }
    return KassaPagina(url: web.url, tekst: d["tekst"] as? String ?? "", knoppen: d["knoppen"] as? [String] ?? [], aangevinkt: d["aangevinkt"] as? [String] ?? [],
                       labels: d["labels"] as? [String] ?? [], verborgenKaartveld: d["verborgen"] as? Bool ?? true, hoofdframe: d["hoofd"] as? Bool ?? false,
                       verborgenTekst: Buitenschoon.uitHTMLMetVerborgen(d["html"] as? String ?? "").verborgen)
  }

  /// Vult de kaart in. Alleen hoofdframe, alleen zichtbare velden met autocomplete cc-*, nooit de CVC. De waarden gaan als argument
  /// mee in Melo's eigen JS-wereld en komen niet terug. Geeft "ok" of een korte reden (zonder kaartgegevens).
  func vulIn(_ k: KaartGegevens, domein: String) async -> String {
    guard let web else { return "?" }
    let js = Kassascript.invul
    let jaar4 = k.jaar < 100 ? 2000 + k.jaar : k.jaar
    let args: [String: Any] = ["nummer": k.nummer.filter(\.isNumber), "maand": String(format: "%02d", k.maand),
                               "jaar2": String(format: "%02d", jaar4 % 100), "jaar4": String(jaar4), "naam": k.naam, "toets": toetsSchema ?? "https",
                               "domein": domein.lowercased()]
    return (try? await web.callAsyncJavaScript(js, arguments: args, in: nil, contentWorld: .defaultClient) as? String) ?? "?"
  }

  func schermafbeelding() async -> Data? {
    guard let web, let b = try? await web.takeSnapshot(configuration: nil) else { return nil }
    return b.pngData()
  }

  /// Na elke pagina: staat er een kassa (een betaalknop en een totaal)? Dan de knop Betaal met Melo.
  func kijk() async {
    guard !bezig, let p = await lees() else { return }
    kassa = Kaartregels.heeftBetaalKnop(p) && Kaartregels.totaalOpScherm(p.tekst) != nil
  }

  /// De betaling, stap voor stap. Elke stap kan stoppen; "Betaald" alleen na een bestelnummer van de winkel.
  func betaal() async {
    bezig = true; defer { bezig = false }
    regel = await stappen()
  }

  private func stappen() async -> String {
    let label = Betaalkaart.label()
    guard let p = await lees() else { return Kaartregels.onbekend }
    if let w = Kaartregels.waarom(nietOp: p.url, winkel: winkel, paginaTekst: p.tekst, toetsSchema: toetsSchema) { return w }
    let opScherm = Kaartregels.totaalOpScherm(p.tekst)
    if let w = Kaartregels.controle(opScherm: opScherm) { return w }
    guard let totaal = opScherm, Kaartregels.heeftBetaalKnop(p) else { return L("Dit is nog niet de kassa.", "This isn't the checkout yet.", "Das ist noch nicht die Kasse.") }
    // Het domein bij jouw tik ligt hier vast; niets kan het daarna veranderen (C).
    let domein = p.url?.host(percentEncoded: false)?.lowercased() ?? winkel
    let methodes = Betaalmethode.opKassa(p.tekst, labels: p.labels + p.knoppen, kaart: label != nil)
    guard !methodes.isEmpty else { return L("Ik zie geen betaalwijze die Melo kent. Afrekenen doe jij.", "I don't see a payment method Melo knows. You do the checkout.", "Keine bekannte Zahlungsart.") }
    // Je kaart invullen (B28: betalen zelf doet Melo nooit). De handeling gaat als uitgaand langs de uitgang: het domein van je
    // tik, het bedrag en de beurt. De kaart zelf staat er nooit in, alleen de laatste vier.
    let h = Handeling(soort: .kaartInvullen, dienst: "kaart", doelen: [domein], aan: [domein], actie: "kaartInvullen", account: domein,
                      inhoud: Poort.afdruk("\(totaal)|\(label?.laatste4 ?? "")"),
                      uitgaand: "Kaart •••• \(label?.laatste4 ?? "") · \(Centen.tekst(totaal)) · \(domein)")
    if case .nee(let z) = Poort.vooraf(h) { return z }
    if case .nee(let z) = Uitgang.betaal(.init(domein: domein, totaal: totaal, pagina: p.tekst, verborgen: p.verborgenTekst)) { return z }
    let v = BetaalVoorstel(winkel: Kaartregels.site(domein), domein: domein, totaal: totaal, kaart: label?.tekst ?? "",
                           schermafbeelding: await schermafbeelding(), handeling: h, methodes: methodes, extras: Kaartregels.extras(p))
    guard let keuze = await BetaalVraag.gedeeld.vraag(v) else {
      GoedkeuringLog.gedeeld.voeg(Beslissing(op: Date(), kop: v.betaalKnop, waar: domein, wat: L("Betaling", "Payment", "Zahlung"), uitkomst: .geweigerd))
      return L("Goed, ik betaal niet.", "OK, I won't pay.", "Gut, ich bezahle nicht.")
    }
    let (methode, t) = keuze
    GoedkeuringLog.gedeeld.voeg(Beslissing(op: Date(), kop: v.betaalKnop, waar: domein, wat: methode.naam + (methode == .kaart ? " " + (label?.tekst ?? "") : ""), uitkomst: .toegestaan))
    func gelijk() async -> String? {
      guard let p2 = await lees() else { return Kaartregels.veranderd }
      if let w = Kaartregels.nogGelijk(p2, domein: domein, totaal: totaal, extras: v.extras, toetsSchema: toetsSchema) { return w }
      // Ook hier de uitgang, met het bedrag op de kaart naast dat op de kassa en de verborgen tekst van nu.
      if case .nee(let z) = Uitgang.betaal(.init(domein: domein, totaal: Kaartregels.totaalOpScherm(p2.tekst), opKaart: totaal, pagina: p2.tekst, verborgen: p2.verborgenTekst)) { return z }
      return nil
    }
    if methode == .kaart {
      if let w = await gelijk() { return w }
      switch Poort.mag(h, t) {
      case .nee(let z): return z
      case .nep: return L("Proef: ik deed alsof en vulde niets in.", "Test: I pretended and filled nothing in.", "Probe: nichts eingetragen.")
      case .ja: break
      }
      guard let kaart = await Betaalkaart.haal(reden: L("Melo vult je kaart in voor \(Centen.tekst(totaal)) bij \(v.winkel)", "Melo fills in your card for \(Centen.tekst(totaal)) at \(v.winkel)", "Melo trägt deine Karte ein")) else {
        return L("Zonder Face ID vul ik je kaart niet in.", "Without Face ID I won't fill in your card.", "Ohne Face ID trage ich die Karte nicht ein.")
      }
      // Vlak voor het invullen nog één keer (A): de pagina kan veranderd zijn terwijl Face ID liep.
      if let w = await gelijk() { return w }
      guard !dicht else { return Kaartregels.nietBetaald }
      let r = await vulIn(kaart, domein: domein)
      guard r == "ok" else {
        if r == "verborgen veld" { return L("Deze kassa heeft verborgen kaartvelden. Ik vul niets in.", "This checkout has hidden card fields. I won't fill anything in.", "Versteckte Kartenfelder.") }
        if r == "ander domein" || r == "geen https" { return L("Deze pagina is niet de kassa van \(domein). Ik vul niets in.", "This page isn't \(domein)'s checkout. I won't fill anything in.", "Nicht die Kasse von \(domein).") }
        return L("Ik kon je kaart niet veilig invullen op deze kassa (de velden staan in een apart venster van de betaaldienst). Afrekenen doe jij.",
                 "I couldn't safely fill in your card on this checkout. You do the checkout.", "Ich konnte die Karte nicht sicher eintragen.")
      }
      regel = Kaartregels.drukZelf
    } else {
      // Apple Pay, iDEAL, Wero, Bancontact, Klarna: Melo vult niets in en logt nergens in; jij kiest en bevestigt.
      if let w = await gelijk() { return w }
      regel = methode.uitleg
    }
    // Meekijken: de bevestiging van de winkel, of na vijf minuten niets.
    let eind = Date().addingTimeInterval(kijkTot)
    var bankGezien = false
    while Date() < eind {
      if dicht { return L("Gesloten. Of je betaalde, zie je in je mail.", "Closed. Check your mail to see whether you paid.", "Geschlossen.") }
      if let p4 = await lees() {
        if let nr = Kaartregels.bestelnummer(p4.tekst) {
          return L("Betaald: \(Centen.tekst(totaal)) bij \(v.winkel). Bestelnummer \(nr). \(BetaalVoorstel.prijsInclBtw) \(BetaalVoorstel.nietTerug)",
                   "Paid: \(Centen.tekst(totaal)) at \(v.winkel). Order number \(nr). \(BetaalVoorstel.prijsInclBtw) \(BetaalVoorstel.nietTerug)", "Bezahlt. Bestellnummer \(nr).")
        }
        // 3D Secure: jij bevestigt in je bank-app; Melo leest geen sms en vult geen code in.
        if !bankGezien, Kaartregels.bankVraagt(p4.tekst) { bankGezien = true; regel = Kaartregels.bevestigBank }
      }
      try? await Task.sleep(for: .seconds(1))
    }
    return Kaartregels.nietBetaald
  }
}

struct KassaVenster: View {
  @StateObject private var stand: KassaStand
  @ObservedObject private var vraag = BetaalVraag.gedeeld
  @Environment(\.dismiss) private var dicht
  init(start: URL) { _stand = StateObject(wrappedValue: KassaStand(start: start)) }

  var body: some View {
    NavigationStack {
      VStack(spacing: 0) {
        KassaWeergave(stand: stand)
        balk
      }
      .navigationTitle(stand.winkel)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("Sluit", "Close", "Schließen")) { dicht() } } }
    }
    .sheet(item: Binding(get: { vraag.voorstel.map(BetaalVraag.Open.init) }, set: { if $0 == nil, vraag.voorstel != nil { vraag.antwoord(false) } })) { _ in
      BetaalKaart().presentationDetents([.large]).interactiveDismissDisabled()
    }
    .onDisappear { stand.dicht = true; if vraag.voorstel != nil { vraag.antwoord(false) } }
  }

  /// Onderaan: wat jij doet, wat Melo deed, en Betaal met Melo zodra dit de kassa is.
  private var balk: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(stand.regel ?? L("Zet je mandje klaar en ga naar de kassa. Melo drukt nooit zelf op Betaal.", "Fill your basket and go to checkout. Melo never presses Pay itself.", "Füll deinen Warenkorb und geh zur Kasse. Melo drückt nie selbst auf Bezahlen."))
        .font(.system(size: meeschalend(15))).foregroundStyle(stand.regel == nil ? .secondary : .primary).fixedSize(horizontal: false, vertical: true)
      if stand.kassa, !stand.bezig {
        Button { Task { await stand.betaal() } } label: {
          Text(L("Betaal met Melo", "Pay with Melo", "Mit Melo bezahlen")).font(.system(size: meeschalend(17), weight: .semibold))
            .foregroundStyle(Color(.systemBackground)).frame(maxWidth: .infinity, minHeight: 48).background(Capsule().fill(Color.primary))
        }
        .buttonStyle(.plain)
      } else if stand.bezig {
        ProgressView().frame(maxWidth: .infinity)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(16)
    .background(.bar)
  }
}

/// De site zelf: WKWebView zonder blijvende opslag. Het hoofdvenster blijft op https.
private struct KassaWeergave: UIViewRepresentable {
  let stand: KassaStand
  func makeCoordinator() -> Regelaar { Regelaar(stand) }
  func makeUIView(context: Context) -> WKWebView {
    let c = WKWebViewConfiguration()
    c.websiteDataStore = .nonPersistent()
    let w = WKWebView(frame: .zero, configuration: c)
    w.navigationDelegate = context.coordinator
    w.uiDelegate = context.coordinator
    w.allowsBackForwardNavigationGestures = true
    stand.web = w
    w.load(URLRequest(url: stand.start))
    return w
  }
  func updateUIView(_ w: WKWebView, context: Context) {}

  final class Regelaar: NSObject, WKNavigationDelegate, WKUIDelegate {
    let stand: KassaStand
    init(_ s: KassaStand) { stand = s }
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy {
      guard let u = a.request.url, let s = u.scheme?.lowercased() else { return .cancel }
      // Jij bladert: https mag (ook de betaalpagina van je bank). Invullen doet Melo alleen op het domein van je tik.
      return s == "https" || s == "about" || s == "blob" || s == stand.toetsSchema ? .allow : .cancel
    }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) { Task { @MainActor in await stand.kijk() } }
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
      if let u = a.request.url, u.scheme == "https" { w.load(URLRequest(url: u)) }
      return nil
    }
  }
}
