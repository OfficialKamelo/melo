// Formules in Melo's antwoorden (22 okt 2026: "huiswerk met formules, dan moet Melo je goed kunnen helpen").
// Hetzelfde als in de extensie: chat/rich.js maakt van Markdown met LaTeX ($a^2$, \(…\), $$…$$, \[…\]) elementen, met de
// formules als MathML, en WebKit tekent die zelf. Eén parser voor extensie, iPhone en Mac (project.yml neemt ../../chat/rich.js
// mee). Alleen een antwoord met een formule gaat door de webweergave; de rest blijft gewone tekst.
// Geen netwerk: de pagina heeft een CSP met default-src 'none' en laadt niets; rich.js bouwt alles als elementen, nooit als HTML.
// Zelfde bestand op iPhone (melo-ios App/Formules.swift) en Mac (melo-mac Formules.swift).
import SwiftUI
import WebKit

enum Formule {
  /// Moet rich.js dit tekenen? Een formule, of opmaak die gewone tekst niet toont: kopjes, lijsten, vet (schrijfstijl zoals
  /// June, 22 okt: vette kopjes, genummerde punten, een huisartsblok) of een tabel.
  static func opmaak(in t: String) -> Bool {
    zit(in: t) || t.contains("**") || t.contains("```")
      || t.firstMatch(of: #/(?m)^\s{0,3}(#{1,6}\s|[-*•]\s|\d{1,2}[.)]\s|\|.*\||>)|\[\^[^\]\s]{1,12}\]/#) != nil
  }

  /// Staat er een formule in? $…$ met rekentekens of een letter met een cijfer (niet "€5 of $10"), \(…\), \[…\] of $$.
  /// Een platte formule: een hele regel met alleen getallen, losse letters en rekentekens ("3x + 7 = 22", "c = √25 = 5"), of in
  /// een zin "f(x) = 3x² − 4x + 1", "x²", "a^2+b^2=c^2". Niet: "Prijs = 12 euro", "€ 12,50", "10:30", "1 = goed", "20 m²".
  static let platRegel = try! NSRegularExpression(pattern: #"^[0-9a-zA-Z+\-*/=^()√.,²³·×−–' ]+$"#)
  static let platWoord = try! NSRegularExpression(pattern: #"[a-zA-Z]{2,}"#)
  static let platIn = try! NSRegularExpression(pattern: #"(?<![\p{L}\d$\\])[a-zA-Z]'?(?:\([a-z]\))?\s*[=≈]\s*[-−]?[\d(a-z](?![\p{L}]{2})|(?<![\p{L}\d$\\(),]|\d )(?:[a-z]|\(\d+\))[²³](?![\p{L}\d])|(?<![\w$\\^])(?:[a-zA-Z0-9]|\([^()\s]{1,12}\))+\^\d+\s*[-+*/=]"#)
  static func plat(in t: String) -> Bool {
    for r in t.components(separatedBy: "\n") {
      let s = r.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: #"^(?:[-*•+]|\d+[.)])\s+"#, with: "", options: .regularExpression)
        .replacingOccurrences(of: #"[.;]$"#, with: "", options: .regularExpression)
      let ns = NSRange(s.startIndex..., in: s)
      if s.count >= 3, s.count <= 90, platRegel.firstMatch(in: s, range: ns) != nil, s.rangeOfCharacter(from: CharacterSet(charactersIn: "-+*/=^×·−–")) != nil {
        let woorden = platWoord.matches(in: s, range: ns).compactMap { Range($0.range, in: s).map { String(s[$0]) } }
        if woorden.allSatisfy({ ["sin", "cos", "tan", "log", "ln"].contains($0) }),
           s.rangeOfCharacter(from: CharacterSet(charactersIn: "^√²³")) != nil || (s.contains("=") && s.range(of: #"(?<![a-zA-Z])[a-zA-Z](?![a-zA-Z])"#, options: .regularExpression) != nil) { return true }
      }
      if platIn.firstMatch(in: r, range: NSRange(r.startIndex..., in: r)) != nil { return true }
    }
    return false
  }

  static func zit(in t: String) -> Bool {
    // Een formule als platte tekst (10 nov): het model van Apple schrijft de helft zonder $. rich.js (plainLine, plainInline)
    // tekent ze; hier alleen of het de moeite is om rich.js te vragen. Zelfde regels, iets ruimer: rich.js beslist.
    if plat(in: t) { return true }
    // LaTeX zonder dollartekens (10 nov): rich.js zet \frac{3}{4}, \begin{align*} en [ … ] zelf om, dus ook dan tekenen.
    if t.firstMatch(of: #/(?m)\\(?:d?frac|tfrac|sqrt|begin\{|cdot|times|ce\{|SI\{|si\{|qty\{|pm\b|approx|leq?\b|geq?\b|boxed)|[a-zA-Z0-9)]\^\{|^\s*\[\s*$/#) != nil { return true }
    guard t.contains("$") || t.contains("\\(") || t.contains("\\[") else { return false }
    if t.contains("$$") || t.contains("\\(") || t.contains("\\[") { return true }
    return t.matches(of: #/\$(?!\s)([^$\n]*?[^\s$\\])\$(?!\d)/#).contains { m in
      let s = String(m.1)
      // Zelfde regel als mathy in rich.js: ook f'(x), |x|, 45° en een punt (1,2).
      return (s.firstMatch(of: #/[\\^_=+\-*\/<>'|°]|^[a-zA-Z]$|\d[a-zA-Z]|[a-zA-Z]\d/#) != nil || s.firstMatch(of: #/^\(\s*-?[\d.,]+\s*[,;]\s*-?[\d.,]+\s*\)$/#) != nil)
        && s.firstMatch(of: #/^\d+([.,]\d+)?$/#) == nil
    }
  }

  /// rich.js plus de lijm: toon(tekst) tekent het antwoord en meldt de hoogte en de tekst om voor te lezen.
  static let script: String = {
    let rich = Bundle.main.url(forResource: "rich", withExtension: "js").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    return rich + """

    (() => {
      const el = document.getElementById('a');
      // Te brede formule op een eigen regel: kleiner maken in plaats van scrollen (Navier-Stokes op een iPhone).
      const pas = () => { for (const b of el.querySelectorAll('.mathblock')) { const m = b.firstElementChild; if (!m) continue;
        m.style.fontSize = ''; const w = m.getBoundingClientRect().width, r = b.clientWidth;
        if (w > r && r > 0) m.style.fontSize = (1.2 * r / w * 0.98) + 'em'; } };
      // Voorlezen: formules als tekst ("a² + b² = c²", treeText van rich.js) in plaats van losse MathML-tekens.
      const boom = n => n.nodeType === 3 ? n.data : { tag: n.localName, attrs: {}, kids: [...n.childNodes].map(boom) };
      const lees = () => { const c = el.cloneNode(true);
        for (const m of c.querySelectorAll('math')) m.replaceWith(' ' + KameloRich.treeText(boom(m)) + ' ');
        return c.textContent.replace(/\\s+/g, ' ').trim(); };
      const meld = () => webkit.messageHandlers.melo.postMessage({ h: Math.ceil(el.getBoundingClientRect().height), t: lees() });
      new ResizeObserver(() => { pas(); meld(); }).observe(el);
      window.toon = (tekst, lang, bezig) => {
        el.replaceChildren();
        KameloRich.render(tekst, el, { lang, streaming: bezig });
        pas(); meld();
      };
    })();
    """
  }()

  /// Kleur en selecteren zoals Text in SwiftUI: op de iPhone zwart/wit en lang drukken voor het menu, op de Mac labelColor
  /// (85 %) en tekst selecteren.
#if os(iOS)
  static let kleur = ("#000", "#fff"), selecteer = "none"
#else
  static let kleur = ("rgba(0,0,0,.85)", "rgba(255,255,255,.85)"), selecteer = "text"
#endif

  static func pagina(grootte: CGFloat, regel: CGFloat) -> String {
    """
    <!doctype html><html><head><meta charset="utf-8">
    <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
    <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1">
    <style>
    :root { color-scheme: light dark; --label: \(kleur.0); --soft: rgba(120,120,128,.14); --line: rgba(60,60,67,.18); }
    @media (prefers-color-scheme: dark) { :root { --label: \(kleur.1); --line: rgba(235,235,245,.18); } }
    html, body { margin: 0; padding: 0; background: transparent; overflow: hidden; }
    body { font: \(grootte)px/\(regel)px -apple-system, system-ui, sans-serif; color: var(--label);
      -webkit-text-size-adjust: 100%; -webkit-user-select: \(selecteer); -webkit-touch-callout: none; }
    #a { padding: 1px 0; overflow-wrap: anywhere; }
    #a > :first-child { margin-top: 0; } #a > :last-child { margin-bottom: 0; }
    p { margin: 0 0 \(regel * 0.5)px; }
    ul, ol { margin: 0 0 \(regel * 0.5)px; padding-left: 1.3em; } li { margin: 2px 0; }
    h1, h2, h3, h4 { margin: \(regel * 0.6)px 0 4px; font-size: 1em; font-weight: 600; }
    code { font: .88em/1.4 ui-monospace, Menlo, monospace; background: var(--soft); padding: 1px 5px; border-radius: 5px; }
    pre { margin: 0 0 8px; padding: 10px 12px; background: var(--soft); border-radius: 12px; overflow-x: auto; }
    pre code { padding: 0; background: none; white-space: pre; }
    math { font-family: "STIX Two Math", math; font-size: 1.08em; }
    .nw { white-space: nowrap; }
    mtd[columnalign] { padding-left: 0; padding-right: 0; } /* aligned: de = direct na de linkerkant, zoals in TeX */
    .mathblock { margin: 6px 0 10px; overflow: hidden; padding: 2px 0; }
    .mathblock math { font-size: 1.2em; }
    math .boxed { border: 1.5px solid currentColor; border-radius: 4px; padding: 0 .3em; }
    .tablewrap { margin: 0 0 10px; overflow-x: auto; }
    table { border-collapse: collapse; font-size: .85em; }
    th, td { padding: 5px 10px 5px 0; text-align: left; border-bottom: 1px solid var(--line); vertical-align: top; }
    th { font-weight: 600; } td.r, th.r { text-align: right; font-variant-numeric: tabular-nums; } tr:last-child td { border-bottom: 0; }
    /* 10 nov: wegstrepen, accolades, citaten, voetnoten, links en code in kleur (rich.js) */
    :root { --muted: rgba(60,60,67,.6); --kw: #ad3da4; --str: #c41a16; --com: #707f8c; --num: #1c00cf; }
    @media (prefers-color-scheme: dark) { :root { --muted: rgba(235,235,245,.6); --kw: #ff7ab2; --str: #ff8170; --com: #7f8c98; --num: #d9c97c; } }
    math .cancel { background: linear-gradient(to bottom right, transparent calc(50% - .6px), currentColor calc(50% - .6px), currentColor calc(50% + .6px), transparent calc(50% + .6px)); }
    math .cancel.b { background: linear-gradient(to top right, transparent calc(50% - .6px), currentColor calc(50% - .6px), currentColor calc(50% + .6px), transparent calc(50% + .6px)); }
    math .cancel.x { background: linear-gradient(to top right, transparent calc(50% - .6px), currentColor calc(50% - .6px), currentColor calc(50% + .6px), transparent calc(50% + .6px)), linear-gradient(to bottom right, transparent calc(50% - .6px), currentColor calc(50% - .6px), currentColor calc(50% + .6px), transparent calc(50% + .6px)); }
    hr { border: 0; border-top: 1px solid var(--line); margin: \(regel * 0.5)px 0; }
    blockquote { margin: 0 0 \(regel * 0.5)px; padding-left: 12px; border-left: 3px solid var(--line); color: var(--muted); }
    .link { text-decoration: underline; text-decoration-color: var(--muted); } .host { color: var(--muted); font-size: .85em; }
    sup.fn { font-size: .7em; line-height: 0; } ol.footnotes { font-size: .85em; color: var(--muted); }
    .kw { color: var(--kw); } .str { color: var(--str); } .com { color: var(--com); font-style: italic; } .num { color: var(--num); }
    </style></head><body><div id="a"></div></body></html>
    """
  }
}

/// Een antwoord met formules, getekend door rich.js. Zo hoog als de inhoud; scrollen doet de chat eromheen.
struct FormuleTekst: View {
  let tekst: String
  var grootte: CGFloat = 17
  var regel: CGFloat = 23
  var taal = "nl"
  var bezig = false
  @State private var hoogte: CGFloat = 0
  @State private var voorlezen = ""

  var body: some View {
    FormuleWeb(tekst: tekst, grootte: grootte, regel: regel, taal: taal, bezig: bezig) { h, t in
      if abs(h - hoogte) > 0.5 { hoogte = h }
      voorlezen = t
    }
    .frame(height: max(hoogte, regel))
    .accessibilityElement()
    .accessibilityLabel(voorlezen.isEmpty ? tekst : voorlezen)
  }
}

#if os(iOS)
typealias WebRepresentable = UIViewRepresentable
#else
typealias WebRepresentable = NSViewRepresentable
#endif

private struct FormuleWeb: WebRepresentable {
  let tekst: String, grootte: CGFloat, regel: CGFloat, taal: String, bezig: Bool
  let gemeten: (CGFloat, String) -> Void

  @MainActor final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    var geladen = false
    var wacht: (String, String, Bool)?
    var getoond: (String, Bool)?
    var gemeten: (CGFloat, String) -> Void = { _, _ in }
    weak var web: WKWebView?

    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
      guard let d = m.body as? [String: Any], let h = d["h"] as? Double else { return }
      gemeten(CGFloat(h), d["t"] as? String ?? "")
    }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
      geladen = true
      if let (t, l, b) = wacht { wacht = nil; toon(t, l, b) }
    }
    // Niets openen, ook geen link in een antwoord: de pagina zelf is de enige die laadt.
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy {
      a.navigationType == .other && a.request.url?.absoluteString == "about:blank" ? .allow : .cancel
    }
    func toon(_ t: String, _ l: String, _ b: Bool) {
      guard getoond.map({ $0 != (t, b) }) ?? true else { return }
      guard geladen, let web else { wacht = (t, l, b); return }
      getoond = (t, b)
      let json = { (s: String) in String(data: try! JSONSerialization.data(withJSONObject: [s]), encoding: .utf8)!.dropFirst().dropLast() }
      web.evaluateJavaScript("toon(\(json(t)), \(json(l)), \(b))")
    }
  }

  func makeCoordinator() -> Coordinator { Coordinator() }

  private func maak(_ c: Coordinator) -> WKWebView {
    let cfg = WKWebViewConfiguration()
    cfg.websiteDataStore = .nonPersistent()
    cfg.userContentController.add(c, name: "melo")
    cfg.userContentController.addUserScript(WKUserScript(source: Formule.script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
    let web = StilWeb(frame: .zero, configuration: cfg)
    web.navigationDelegate = c
    c.web = web
    c.gemeten = gemeten
#if os(iOS)
    web.isOpaque = false
    web.backgroundColor = .clear
    web.scrollView.backgroundColor = .clear
    web.scrollView.isScrollEnabled = false
    // Lang drukken is voor het menu van de chat (Kopieer, Meld), niet voor de webweergave.
    web.isUserInteractionEnabled = false
#else
    web.setValue(false, forKey: "drawsBackground")
#endif
    web.loadHTMLString(Formule.pagina(grootte: grootte, regel: regel), baseURL: nil)
    return web
  }

  private func werkBij(_ c: Coordinator) {
    c.gemeten = gemeten
    c.toon(tekst, taal, bezig)
  }

#if os(iOS)
  func makeUIView(context: Context) -> WKWebView { let w = maak(context.coordinator); werkBij(context.coordinator); return w }
  func updateUIView(_ w: WKWebView, context: Context) { werkBij(context.coordinator) }
#else
  func makeNSView(context: Context) -> WKWebView { let w = maak(context.coordinator); werkBij(context.coordinator); return w }
  func updateNSView(_ w: WKWebView, context: Context) { werkBij(context.coordinator) }
#endif
}

/// Op de Mac vangt een webweergave het scrollen af, ook als hij zelf niets te scrollen heeft: doorgeven aan de chat.
private final class StilWeb: WKWebView {
#if os(macOS)
  override func scrollWheel(with e: NSEvent) { nextResponder?.scrollWheel(with: e) }
#endif
}

#if DEBUG
/// Vaste antwoorden om het tekenen te zien zonder de AI van Apple (startargument -formuleProef, alleen in Debug).
enum FormuleProef {
  static let gesprek: [(ik: Bool, tekst: String)] = [
    // Echte antwoorden van het model van Apple (22 okt, met de formule-instructie): \[ … \], \( … \), aligned, \text.
    (true, "Los op: 3x + 7 = 22"),
    (false, "Ik zie dat je een vergelijking hebt met een onbekende, die je wilt oplossen. Je kunt de vergelijking oplossen door de onbekende te isoleren. Dat doe je door alle termen met de onbekende aan één kant van de vergelijking te brengen en de constante termen aan de andere kant. Om de onbekende te isoleren, trek je 7 af van beide kanten van de vergelijking. Dat geeft:\n\n\\[\n\\begin{aligned}\n3x + 7 - 7 &= 22 - 7 \\\\\n3x &= 15\n\\end{aligned}\n\\]\n\nVervolgens deel je beide kanten van de vergelijking door 3. Dat geeft:\n\n\\[\n\\begin{aligned}\n\\frac{3x}{3} &= \\frac{15}{3} \\\\\nx &= 5\n\\end{aligned}\n\\]\n\nDus de oplossing van de vergelijking is \\( x = 5 \\)."),
    (true, "Wat is de abc-formule?"),
    (false, "De abc-formule is een manier om de wortels van een kwadratische vergelijking te vinden. Een kwadratische vergelijking is een vergelijking die de vorm heeft:\n\n\\[ ax^2 + bx + c = 0 \\]\n\nwaarbij \\( a \\), \\( b \\) en \\( c \\) getallen zijn, en \\( a \\neq 0 \\). De abc-formule is:\n\n\\[ x = \\frac{-b \\pm \\sqrt{b^2 - 4ac}}{2a} \\]\n\nHierbij is de term onder de wortel, \\( b^2 - 4ac \\), de discriminant. De discriminant vertelt je of er twee reële wortels zijn, één reële wortel of geen wortels."),
    (true, "Laat de formules van Einstein en Schrödinger zien"),
    (false, "De veldvergelijkingen van Einstein:\n\n$$R_{\\mu\\nu} - \\tfrac{1}{2}R\\,g_{\\mu\\nu} + \\Lambda g_{\\mu\\nu} = \\frac{8\\pi G}{c^4}T_{\\mu\\nu}$$\n\nDe vergelijking van Schrödinger:\n\n$$i\\hbar\\frac{\\partial}{\\partial t}\\Psi(\\mathbf{r},t) = \\left[-\\frac{\\hbar^2}{2m}\\nabla^2 + V(\\mathbf{r},t)\\right]\\Psi(\\mathbf{r},t)$$\n\nEn de zètafunctie: $\\zeta(s) = \\sum_{n=1}^{\\infty} \\frac{1}{n^s}$."),
    // 10 nov (wiskunde zoals Claude): kommagetallen, scheikunde, eenheden, wegstrepen, accolade, matrix met lijn, kale LaTeX,
    // code, citaat en voetnoot.
    (true, "Los op: x² − 5x + 6 = 0 met de abc-formule"),
    (false, "De abc-formule:\n\n$$x = \\frac{-b \\pm \\sqrt{b^2 - 4ac}}{2a}$$\n\nHier is $a = 1$, $b = -5$ en $c = 6$, dus $D = 25 - 24 = 1$.\n\n\\begin{align*}\nx &= \\frac{5 \\pm 1}{2} \\\\\nx &= 3 \\quad \\text{of} \\quad x = 2\n\\end{align*}\n\nControle: $\\underbrace{3^2 - 15}_{-6} + 6 = 0$. Een kommagetal schrijf je zo: $x = 3{,}5$ of $\\tfrac{7}{2}$, en $x \\leqslant 4$."),
    (true, "Reactievergelijking van de verbranding van methaan, en de valversnelling"),
    (false, "$$\\ce{CH4 + 2O2 -> CO2 + 2H2O}$$\n\nIonen: $\\ce{Na+ + Cl- -> NaCl(s)}$ en $\\ce{SO4^2-}$, evenwicht $\\ce{N2 + 3H2 <=> 2NH3}$.\n\nDe valversnelling is $g = \\SI{9.81}{m/s^2}$. In $F = \\frac{\\cancel{m} \\cdot a}{\\cancel{m}}$ valt de massa weg, en $17 \\equiv 2 \\pmod{5}$.\n\n$$\\left[\\begin{array}{cc|c} 1 & 2 & 3 \\\\ 4 & 5 & 6 \\end{array}\\right] \\tag{1}$$"),
    (true, "Geef een stukje Python en een bron"),
    (false, "De oplossing is \\frac{3}{4}, dat is 0,75.\n\n```python\ndef kwadraat(x):\n    return x ** 2  # x keer x\n```\n\n> Wiskunde is de koningin der wetenschappen.\n\nDat zei Gauss[^1]. Niet ~~1855~~ maar al eerder.\n\n[^1]: Volgens zijn biograaf Sartorius."),
    (true, "Hoe gaat het met je?"),
    (false, "Goed, dank je. Waar zit je vandaag mee? Ik denk graag mee, ook over je huiswerk."),
  ]
}
#endif
