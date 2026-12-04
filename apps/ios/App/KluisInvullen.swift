// Inloggen met de kluis in Melo's browser (15 nov 2026, proef webklusjes; KLUIS-ONTWERP.md). iPhone (28 nov, stap 12-ios): gelijk
// aan melo-mac KluisInvullen.swift; de browser staat hier in beeld (WebLiveBlad).
// De code vult in, nooit het model. Melo vult alleen in als al deze dingen waar zijn, gecontroleerd in één stap in Melo's eigen
// JavaScript-wereld (.defaultClient), zodat de pagina er niet tussen kan wisselen (review 15 nov, H3):
//   1. de pagina staat op de exacte origin van de login (of een origin die jij aanvinkte); niet op een site die erop lijkt;
//   2. het hoofdframe, geen iframe; een echt, zichtbaar wachtwoordveld (type=password), en maar één (geen registratie of wijzigen);
//   3. het formulier stuurt naar dezelfde site of een inlogdienst die jij noemde; zonder formulier alleen een knop "Inloggen";
//   4. jouw eigen woorden vragen erom, of jouw schema (Inlogkluis.magInloggen, in Factuurhaler).
// Het wachtwoord gaat als argument mee (nooit in de code geplakt), komt niet terug, en staat in geen enkel log.
// Ook hier: "Bewaar deze login in de kluis?" na jouw eigen inloggen (KluisVanger).
import Foundation
import WebKit

extension Webzandbak {
  /// Gedeelde hulpjes voor de scripts hieronder. Ze gebruiken de functies van de browser zelf, niet die van de pagina.
  static let kluisHulp = #"""
  const typeVan = e => Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'type').get.call(e);
  const formVan = e => Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'form').get.call(e);
  const waardeVan = e => Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').get.call(e);
  const attr = (el, k) => Element.prototype.getAttribute.call(el, k);
  const alle = (r, s) => [...(r === document ? Document.prototype.querySelectorAll.call(document, s) : Element.prototype.querySelectorAll.call(r, s))];
  const zicht = el => { const r = Element.prototype.getBoundingClientRect.call(el); const s = getComputedStyle(el);
    return r.width > 0 && r.height > 0 && s.visibility !== 'hidden' && s.display !== 'none' && s.opacity !== '0'; };
  const naarOrigin = a => { try { const u = new URL(a, document.baseURI); return u.protocol + '//' + u.host } catch (x) { return null } };
  const voor = (a, b) => (Node.prototype.compareDocumentPosition.call(a, b) & Node.DOCUMENT_POSITION_FOLLOWING) !== 0;
  const tekstveld = e => ['text', 'email', 'tel'].includes(typeVan(e));
  const isGebruiker = e => tekstveld(e) && /user|mail|login|account|gebruiker|klant|benutzer|identifier|nummer|number/.test(
    [attr(e, 'autocomplete'), attr(e, 'name'), attr(e, 'id'), attr(e, 'aria-label'), attr(e, 'placeholder')].join(' ').toLowerCase());
  const knopLabel = b => { let t = ''; try { t = Object.getOwnPropertyDescriptor(HTMLElement.prototype, 'innerText').get.call(b) } catch (x) {}
    return (t || attr(b, 'value') || attr(b, 'aria-label') || '').normalize('NFKC').replace(/\s+/g, ' ').trim().toLowerCase(); };
  """#

  /// Uitkomst van één invulstap. `volgende`: alleen de gebruikersnaam (inloggen in twee stappen), daarna nog een keer.
  enum Invulstap: Equatable, Sendable { case ingevuld, volgende, nee(String) }

  /// Vult gebruikersnaam en wachtwoord in en drukt op de inlogknop. Wie dit aanroept, heeft Inlogkluis.magInloggen al gevraagd.
  func vulLoginIn(_ l: KluisLogin, wachtwoord: Geheim) async throws -> Invulstap {
    // Eerst in Swift: de adresbalk die er niet is. Daarna nog eens in de pagina zelf, in dezelfde stap als het invullen.
    guard let u = web.url, let o = Inlogkluis.origin(u, toetsSchema: toetsSchema), l.origins.contains(o) else { return .nee("andere site") }
    let js = Self.kluisHulp + #"""
    const hier = location.protocol + '//' + location.host;
    if (!origins.includes(hier)) return 'andere site';
    if (window.top !== window) return 'frame';
    const velden = alle(document, 'input').filter(zicht);
    const ww = velden.filter(e => typeVan(e) === 'password');
    if (ww.length > 1) return 'meerdere wachtwoordvelden';
    const p = ww[0] || null;
    // Een verborgen wachtwoordveld (zonder zichtbaar): niets invullen, ook de naam niet.
    if (!p && alle(document, 'input').some(e => typeVan(e) === 'password')) return 'geen zichtbaar wachtwoordveld';
    let g = null;
    if (p) {
      const f = formVan(p);
      const ervoor = velden.filter(e => e !== p && (f ? formVan(e) === f : true) && voor(e, p));
      g = ervoor.filter(isGebruiker).pop() || ervoor.filter(tekstveld).pop() || null;
    } else {
      const kand = velden.filter(isGebruiker);
      if (kand.length !== 1) return 'geen inlogveld';
      g = kand[0];
    }
    // Een nieuw wachtwoord (registreren, wijzigen): nooit.
    if (p && /new-password/.test((attr(p, 'autocomplete') || '').toLowerCase())) return 'nieuw wachtwoord';
    const f = p ? formVan(p) : formVan(g);
    if (f) {
      const o = naarOrigin(attr(f, 'action') || document.baseURI);
      if (!origins.includes(o) && !diensten.includes(o)) return 'formulier stuurt naar ' + o;
      // Met een wachtwoord: alleen versturen met POST (anders staat het in het adres).
      if (p && (attr(f, 'method') || 'get').toLowerCase() !== 'post') return 'formulier zonder post';
      // Alleen een inlogformulier: naam, wachtwoord en hooguit vinkjes. Een formulier dat ook iets anders vraagt (nieuw e-mailadres,
      // rekeningnummer) is een bevestiging met je wachtwoord, geen inloggen (review 15 nov, H4).
      const extra = alle(f, 'input,select,textarea').filter(zicht).filter(e => e !== p && e !== g &&
        !(e instanceof HTMLInputElement && ['checkbox', 'submit', 'button', 'image', 'hidden', 'reset'].includes(typeVan(e))));
      if (extra.length > 0) return 'extra velden in het formulier';
    }
    const inlogWoord = /^(inloggen|log in|login|aanmelden|sign in|signin|anmelden|einloggen|volgende|next|doorgaan|continue|verder|weiter)$/;
    // Altijd een knop die echt zo heet; in het formulier als dat er is (bekende grens in het ontwerp). Nooit "de eerste knop":
    // dat is vaak "toon wachtwoord" of "wachtwoord vergeten".
    const kandidaten = f ? alle(f, 'button,input[type=submit],input[type=image]').filter(e => e instanceof HTMLInputElement ||
      ['', 'submit'].includes((attr(e, 'type') || '').toLowerCase())) : alle(document, 'button,[role=button],input[type=submit]');
    const knop = kandidaten.filter(zicht).find(b => inlogWoord.test(knopLabel(b))) || null;
    if (!knop) return 'geen knop';
    if (attr(knop, 'formaction')) {
      const o = naarOrigin(attr(knop, 'formaction'));
      if (!origins.includes(o) && !diensten.includes(o)) return 'knop stuurt naar ' + o;
    }
    const zet = (e, v) => { e.focus(); Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(e, v);
      e.dispatchEvent(new Event('input', {bubbles: true})); e.dispatchEvent(new Event('change', {bubbles: true})); };
    if (g && gebruiker && waardeVan(g) !== gebruiker) zet(g, gebruiker);
    if (p) zet(p, wachtwoord);
    knop.click();
    return p ? 'ok' : 'volgende';
    """#
    klikMoment = Date()
    // De enige plek waar het wachtwoord uit het Geheim komt: als argument voor het veld, nooit in de code geplakt of gelogd.
    let uit = try await web.callAsyncJavaScript(js, arguments: ["origins": l.origins, "diensten": l.inlogdiensten, "gebruiker": l.gebruiker, "wachtwoord": wachtwoord.onthul()],
                                                in: nil, contentWorld: .defaultClient) as? String
    try? await Task.sleep(for: .seconds(2))
    switch uit {
    case "ok": return .ingevuld
    case "volgende": return .volgende
    default: return .nee(uit ?? "?")
    }
  }

  /// Staat er een veld voor een code uit een authenticator-app (of zes losse vakjes)?
  func heeftCodeveld() async -> Bool {
    let js = Self.kluisHulp + #"""
    return velden().length > 0;
    function velden() {
      const v = alle(document, 'input').filter(zicht).filter(e => ['text', 'tel', 'number'].includes(typeVan(e)));
      const een = v.filter(e => /one-time-code|otp|totp|2fa|mfa|verificat|token|authenticat|\bcode\b/.test(
        [attr(e, 'autocomplete'), attr(e, 'name'), attr(e, 'id'), attr(e, 'aria-label'), attr(e, 'placeholder'), attr(e, 'inputmode')].join(' ').toLowerCase()));
      if (een.length === 1) return een;
      const los = v.filter(e => attr(e, 'maxlength') === '1');
      return los.length >= 6 && los.length <= 8 ? los : [];
    }
    """#
    return (try? await web.callAsyncJavaScript(js, arguments: [:], in: nil, contentWorld: .defaultClient) as? Bool) == true
  }

  /// De code invullen, alleen op dezelfde origin als de login, direct na een gelukte eerste stap.
  func vulCodeIn(_ l: KluisLogin, code: String) async throws -> Invulstap {
    guard let u = web.url, let o = Inlogkluis.origin(u, toetsSchema: toetsSchema), l.origins.contains(o) else { return .nee("andere site") }
    let js = Self.kluisHulp + #"""
    const hier = location.protocol + '//' + location.host;
    if (!origins.includes(hier)) return 'andere site';
    if (window.top !== window) return 'frame';
    const v = alle(document, 'input').filter(zicht).filter(e => ['text', 'tel', 'number'].includes(typeVan(e)));
    const een = v.filter(e => /one-time-code|otp|totp|2fa|mfa|verificat|token|authenticat|\bcode\b/.test(
      [attr(e, 'autocomplete'), attr(e, 'name'), attr(e, 'id'), attr(e, 'aria-label'), attr(e, 'placeholder'), attr(e, 'inputmode')].join(' ').toLowerCase()));
    const los = v.filter(e => attr(e, 'maxlength') === '1');
    const zet = (e, s) => { e.focus(); Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(e, s);
      e.dispatchEvent(new Event('input', {bubbles: true})); e.dispatchEvent(new Event('change', {bubbles: true})); };
    let velden = null;
    if (een.length === 1) velden = een;
    else if (los.length === code.length) velden = los;
    else return 'geen codeveld';
    const veld = velden[velden.length - 1];
    const f = formVan(veld);
    // Eerst kijken waar het heen gaat, dan pas invullen (review 15 nov, L10).
    if (f) {
      const o = naarOrigin(attr(f, 'action') || document.baseURI);
      if (!origins.includes(o) && !diensten.includes(o)) return 'formulier stuurt naar ' + o;
    }
    if (velden.length === 1) zet(veld, code); else velden.forEach((e, i) => zet(e, code[i]));
    if (f) {
      const knop = alle(f, 'button,input[type=submit]').filter(zicht).find(b => b.tagName !== 'BUTTON' || ['', 'submit'].includes((attr(b, 'type') || '').toLowerCase()));
      if (knop) knop.click(); else HTMLFormElement.prototype.requestSubmit.call(f);
    } else {
      const knop = alle(document, 'button,[role=button]').filter(zicht).find(b => /^(verifieer|controleer|bevestig|doorgaan|volgende|verify|continue|submit|next|inloggen|log in|sign in|bestätigen|weiter)$/.test(knopLabel(b)));
      if (!knop) return 'geen knop';
      knop.click();
    }
    return 'ok';
    """#
    klikMoment = Date()
    let uit = try await web.callAsyncJavaScript(js, arguments: ["origins": l.origins, "diensten": l.inlogdiensten, "code": code], in: nil, contentWorld: .defaultClient) as? String
    try? await Task.sleep(for: .seconds(2))
    return uit == "ok" ? .ingevuld : .nee(uit ?? "?")
  }

  /// Na een klus met de kluis: sessiecookies zonder vervaldatum weg; "onthoud mij"-cookies blijven (review 15 nov, M3).
  func wisSessiecookies() async {
    let winkel = web.configuration.websiteDataStore.httpCookieStore
    for c in await winkel.allCookies() where c.isSessionOnly { await winkel.deleteCookie(c) }
  }
}

// MARK: - "Bewaar deze login in de kluis?"

/// Luistert in Melo's eigen JS-wereld naar jouw inloggen in het inlogvenster (versturen, Enter, een klik op een knop), en onthoudt
/// gebruikersnaam en wachtwoord in het geheugen tot het venster dicht gaat. De pagina kan dit script niet zien of aanroepen.
@MainActor final class KluisVanger: NSObject, WKScriptMessageHandler {
  /// Het wachtwoord als Geheim (Poort.swift): print of beschrijving toont "•••".
  struct Vangst: Equatable { var origin: String; var gebruiker: String; var wachtwoord: Geheim }
  static let naam = "meloVang"
  private(set) var vangst: Vangst?
  private var gebruikerPerOrigin: [String: String] = [:]
  private weak var web: WKWebView?

  static let script = Webzandbak.kluisHulp + #"""
  // Alleen velden waarin jij echt typte, plakte of AutoFill gebruikte (isTrusted): een script van de pagina dat zelf iets invult
  // en verstuurt, telt niet (review 15 nov, M6).
  const getypt = new WeakSet();
  document.addEventListener('input', e => { if (e.isTrusted && e.target) getypt.add(e.target); }, true);
  const stuur = () => {
    const velden = alle(document, 'input').filter(zicht);
    const ww = velden.filter(e => typeVan(e) === 'password' && waardeVan(e) && getypt.has(e));
    if (ww.length > 1) return;
    if (ww.length === 0) {
      const g = velden.filter(e => isGebruiker(e) && waardeVan(e) && getypt.has(e));
      if (g.length === 1) window.webkit.messageHandlers.meloVang.postMessage({gebruiker: waardeVan(g[0]), wachtwoord: ''});
      return;
    }
    const p = ww[0], f = formVan(p);
    const ervoor = velden.filter(e => e !== p && (f ? formVan(e) === f : true) && voor(e, p) && waardeVan(e));
    const g = ervoor.filter(isGebruiker).pop() || ervoor.filter(tekstveld).pop() || null;
    window.webkit.messageHandlers.meloVang.postMessage({gebruiker: g ? waardeVan(g) : '', wachtwoord: waardeVan(p)});
  };
  document.addEventListener('submit', stuur, true);
  document.addEventListener('keydown', e => { if (e.isTrusted && e.key === 'Enter') stuur(); }, true);
  document.addEventListener('click', e => { const t = e.target; if (e.isTrusted && t && t.closest && t.closest('button,input[type=submit],[role=button]')) stuur(); }, true);
  """#

  func zetAan(_ w: WKWebView) {
    web = w
    let c = w.configuration.userContentController
    c.add(self, contentWorld: .defaultClient, name: Self.naam)
    c.addUserScript(WKUserScript(source: "(() => {" + Self.script + "})();", injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient))
  }

  /// Na het inlogvenster: alles weg uit de browser en uit het geheugen (de vangst geef je eerst door).
  func zetUit() -> Vangst? {
    if let c = web?.configuration.userContentController {
      c.removeScriptMessageHandler(forName: Self.naam, contentWorld: .defaultClient)
      c.removeAllUserScripts()
    }
    let v = vangst; vangst = nil; gebruikerPerOrigin = [:]
    return v
  }

  func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
    guard m.frameInfo.isMainFrame, let d = m.body as? [String: Any],
          let g = d["gebruiker"] as? String, let w = d["wachtwoord"] as? String else { return }
    let so = m.frameInfo.securityOrigin
    let o = so.port == 0 || (so.protocol == "https" && so.port == 443) ? "\(so.protocol)://\(so.host)" : "\(so.protocol)://\(so.host):\(so.port)"
    // Alleen echte https-pagina's (in de toets ook het toetsschema).
    guard so.protocol == "https" || so.protocol == Inlogkluis.toetsSchema else { return }
    if w.isEmpty { if !g.isEmpty { gebruikerPerOrigin[o] = String(g.prefix(200)) }; return }
    guard w.count <= 512 else { return }
    vangst = Vangst(origin: o, gebruiker: g.isEmpty ? (gebruikerPerOrigin[o] ?? "") : String(g.prefix(200)), wachtwoord: Geheim(w))
  }
}
