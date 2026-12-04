// Toets voor de scripts van de kassa (Gedeeld/Kaartbetalen.swift, Kassascript; review van de betaalcode 29 nov, punt 2 en 4).
// Draait de echte scripts op de Mac in een WKWebView zonder scherm, met nep-kassa's onder melotoets://. Geen internet, geen
// Sleutelhanger; een nepkaart in het geheugen. Print nooit kaartgegevens. sh toets-kassascript.sh
import Foundation
import AppKit
import WebKit

nonisolated(unsafe) var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String, _ kreeg: String = "") {
  let k = kreeg.replacingOccurrences(of: "4242", with: "••••")
  if ok { goed += 1; print("✓ " + naam) } else { fout += 1; print("✗ " + naam + (k.isEmpty ? "" : " (kreeg: \(k))")) }
}

final class Nepkassa: NSObject, WKURLSchemeHandler {
  func webView(_ w: WKWebView, start t: WKURLSchemeTask) {
    let u = t.request.url!
    let extra: String = switch u.host() ?? "" {
      case "rechts.test": "<input name='cardnumber2' style='position:absolute;left:calc(100vw + 300px);top:10px;width:120px;height:20px'>"
      case "links.test": "<input name='cardnumber2' style='position:absolute;left:-200px;top:10px;width:120px;height:20px'>"
      case "onder.test": "<input name='cardnumber2' style='position:fixed;left:10px;top:150vh;width:120px;height:20px'>"
      case "verstopt.test": "<input type='hidden' name='cc-extra'>"
      // Nacontrole 29 nov: half over de rechter- of onderrand telt ook niet.
      case "halfrechts.test": "<input name='cardnumber2' style='position:fixed;left:calc(100vw - 50px);top:10px;width:120px;height:20px'>"
      case "halfonder.test": "<input name='cardnumber2' style='position:fixed;left:10px;top:calc(100vh - 10px);width:120px;height:20px'>"
      default: ""
    }
    // Een lange pagina: het kaartnummer staat onder de vouw (moet in beeld geschoven worden, en telt dan gewoon).
    let html = "<html><body><div style='height:2000px'>Je bestelling</div><p>Totaal: € 24,99</p><form><input autocomplete='cc-number' style='width:200px;height:24px'><input autocomplete='cc-exp' style='width:80px;height:24px'><input autocomplete='cc-csc' style='width:60px;height:24px'><input autocomplete='cc-name' style='width:200px;height:24px'>\(extra)<button>Betaal nu</button></form></body></html>"
    t.didReceive(HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/html; charset=utf-8"])!)
    t.didReceive(Data(html.utf8)); t.didFinish()
  }
  func webView(_ w: WKWebView, stop t: WKURLSchemeTask) {}
}

final class Laden: NSObject, WKNavigationDelegate {
  var klaar: CheckedContinuation<Void, Never>?
  func webView(_ w: WKWebView, didFinish n: WKNavigation!) { klaar?.resume(); klaar = nil }
  func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { klaar?.resume(); klaar = nil }
}

@main struct ToetsKassascript {
  @MainActor static func main() async {
    NSApplication.shared.setActivationPolicy(.prohibited)
    let kassa = Nepkassa(), laden = Laden()
    let c = WKWebViewConfiguration(); c.setURLSchemeHandler(kassa, forURLScheme: "melotoets"); c.websiteDataStore = .nonPersistent()
    let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), configuration: c)
    web.navigationDelegate = laden
    func open(_ host: String) async {
      await withCheckedContinuation { (k: CheckedContinuation<Void, Never>) in laden.klaar = k; web.load(URLRequest(url: URL(string: "melotoets://\(host)/kassa")!)) }
    }
    func invul(_ host: String, domein: String) async -> (String, String) {
      await open(host)
      let args: [String: Any] = ["nummer": "4242424242424242", "maand": "12", "jaar2": "30", "jaar4": "2030", "naam": "J. Toets", "toets": "melotoets", "domein": domein]
      let r = (try? await web.callAsyncJavaScript(Kassascript.invul, arguments: args, in: nil, contentWorld: .defaultClient) as? String) ?? "fout"
      let w = (try? await web.evaluateJavaScript("document.querySelector('[autocomplete=cc-number]').value") as? String) ?? "?"
      return (r, w)
    }
    // Punt 2: het script vult alleen in op precies het domein van je tik.
    let goedDomein = await invul("shop.test", domein: "shop.test")
    check(goedDomein.0 == "ok" && goedDomein.1.count == 16, "eigen domein: kaart ingevuld (ook onder de vouw)", goedDomein.0)
    let ander = await invul("shop.test", domein: "andere.test")
    check(ander.0 == "ander domein" && ander.1 == "", "ander domein dan je tik: niets ingevuld", ander.0)
    let sub = await invul("pay.shop.test", domein: "shop.test")
    check(sub.0 == "ander domein" && sub.1 == "", "een subdomein is ook een ander domein", sub.0)
    // Punt 4: kaartvelden net buiten het venster (rechts, links, onder) of verborgen: niets.
    for h in ["rechts.test", "links.test", "onder.test", "verstopt.test", "halfrechts.test", "halfonder.test"] {
      let r = await invul(h, domein: h)
      check(r.0 == "verborgen veld" && r.1 == "", "kaartveld buiten beeld of verborgen (\(h)): niets ingevuld", r.0)
    }
    // Het leesscript ziet hetzelfde.
    await open("rechts.test")
    let p = (try? await web.callAsyncJavaScript(Kassascript.lees, arguments: [:], in: nil, contentWorld: .defaultClient) as? [String: Any]) ?? [:]
    check(p["verborgen"] as? Bool == true, "lezen: veld rechts buiten het venster telt als verborgen")
    await open("shop.test")
    let q = (try? await web.callAsyncJavaScript(Kassascript.lees, arguments: [:], in: nil, contentWorld: .defaultClient) as? [String: Any]) ?? [:]
    check(q["verborgen"] as? Bool == false, "lezen: een gewone kassa heeft geen verborgen velden")

    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
