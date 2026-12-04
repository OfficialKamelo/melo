// Reserveren op de eigen site van het restaurant, in Melo (17 nov 2026, de maker koos A: "jij tikt op hun site zelf op Bevestig.
// Melo vult alleen datum, tijd en personen in. Daarna leest Melo de bevestigingspagina en meldt pas dan Gereserveerd").
// Hier staat wat zonder scherm te toetsen is; het venster zelf staat in App/ReserveerSite.swift.
//   - Reserveerinvul.script: JavaScript dat in elk frame van de site lege velden voor datum, tijd en personen invult, en
//     daarna de zichtbare tekst aan Melo doorgeeft. Het klikt nooit op een knop en vult nooit naam, mail of telefoon in.
//   - Reserveerbewijs.lees: leest die tekst. Bevestigd alleen bij een zin die zegt dat de reservering rond is ("je reservering
//     is bevestigd", "bedankt voor je reservering"). Een aanvraag die het restaurant nog moet bevestigen is een aanvraag, geen
//     reservering. De knoptekst "Bevestig je reservering" telt nooit.
//   - Reserveerdomein.mag: het venster blijft op de site van het restaurant en de bekende reserveringssystemen.
// Alleen Foundation. Hetzelfde bestand in melo-ios (Gedeeld/) en melo-mac. Toets: sh toets-reserveersite.sh.
import Foundation

enum Reserveerbewijs {
  enum Stand: String, Equatable, Sendable, Codable { case bevestigd, aanvraag, niets }
  struct Uitkomst: Equatable, Sendable, Codable {
    var stand: Stand
    var referentie: String?
  }

  private static func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }
  private static func treft(_ r: NSRegularExpression, _ t: String) -> Bool { r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }

  /// Zinnen die zeggen dat de reservering rond is. Voltooid, nooit een opdracht ("bevestig").
  static let bevestigd = rx(#"(?:(?:je|jouw|uw|your|ihre|deine|de|the|die)\s+)?(?:reservering|reservatie|reservation|booking|tafel|table|reservierung|buchung)\s+(?:is|has been|wurde|ist|werd)\s+(?:succesvol\s+|successfully\s+|erfolgreich\s+)?(?:bevestigd|confirmed|bestätigt|geplaatst|gemaakt|placed|made|gelukt|voltooid|completed)|bedankt voor (?:je|jouw|uw) reservering|thank you for your (?:reservation|booking)|thanks for your (?:reservation|booking)|vielen dank für (?:ihre|deine) (?:reservierung|buchung)|(?:reservering|reservation|booking|reservierung)\s+(?:bevestigd|confirmed|bestätigt)(?!\s*\?)|we (?:hebben|have) (?:je|jouw|uw|your) (?:reservering|reservation|booking) (?:ontvangen|received) en (?:bevestigd|staat vast)"#)
  /// Een aanvraag: verstuurd, maar het restaurant bevestigt nog.
  static let aanvraag = rx(#"(?:aanvraag|verzoek|request|anfrage)\s+(?:is\s+)?(?:ontvangen|verstuurd|verzonden|received|sent|eingegangen)|(?:we|wij) (?:nemen|sturen) (?:zo snel mogelijk )?contact|bevestigen (?:je|uw) reservering (?:zo snel mogelijk|binnen|later)|in afwachting van bevestiging|pending confirmation|awaiting confirmation|wartet auf bestätigung"#)
  /// Het tegendeel: nog niet bevestigd, mislukt, vol.
  static let nee = rx(#"(?:niet|nog niet|not yet|not|nicht)\s+(?:bevestigd|confirmed|bestätigt|gelukt|beschikbaar|available|verfügbar)|mislukt|failed|fehlgeschlagen|volgeboekt|fully booked|ausgebucht|probeer (?:het )?opnieuw|try again"#)
  static let referentieRx = rx(#"(?:reserverings?(?:nummer|code|nr\.?)|referentie(?:nummer)?|bevestigingsnummer|bevestigingscode|booking (?:reference|number|code|id)|confirmation (?:number|code)|reservation (?:number|code|id)|buchungsnummer|reservierungsnummer)\s*[:#]?\s*([A-Z0-9][A-Z0-9-]{3,20})"#)

  /// De tekst van een pagina na jouw tik. `begin`: de tekst toen de site net openging (die telt nooit als bevestiging,
  /// zo kan een homepage met "bedankt voor je reservering" in een recensie niets bewijzen).
  static func lees(_ tekst: String, begin: String? = nil) -> Uitkomst {
    let t = tekst.replacingOccurrences(of: "\u{00A0}", with: " ")
    if let begin, begin == tekst { return Uitkomst(stand: .niets) }
    let ref: String? = referentieRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)).flatMap { m in Range(m.range(at: 1), in: t).map { String(t[$0]) } }
    // Eerst wat niet gelukt is, dan een aanvraag, dan pas bevestigd: twijfel is nooit "gereserveerd".
    if treft(nee, t), !treft(bevestigd, t) { return Uitkomst(stand: .niets) }
    if treft(aanvraag, t) { return Uitkomst(stand: .aanvraag, referentie: ref) }
    if treft(bevestigd, t) { return Uitkomst(stand: .bevestigd, referentie: ref) }
    return Uitkomst(stand: .niets)
  }
}

enum Reserveerdomein {
  /// Reserveringssystemen die restaurants vaak op hun eigen site gebruiken. Alleen voor het hoofdvenster; een iframe van
  /// zo'n systeem laadt de site zelf al.
  static let systemen = ["zenchef.com", "formitable.com", "thefork.com", "thefork.nl", "opentable.com", "opentable.nl", "resengo.com",
                         "quandoo.com", "quandoo.nl", "tablebooker.com", "resdiary.com", "sevenrooms.com", "tock.com", "guestplan.com",
                         "eet.nu", "iens.nl", "dish.co", "bookingkit.net", "lunchgarden.be", "covermanager.com", "bistrochat.com"]

  /// Het "eigen" deel van een host: de laatste twee delen ("www.troef.nl" → "troef.nl"; "x.co.uk" → "x.co.uk").
  static func basis(_ host: String) -> String {
    let d = host.lowercased().split(separator: ".").map(String.init)
    guard d.count >= 2 else { return host.lowercased() }
    let tweeDelig: Set<String> = ["co.uk", "com.au", "co.nz", "com.br", "co.za"]
    let laatste2 = d.suffix(2).joined(separator: ".")
    return tweeDelig.contains(laatste2) && d.count >= 3 ? d.suffix(3).joined(separator: ".") : laatste2
  }

  /// Mag het hoofdvenster naar deze URL? Alleen https, dezelfde site als waar je begon, of een bekend reserveringssysteem.
  static func mag(_ url: URL, start: URL) -> Bool {
    guard url.scheme == "https" || (url.scheme == "about" && url.absoluteString == "about:blank"), let h = url.host ?? (url.scheme == "about" ? "" : nil) else { return false }
    if url.scheme == "about" { return true }
    guard let s = start.host else { return false }
    let b = basis(h)
    return b == basis(s) || systemen.contains(b)
  }
}

enum Reserveerinvul {
  /// Het script voor alle frames. Vult alleen lege velden en alleen datum, tijd en personen; klikt nooit; meldt de
  /// zichtbare tekst (hooguit 6000 tekens) en wat het invulde aan "melo".
  static func script(datum: Date?, tijd: String?, personen: Int?, tijdzone: TimeZone = .current) -> String {
    var k = Calendar(identifier: .gregorian); k.timeZone = tijdzone
    let iso = datum.map { d -> String in let c = k.dateComponents([.year, .month, .day], from: d); return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!) } ?? ""
    let dmj = datum.map { d -> String in let c = k.dateComponents([.year, .month, .day], from: d); return String(format: "%02d-%02d-%04d", c.day!, c.month!, c.year!) } ?? ""
    let t = (tijd ?? "").filter { $0.isNumber || $0 == ":" }
    let p = personen.map(String.init) ?? ""
    return """
    (function(){
      if (window.__meloInvul) return; window.__meloInvul = true;
      var D = {iso: "\(iso)", dmj: "\(dmj)", tijd: "\(t)", personen: "\(p)"};
      var klaar = {datum: !D.iso, tijd: !D.tijd, personen: !D.personen};
      function post(m){ try { window.webkit.messageHandlers.melo.postMessage(m); } catch (e) {} }
      function zet(el, v){
        var d = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(el), 'value');
        if (d && d.set) { d.set.call(el, v); } else { el.value = v; }
        el.dispatchEvent(new Event('input', {bubbles: true})); el.dispatchEvent(new Event('change', {bubbles: true}));
      }
      function naam(el){
        var s = [el.getAttribute('aria-label'), el.name, el.id, el.getAttribute('placeholder'), el.getAttribute('data-testid')];
        if (el.labels) { for (var i = 0; i < el.labels.length; i++) s.push(el.labels[i].innerText); }
        return s.filter(Boolean).join(' ').toLowerCase();
      }
      var PERS = /(person|pers\\b|pers\\.|gast|guest|aantal|people|party|covers|personen|personnes|anzahl)/;
      var TIJD = /(tijd|time|uur|hour|heure|uhrzeit|zeit)/;
      var DAG = /(datum|date|dag|day|tag)/;
      function probeer(){
        var velden = document.querySelectorAll('input, select');
        for (var i = 0; i < velden.length; i++) {
          var el = velden[i];
          if (el.disabled || el.readOnly || el.type === 'hidden' || el.type === 'submit' || el.type === 'button') continue;
          var n = naam(el);
          if (/(naam|name|mail|telefoon|phone|tel\\b|adres|address|opmerking|comment|card|kaart|iban)/.test(n) && !PERS.test(n)) continue;
          if (!klaar.datum && el.type === 'date' && !el.value) { zet(el, D.iso); klaar.datum = true; continue; }
          if (!klaar.datum && el.tagName === 'INPUT' && el.type === 'text' && DAG.test(n) && !el.value) { zet(el, D.dmj); klaar.datum = true; continue; }
          if (!klaar.tijd && el.type === 'time' && !el.value) { zet(el, D.tijd); klaar.tijd = true; continue; }
          if (el.tagName === 'SELECT') {
            var o = Array.prototype.slice.call(el.options);
            if (!klaar.personen && PERS.test(n)) {
              var x = o.filter(function(a){ return a.value === D.personen || new RegExp('(^|\\\\D)' + D.personen + '(\\\\D|$)').test(a.text); })[0];
              if (x) { zet(el, x.value); klaar.personen = true; }
              continue;
            }
            if (!klaar.tijd && TIJD.test(n)) {
              var y = o.filter(function(a){ return a.text.indexOf(D.tijd) >= 0 || a.value.indexOf(D.tijd) >= 0; })[0];
              if (y) { zet(el, y.value); klaar.tijd = true; }
              continue;
            }
          }
          if (!klaar.personen && el.type === 'number' && PERS.test(n) && !el.value) { zet(el, D.personen); klaar.personen = true; }
        }
        post({soort: 'ingevuld', datum: klaar.datum && !!D.iso, tijd: klaar.tijd && !!D.tijd, personen: klaar.personen && !!D.personen});
      }
      var vorige = null;
      function tekst(){
        var t = ((document.body && document.body.innerText) || '').slice(0, 6000);
        if (t !== vorige) { vorige = t; post({soort: 'tekst', tekst: t, url: location.href}); }
      }
      var wacht = null;
      function start(){
        new MutationObserver(function(){ clearTimeout(wacht); wacht = setTimeout(function(){ probeer(); tekst(); }, 400); })
          .observe(document.documentElement, {subtree: true, childList: true, characterData: true, attributes: true});
        probeer(); tekst();
      }
      if (document.readyState === 'loading') { document.addEventListener('DOMContentLoaded', start); } else { start(); }
    })();
    """
  }
}
