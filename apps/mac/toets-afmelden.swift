// Toetst AfmeldRegels (Afmelden.swift). Draai: sh toets-afmelden.sh
import Foundation

var goed = 0, fout = 0
func zie(_ naam: String, _ ok: Bool, _ extra: @autoclosure () -> String = "") { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam) \(extra())") } }

@main struct Toets {
  static func main() {
    typealias R = AfmeldRegels
    let https = URL(string: "https://lijst.bol.com/u/abc123")!, mailto = URL(string: "mailto:afmelden@bol.com?subject=unsubscribe")!
    // Koppen lezen
    zie("links: mailto en https", R.links("<mailto:afmelden@bol.com?subject=unsubscribe>, <https://lijst.bol.com/u/abc123>") == [mailto, https])
    zie("links: gevouwen kop", R.links("<mailto:afmelden@bol.com?subject=unsubscribe>,\r\n <https://lijst.bol.com/u/abc123>") == [mailto, https])
    zie("links: rommel en javascript niet", R.links("<javascript:alert(1)>, geen link") == [])
    // Route
    zie("route: één klik met Post-kop", R.route(kop: "<mailto:afmelden@bol.com?subject=unsubscribe>, <https://lijst.bol.com/u/abc123>", post: "List-Unsubscribe=One-Click") == .eenKlik(https))
    zie("route: Post-kop met spaties en hoofdletters", R.route(kop: "<https://lijst.bol.com/u/abc123>", post: "list-unsubscribe = One-Click") == .eenKlik(https))
    zie("route: zonder Post-kop eerst mail", R.route(kop: "<https://lijst.bol.com/u/abc123>, <mailto:afmelden@bol.com?subject=unsubscribe>", post: "") == .mail(mailto))
    zie("route: alleen https zonder Post-kop is een pagina", R.route(kop: "<https://lijst.bol.com/u/abc123>", post: "") == .link(https))
    zie("route: één klik nooit over http", R.route(kop: "<http://x.nl/u>", post: "List-Unsubscribe=One-Click") == .link(URL(string: "http://x.nl/u")!))
    zie("route: lege mailto telt niet", R.route(kop: "<mailto:>", post: "") == .geen)
    zie("route: geen kop", R.route(kop: "", post: "") == .geen)
    // Beschermd
    zie("beschermd: belastingdienst", R.beschermd("noreply@belastingdienst.nl"))
    zie("beschermd: subdomein bank", R.beschermd("nieuws@mail.rabobank.nl"))
    zie("beschermd: gemeente", R.beschermd("info@gemeente.amsterdam"))
    zie("beschermd: bol niet", !R.beschermd("nieuws@bol.com"))
    zie("beschermd: lijkt op ing maar is het niet", !R.beschermd("deals@shopping.nl"))
    // Groeperen
    let kop = "<https://lijst.bol.com/u/abc123>", post = "List-Unsubscribe=One-Click"
    var mails: [R.Mail] = (0..<9).map { R.Mail(id: "b\($0)", afzender: "bol.com <nieuws@bol.com>", dagen: $0 * 3, gelezen: false, kop: kop, post: post) }
    mails += (0..<3).map { R.Mail(id: "n\($0)", afzender: "NRC <redactie@nrc.nl>", dagen: $0, gelezen: $0 == 0, kop: "<mailto:uit@nrc.nl>", post: "") }
    mails.append(R.Mail(id: "s", afzender: "Sanne <sanne@example.nl>", dagen: 1, gelezen: true, kop: "", post: ""))
    mails.append(R.Mail(id: "r", afzender: "Rabobank <nieuws@rabobank.nl>", dagen: 2, gelezen: false, kop: kop, post: post))
    mails.append(R.Mail(id: "B", afzender: "Bol <NIEUWS@bol.com>", dagen: 1, gelezen: true, kop: kop, post: post))
    let g = R.groepeer(mails)
    zie("groeperen: twee afzenders (geen mens, geen bank)", g.map(\.adres) == ["nieuws@bol.com", "redactie@nrc.nl"], "\(g.map(\.adres))")
    zie("groeperen: adres zonder hoofdletters samen", g.first?.aantal == 10 && g.first?.geopend == 1)
    zie("groeperen: jongste mail en route", g.first?.laatste == 0 && g.first?.route == .eenKlik(https))
    zie("groeperen: mailIDs", g.last?.mailIDs.sorted() == ["n0", "n1", "n2"])
    zie("regel: aantal en geopend", R.regel(g[1]) == "3 mails, 1 geopend", R.regel(g[1]))
    // Voorstel uit zichzelf
    let nooit = R.groepeer(mails.filter { $0.id != "B" })
    zie("voorstel: 9 mails, nooit geopend, één klik", R.voorstelbaar(nooit[0]))
    zie("voorstel: wel eens geopend niet", !R.voorstelbaar(g[0]))
    zie("voorstel: alleen mailto niet", !R.voorstelbaar(g[1]))
    // Record uit AppleScript
    let rs = "\u{1E}", us = "\u{1F}"
    let l = R.lees("id1\(us)bol.com <nieuws@bol.com>\(us)4\(us)false\(us)\(kop)\(us)\(post)\(rs)kapot\(us)x\(rs)")
    zie("lees: één goed record, kapot overgeslagen", l.count == 1 && l[0].dagen == 4 && !l[0].gelezen && l[0].post == post)
    // Eén klik echt versturen naar een server op deze Mac (MELO_AFMELD_POORT, toets-afmelden.sh start hem)
    if let poort = ProcessInfo.processInfo.environment["MELO_AFMELD_POORT"] {
      let k = DispatchSemaphore(value: 0)
      var code: Int?, geen: Int? = 1
      // Los van de hoofdthread: die wacht op de semafoor.
      Task.detached {
        code = await R.eenKlik(URL(string: "http://127.0.0.1:\(poort)/u/abc123")!)
        geen = await R.eenKlik(URL(string: "http://127.0.0.1:1/u")!, timeout: 3)
        k.signal()
      }
      k.wait()
      zie("één klik: server krijgt de POST en geeft 200", code == 200, "\(String(describing: code))")
      zie("één klik: geen server geeft nil", geen == nil)
    }
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
