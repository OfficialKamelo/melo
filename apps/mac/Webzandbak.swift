// De onzichtbare browser van Melo (15 nov 2026, proef webklusjes). Een WKWebView (WebKit, de motor van Safari) zonder venster:
//   - eigen opslag: anoniem (niets blijft bewaard) of één vast profiel per website waar jij zelf in logde
//     (WKWebsiteDataStore(forIdentifier:)). Deelt niets met Safari, kan niet bij je bestanden.
//   - alleen het openbare internet over https (Webgrens), ook voor plaatjes en scripts (WKContentRuleList).
//   - geen pop-ups, geen geluid, geen camera of microfoon, geen nieuwe vensters.
//   - de pagina komt terug als lijst met labels (@e1, @e2 …): Webpagina. Klikken gebeurt alleen op zo'n label en alleen na de
//     Webkeurder (Webklusjes.swift doet dat).
//   - inloggen doe jij zelf, in een venster dat Melo alleen op jouw vraag laat zien (toonOmInTeLoggen). Melo ziet je wachtwoord niet.
// De proef zelf (toets-web.swift) draait dit zonder venster en zonder scherm.
import Foundation
import WebKit
import AppKit

@MainActor final class Webzandbak: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
  enum Fout: Error, Equatable { case nietToegestaan(String), tijdOp, laadFout(String), geenPagina, geenElement(String), geenPdf, gestopt }

  let web: WKWebView
  /// Alleen in de toets: pagina's uit de toets zelf onder dit schema.
  let toetsSchema: String?
  private var klaar: CheckedContinuation<Void, Error>?
  private var downloads: [ObjectIdentifier: (URL, CheckedContinuation<URL, Error>)] = [:]
  private var downloadMap: URL
  /// Wat er tijdens een klik gedownload werd (een knop "Download"), voor de factuurhaler.
  private(set) var laatsteDownloads: [URL] = []

  /// - profiel: nil = anoniem; anders het vaste profiel van één website (Websessies).
  init(profiel: UUID?, toets: (schema: String, handler: WKURLSchemeHandler)? = nil) {
    let c = WKWebViewConfiguration()
    c.websiteDataStore = profiel.map { WKWebsiteDataStore(forIdentifier: $0) } ?? .nonPersistent()
    c.preferences.javaScriptCanOpenWindowsAutomatically = false
    c.mediaTypesRequiringUserActionForPlayback = .all
    c.allowsAirPlayForMediaPlayback = false
    c.preferences.isElementFullscreenEnabled = false
    c.applicationNameForUserAgent = "Version/26.0 Safari/605.1.15"
    if let t = toets { c.setURLSchemeHandler(t.handler, forURLScheme: t.schema) }
    web = WKWebView(frame: NSRect(x: 0, y: 0, width: 1440, height: 900), configuration: c)
    toetsSchema = toets?.schema
    downloadMap = FileManager.default.temporaryDirectory.appending(path: "melo-web-\(UUID().uuidString)", directoryHint: .isDirectory)
    super.init()
    WebLive.gedeeld.zandbak = self   // de browser van nu, voor Open browser (28 nov, Muse stap 11)
    web.navigationDelegate = self
    web.uiDelegate = self
    web.isInspectable = false
  }

  /// De blokkeerregels één keer klaarzetten (asynchroon in WebKit).
  /// Zonder deze regels opent de browser niets (review 15 nov: niet "open" falen).
  private(set) var regelsAan = false
  func zetRegels() async {
    guard let lijst = try? await WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "melo-webgrens",
                                                                                          encodedContentRuleList: Webgrens.blokkeerRegels) else {
      print("[web] blokkeerregels niet geladen: de browser blijft dicht"); return
    }
    web.configuration.userContentController.add(lijst)
    regelsAan = true
  }

  /// Mag deze browser bestanden binnenhalen? Alleen de factuurhaler zet dit aan; een prijs bekijken downloadt nooit iets.
  var magDownloaden = false
  static let maxDownload = 20 * 1024 * 1024
  /// Wanneer Melo zelf voor het laatst klikte: alleen vlak daarna mag een pagina een nieuw venster (target=_blank) openen.
  var klikMoment = Date.distantPast

  // MARK: openen en lezen

  func open(_ url: URL, wacht: TimeInterval = 30) async throws {
    try await WebLive.gedeeld.stap()
    guard Webgrens.magOpenen(url, toetsSchema: toetsSchema) else { throw Fout.nietToegestaan(url.host() ?? "?") }
    guard regelsAan else { throw Fout.nietToegestaan("blokkeerregels") }
    var r = URLRequest(url: url); r.timeoutInterval = wacht
    try await laad(wacht) { self.web.load(r) }
  }

  func openHTML(_ html: String, adres: URL) async throws {
    try await laad(15) { self.web.loadHTMLString(html, baseURL: adres) }
  }

  private func laad(_ wacht: TimeInterval, _ start: @escaping () -> Void) async throws {
    klaar?.resume(throwing: CancellationError()); klaar = nil
    try await withThrowingTaskGroup(of: Void.self) { g in
      g.addTask { @MainActor in try await withCheckedThrowingContinuation { c in self.klaar = c; start() } }
      g.addTask { try await Task.sleep(for: .seconds(wacht)); throw Fout.tijdOp }
      defer { g.cancelAll() }
      do { try await g.next() } catch {
        if (error as? Fout) == .tijdOp { web.stopLoading(); klaar?.resume(throwing: Fout.tijdOp); klaar = nil }
        throw error
      }
    }
    // Pagina's die zichzelf met JavaScript opbouwen: even rust.
    try? await Task.sleep(for: .milliseconds(900))
  }

  /// De pagina als lijst. Draait in Melo's eigen JavaScript-wereld (.defaultClient): de pagina kan onze code niet aanpassen.
  func lees() async throws -> Webpagina {
    guard let s = try await web.evaluateJavaScript(Self.lijstJS, in: nil, contentWorld: .defaultClient) as? String,
          let p = Webpagina.uit(json: s) else { throw Fout.geenPagina }
    return p
  }

  /// Een bestand ophalen zoals de pagina het zelf zou doen (met de cookies van dit profiel), tot 20 MB. Nil als dat niet mag of
  /// lukt (een ander domein zonder toestemming, CORS): dan download(_:).
  func haal(_ url: URL) async -> Data? {
    guard magDownloaden, Webgrens.magOpenen(url, toetsSchema: toetsSchema) else { return nil }
    let js = """
    const r = await fetch(adres, {credentials: 'include'});
    if (!r.ok) return null;
    const b = new Uint8Array(await r.arrayBuffer());
    if (b.length > 20 * 1024 * 1024) return null;
    let s = ''; for (let i = 0; i < b.length; i += 0x8000) s += String.fromCharCode.apply(null, b.subarray(i, i + 0x8000));
    return btoa(s);
    """
    guard let b64 = try? await web.callAsyncJavaScript(js, arguments: ["adres": url.absoluteString], in: nil, contentWorld: .defaultClient) as? String else { return nil }
    return Data(base64Encoded: b64)
  }

  /// Een link volgen (via het adres, zodat de grens geldt) of een knop indrukken. Wie dit aanroept, heeft de keurder al gevraagd.
  func klik(_ ref: String, op p: Webpagina) async throws {
    try await WebLive.gedeeld.stap()
    guard let e = p.element(ref) else { throw Fout.geenElement(ref) }
    pdfAdressen = []
    if e.soort == .link, let h = e.href, let u = URL(string: h), !h.lowercased().hasPrefix("javascript:"), !h.hasSuffix("#") {
      return try await open(u)
    }
    // De verwijzingen staan in Melo's eigen JS-wereld (een Map die de pagina niet ziet). In één stap: nog verbonden, zichtbaar,
    // bovenop (elementFromPoint), zelfde label en zelfde formulier; pas dan klikken (review 15 nov, H2).
    let js = """
    const e = globalThis.__meloRefs && globalThis.__meloRefs.get(ref);
    if (!e || !e.isConnected) return 'weg';
    const r = Element.prototype.getBoundingClientRect.call(e);
    if (r.width <= 0 || r.height <= 0) return 'onzichtbaar';
    e.scrollIntoView({block: 'center'});
    const r2 = Element.prototype.getBoundingClientRect.call(e);
    const boven = document.elementFromPoint(r2.left + r2.width / 2, r2.top + r2.height / 2);
    if (boven && boven !== e && !e.contains(boven)) return 'bedekt';
    if (globalThis.__meloLabel(e) !== label) return 'ander label';
    if (globalThis.__meloActie(e) !== (actie || null)) return 'ander formulier';
    e.click(); return 'ok';
    """
    klikMoment = Date()
    let uit = try await web.callAsyncJavaScript(js, arguments: ["ref": ref, "label": e.label, "actie": e.actie.map { $0 as Any } ?? NSNull()], in: nil, contentWorld: .defaultClient) as? String
    guard uit == "ok" else { throw Fout.geenElement("\(ref): \(uit ?? "?")") }
    try? await Task.sleep(for: .seconds(2))
  }

  /// Typen in een veld, zonder Enter (verstuurt niets).
  func typ(_ ref: String, _ tekst: String) async throws {
    try await WebLive.gedeeld.stap()
    // De tekst gaat als argument mee, nooit in de code geplakt (review 15 nov, H3).
    let js = """
    const e = globalThis.__meloRefs && globalThis.__meloRefs.get(ref);
    if (!e || !e.isConnected) return false;
    e.focus();
    const s = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(e), 'value');
    s && s.set ? s.set.call(e, tekst) : (e.value = tekst);
    e.dispatchEvent(new Event('input', {bubbles: true})); e.dispatchEvent(new Event('change', {bubbles: true}));
    return true;
    """
    guard (try await web.callAsyncJavaScript(js, arguments: ["ref": ref, "tekst": tekst], in: nil, contentWorld: .defaultClient) as? Bool) == true else { throw Fout.geenElement(ref) }
  }

  // MARK: downloaden

  /// Een bestand ophalen met de cookies van dit profiel (de factuur van een site waar jij inlogde). Komt in een tijdelijke map.
  func download(_ url: URL) async throws -> URL {
    guard magDownloaden, Webgrens.magOpenen(url, toetsSchema: toetsSchema) else { throw Fout.nietToegestaan(url.host() ?? "?") }
    let d = await web.startDownload(using: URLRequest(url: url))
    return try await wachtOp(d)
  }

  private func wachtOp(_ d: WKDownload) async throws -> URL {
    d.delegate = self
    return try await withCheckedThrowingContinuation { c in downloads[ObjectIdentifier(d)] = (downloadMap, c) }
  }

  func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String) async -> URL? {
    try? FileManager.default.createDirectory(at: downloadMap, withIntermediateDirectories: true)
    let naam = suggestedFilename.replacingOccurrences(of: "/", with: "-")
    var doel = downloadMap.appending(path: naam.isEmpty ? "download.pdf" : naam)
    var n = 2
    while FileManager.default.fileExists(atPath: doel.path) { doel = downloadMap.appending(path: "\(n)-\(naam)"); n += 1 }
    doelen[ObjectIdentifier(download)] = doel
    if downloads[ObjectIdentifier(download)] == nil { lopend += 1 }  // gestart door een klik
    return doel
  }

  func downloadDidFinish(_ download: WKDownload) {
    let id = ObjectIdentifier(download)
    var doel = doelen.removeValue(forKey: id)
    if let d = doel, ((try? FileManager.default.attributesOfItem(atPath: d.path)[.size] as? Int) ?? 0) > Self.maxDownload {
      try? FileManager.default.removeItem(at: d); doel = nil
    }
    if let (_, c) = downloads.removeValue(forKey: id) {
      if let doel { c.resume(returning: doel) } else { c.resume(throwing: Fout.geenPdf) }
    } else {
      lopend = max(0, lopend - 1)
      if let doel { laatsteDownloads.append(doel) }
    }
  }

  func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
    let id = ObjectIdentifier(download)
    doelen.removeValue(forKey: id)
    if let (_, c) = downloads.removeValue(forKey: id) { c.resume(throwing: Fout.laadFout(error.localizedDescription)) } else { lopend = max(0, lopend - 1) }
  }

  private var doelen: [ObjectIdentifier: URL] = [:]
  /// Downloads die een klik startte en die nog bezig zijn.
  private var lopend = 0

  /// Na een klik: wacht tot de downloads van die klik klaar zijn (hooguit 30 seconden) en geef ze terug.
  func neemDownloads() async -> [URL] {
    var n = 0
    while lopend > 0 && n < 60 { try? await Task.sleep(for: .milliseconds(500)); n += 1 }
    defer { laatsteDownloads = []; pdfAdressen = [] }
    if laatsteDownloads.isEmpty {
      // Geen download, wel een pdf in het hoofdvenster: hetzelfde adres ophalen met de cookies van dit profiel.
      try? FileManager.default.createDirectory(at: downloadMap, withIntermediateDirectories: true)
      for u in pdfAdressen {
        guard let d = await haal(u) else { continue }
        let doel = downloadMap.appending(path: "\(UUID().uuidString).pdf")
        if (try? d.write(to: doel)) != nil { laatsteDownloads.append(doel) }
      }
    }
    return laatsteDownloads
  }
  /// Pdf's die na een klik in het hoofdvenster kwamen (voor neemDownloads).
  private var pdfAdressen: [URL] = []

  func ruimOp() { try? FileManager.default.removeItem(at: downloadMap) }

  // MARK: WKNavigationDelegate

  func webView(_ webView: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy {
    guard let u = a.request.url else { return .cancel }
    if a.targetFrame?.isMainFrame == false { return Webgrens.magOpenen(u, toetsSchema: toetsSchema) || u.scheme == "about" ? .allow : .cancel }
    guard Webgrens.magOpenen(u, toetsSchema: toetsSchema) else { print("[web] geblokkeerd: \(u.host() ?? "?")"); return .cancel }
    if a.shouldPerformDownload { return magDownloaden ? .download : .cancel }
    return .allow
  }

  func webView(_ webView: WKWebView, decidePolicyFor r: WKNavigationResponse) async -> WKNavigationResponsePolicy {
    // Downloaden alleen als de factuurhaler erom vroeg, en alleen pdf's tot 20 MB (review 15 nov, M5). Al het andere dat de
    // browser niet kan tonen: niet binnenhalen.
    let mime = r.response.mimeType?.lowercased() ?? ""
    let naam = r.response.suggestedFilename?.lowercased() ?? ""
    let pdf = mime == "application/pdf" || (mime == "application/octet-stream" && naam.hasSuffix(".pdf"))
    if r.response.expectedContentLength > Int64(Self.maxDownload) { return r.canShowMIMEType && !pdf ? .allow : .cancel }
    if let h = r.response as? HTTPURLResponse, (h.value(forHTTPHeaderField: "Content-Disposition") ?? "").lowercased().contains("attachment") {
      return magDownloaden && pdf ? .download : .cancel
    }
    if !magDownloaden && pdf { return .cancel }
    // Een pdf in het hoofdvenster (een knop "Download pdf" die zonder attachment-kop antwoordt): downloaden, niet tonen.
    // Lukt dat downloaden niet (WebKit maakt er niet altijd een download van), dan haalt neemDownloads() hem op via het adres.
    if r.isForMainFrame, r.response.mimeType?.lowercased() == "application/pdf" {
      if let u = r.response.url { pdfAdressen.append(u) }
      return .download
    }
    return r.canShowMIMEType ? .allow : (magDownloaden && pdf ? .download : .cancel)
  }

  func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { volg(download) }
  func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { volg(download) }

  private func volg(_ d: WKDownload) {
    d.delegate = self
    // De pagina laadt niet verder; wie wacht op "klaar" mag door.
    klaar?.resume(); klaar = nil
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { klaar?.resume(); klaar = nil }
  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { klaarMet(error) }
  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { klaarMet(error) }
  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { klaarMet(Fout.laadFout("WebKit gestopt")) }

  private func klaarMet(_ e: Error) {
    // Een geannuleerde navigatie (onze eigen grens, of een download) is geen fout voor wie wacht.
    if (e as NSError).code == NSURLErrorCancelled || (e as NSError).code == 102 { klaar?.resume(); klaar = nil; return }
    klaar?.resume(throwing: Fout.laadFout(e.localizedDescription)); klaar = nil
  }

  // MARK: WKUIDelegate: geen nieuwe vensters, geen dialogen, geen camera of microfoon

  func webView(_ webView: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
    // target=_blank: in hetzelfde onzichtbare venster, maar alleen vanuit het hoofdframe en vlak na een klik van Melo zelf
    // (review 15 nov, M7): een reclame-iframe kan de browser niet wegsturen.
    if let u = a.request.url, a.sourceFrame.isMainFrame, Date().timeIntervalSince(klikMoment) < 5, Webgrens.magOpenen(u, toetsSchema: toetsSchema) {
      webView.load(a.request)
    }
    return nil
  }

  /// HTTP-inloggen (het grijze venster van een server): nooit, Melo vult daar niets in.
  func webView(_ webView: WKWebView, respondTo challenge: URLAuthenticationChallenge) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
    let m = challenge.protectionSpace.authenticationMethod
    if m == NSURLAuthenticationMethodServerTrust { return (.performDefaultHandling, nil) }
    return (.cancelAuthenticationChallenge, nil)
  }
  func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo) async {}
  func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo) async -> Bool { false }
  func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt p: String, defaultText: String?, initiatedByFrame f: WKFrameInfo) async -> String? { nil }
  func webView(_ webView: WKWebView, decideMediaCapturePermissionsFor o: WKSecurityOrigin, initiatedBy f: WKFrameInfo, type: WKMediaCaptureType) async -> WKPermissionDecision { .deny }

  // MARK: inloggen door jou

  private var inlogVenster: NSWindow?
  /// Laat deze browser zien zodat jij inlogt (wachtwoord, code op je telefoon). Alleen op jouw vraag ("log in op …").
  /// Klaar = je sluit het venster of klikt "Klaar".
  func toonOmInTeLoggen(_ url: URL, site: String) async {
    if ZonderVenster.aan { return }   // toetsen tonen nooit een venster (Goedkeuring.swift)
    try? await open(url)
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 780), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    w.title = WebTekst.t("Log in bij \(site)", "Sign in to \(site)", "Bei \(site) anmelden")
    w.isReleasedWhenClosed = false
    w.sharingType = .none   // geen schermopnames of screenshots van dit venster door andere apps
    // Waar je nu echt bent (na doorsturen), want er is geen adresbalk. Buiten de site: in het rood (review 15 nov, M4).
    let waar = NSTextField(labelWithString: "")
    waar.font = .systemFont(ofSize: 12)
    let zet = { [weak self] in
      guard let self else { return }
      let host = self.web.url?.host() ?? ""
      let thuis = !host.isEmpty && Websessies.site(host) == site
      waar.stringValue = host + (thuis ? "" : WebTekst.t("  (niet \(site): typ hier niets)", "  (not \(site): don't type here)", "  (nicht \(site))"))
      waar.textColor = thuis ? .secondaryLabelColor : .systemRed
    }
    zet()
    let kijk = web.observe(\.url, options: [.new]) { _, _ in MainActor.assumeIsolated { zet() } }
    defer { kijk.invalidate() }
    let knop = NSButton(title: WebTekst.t("Klaar", "Done", "Fertig"), target: nil, action: nil)
    knop.bezelStyle = .push; knop.keyEquivalent = "\r"
    let balk = NSStackView(views: [waar, NSView(), knop]); balk.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
    let stapel = NSStackView(views: [web, balk]); stapel.orientation = .vertical; stapel.spacing = 0
    w.contentView = stapel; w.center(); inlogVenster = w
    await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
      var klaarGemeld = false
      let meld = { if !klaarGemeld { klaarGemeld = true; c.resume() } }
      knop.target = KnopDoel.shared; KnopDoel.shared.actie = { w.close() }; knop.action = #selector(KnopDoel.druk)
      NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in MainActor.assumeIsolated { meld() } }
      w.makeKeyAndOrderFront(nil); NSApp.activate()
    }
    web.removeFromSuperview(); web.frame = NSRect(x: 0, y: 0, width: 1440, height: 900)
    inlogVenster = nil
  }

  // MARK: de lijst (JavaScript in de pagina)

  /// Geeft de pagina terug als JSON (Webpagina). Draait in Melo's eigen JS-wereld (.defaultClient): de verwijzingen (e1, e2 …)
  /// staan in een Map die de pagina niet ziet en niet kan verschuiven, en de functies van de pagina zelf (een veld dat
  /// "action" of "getAttribute" heet) worden overgeslagen door de originele DOM-functies aan te roepen (review 15 nov, H2/H3).
  /// `alle` is elk label dat het element heeft (aria-label, tekst, value, title, alt), zodat een knop die "Bestelling plaatsen"
  /// toont maar aria-label "Zoek" heeft toch als bestellen telt (C1).
  static let lijstJS = #"""
  (() => {
    const qsa = (root, s) => Document.prototype.querySelectorAll.call(root, s);
    const attr = (el, k) => Element.prototype.getAttribute.call(el, k);
    const schoon = s => (s || '').normalize('NFKC').replace(/[\u200B-\u200F\u2060\uFEFF\u00AD]/g, '').replace(/\s+/g, ' ').trim();
    const tekst = el => { try { return Object.getOwnPropertyDescriptor(HTMLElement.prototype, 'innerText').get.call(el) } catch (e) { return '' } };
    const waarde = el => (el instanceof HTMLInputElement || el instanceof HTMLButtonElement) ? (attr(el, 'value') || '') : '';
    const zichtbaar = el => { const r = Element.prototype.getBoundingClientRect.call(el); const s = getComputedStyle(el);
      return r.width > 0 && r.height > 0 && s.visibility !== 'hidden' && s.display !== 'none' && s.opacity !== '0'; };
    globalThis.__meloLabel = el => {
      const img = Element.prototype.querySelector.call(el, 'img[alt]');
      return schoon(tekst(el) || waarde(el) || attr(el, 'aria-label') || attr(el, 'title') || attr(el, 'placeholder') ||
        attr(el, 'alt') || (img ? attr(img, 'alt') : '') || attr(el, 'name')).slice(0, 80);
    };
    globalThis.__meloAlle = el => schoon([attr(el, 'aria-label'), tekst(el), waarde(el), attr(el, 'title'), attr(el, 'alt')]
      .filter(Boolean).map(s => String(s).slice(0, 160)).join(' | ')).slice(0, 400);
    const formVan = el => Element.prototype.closest.call(el, 'form');
    const verstuurt = el => {
      const tag = el.tagName.toLowerCase(), type = (attr(el, 'type') || '').toLowerCase();
      if (!formVan(el)) return false;
      return tag === 'button' ? (type === '' || type === 'submit') : (tag === 'input' && (type === 'submit' || type === 'image'));
    };
    globalThis.__meloActie = el => {
      if (!verstuurt(el)) return null;
      const f = formVan(el);
      const a = attr(el, 'formaction') || attr(f, 'action') || '';
      try { return new URL(a || document.baseURI, document.baseURI).href } catch (e) { return null }
    };
    const methode = el => verstuurt(el) ? (attr(el, 'formmethod') || attr(formVan(el), 'method') || 'get').toLowerCase() : null;
    const refs = new Map(); globalThis.__meloRefs = refs;
    const max = 300; let n = 0; const uit = [];
    for (const el of qsa(document, 'a[href],button,input,select,textarea,[role=button],[role=link],summary')) {
      if (n >= max) break;
      const tag = el.tagName.toLowerCase(), type = (attr(el, 'type') || '').toLowerCase();
      if (type === 'hidden' || !zichtbaar(el)) continue;
      const ref = 'e' + (++n); refs.set(ref, el);
      let href = null;
      if (tag === 'a') { try { href = new URL(attr(el, 'href') || '', document.baseURI).href } catch (e) { href = null } }
      // Een link is alleen een echte link met een adres; role=link of javascript: is een knop (review 15 nov, C2).
      const echteLink = tag === 'a' && href && !/^javascript:/i.test(href) && !/#$/.test(href);
      let soort = 'knop';
      if (echteLink) soort = 'link';
      else if (tag === 'select') soort = 'keuze';
      else if (type === 'checkbox' || type === 'radio') soort = 'vinkje';
      else if (tag === 'textarea' || (tag === 'input' && !['submit', 'button', 'image', 'reset'].includes(type))) soort = 'veld';
      uit.push({ ref, soort,
        label: soort === 'veld' ? schoon(attr(el, 'aria-label') || attr(el, 'placeholder') || attr(el, 'name') || '').slice(0, 80) : globalThis.__meloLabel(el),
        alle: globalThis.__meloAlle(el),
        href: echteLink ? href : null, type: type || null, methode: methode(el), actie: globalThis.__meloActie(el),
        download: tag === 'a' ? el.hasAttribute('download') : null });
    }
    const ld = [...qsa(document, 'script[type="application/ld+json"]')].map(s => s.textContent).slice(0, 12);
    const meta = {};
    for (const m of qsa(document, 'meta[property],meta[name],[itemprop=price],[itemprop=priceCurrency]')) {
      const k = attr(m, 'property') || attr(m, 'name') || ('itemprop:' + attr(m, 'itemprop'));
      const v = attr(m, 'content') || m.textContent;
      if (k && v && /price|currency|title/i.test(k)) meta[k] = String(v).trim().slice(0, 100);
    }
    const body = document.body ? tekst(document.body) : '';
    return JSON.stringify({ url: location.href, titel: String(document.title || '').slice(0, 200),
      h1: (() => { const h = Element.prototype.querySelector.call(document.documentElement, 'h1'); return h ? schoon(tekst(h)).slice(0, 200) : '' })(),
      elementen: uit, ld, meta, tekst: String(body).replace(/\n{3,}/g, '\n\n').slice(0, 20000) });
  })()
  """#

}

/// Doel voor de knop "Klaar" in het inlogvenster.
@MainActor final class KnopDoel: NSObject {
  static let shared = KnopDoel()
  var actie: (() -> Void)?
  @objc func druk() { actie?() }
}


// MARK: - Live meekijken (28 nov 2026, Muse-functies stap 11)
/// Wat de onzichtbare browser nu doet: voor de kaart in het gesprek (Open browser, Stop taak, Neem over) en het venster.
/// Elke stap (open, klik, typ) kijkt hier eerst: gestopt = de klus houdt op; overgenomen = Melo wacht tot jij teruggeeft.
@MainActor final class WebLive: ObservableObject {
  static let gedeeld = WebLive()
  enum Stand: Equatable { case uit, bezig, overgenomen, gestopt }
  @Published private(set) var stand: Stand = .uit
  @Published private(set) var taak = ""
  /// Een zin voor op de kaart terwijl de klus loopt ("Je kaart staat erin. Druk zelf op Betaal.").
  @Published private(set) var zin = ""
  weak var zandbak: Webzandbak?
  func zeg(_ z: String) { zin = z }
  var host: String { zandbak?.web.url?.host() ?? "" }

  func begin(_ taak: String) { self.taak = taak; stand = .bezig }
  func klaar() { stand = .uit; taak = ""; zin = "" }
  func stop() { if stand != .uit { stand = .gestopt } }
  func neemOver() { if stand == .bezig { stand = .overgenomen } }
  func geefTerug() { if stand == .overgenomen { stand = .bezig } }

  /// Voor elke stap van Melo. Overgenomen: wachten (jij rijdt), hooguit tien minuten; gestopt: de klus houdt op.
  func stap() async throws {
    var n = 0
    while stand == .overgenomen, n < 2000 { try await Task.sleep(for: .milliseconds(300)); n += 1 }
    if stand == .gestopt { throw Webzandbak.Fout.gestopt }
  }
}
