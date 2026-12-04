// Toets voor het schuiven van het gesprek in het vraagvenster: sh toets-vraagscroll.sh. 11 nov: "hz kan ik in dit ding
// niet omhoog scrollen? en wrm begint de message niet met het begin". Het echte venster met de echte views, zonder het model:
// de berichten zet de toets er zelf in, in stukken zoals een antwoord dat binnenkomt. Tijdelijke kluis; het venster opent
// onderaan zoals bij Fn-dicteren en pakt geen toetsen.
import AppKit
import CryptoKit

@main @MainActor struct ToetsVraagScroll {
  static var goed = 0, fout = 0
  static func check(_ ok: Bool, _ naam: String, _ detail: String = "") {
    if ok { goed += 1 } else { fout += 1 }
    print("\(ok ? "✓" : "✗") \(naam)\(detail.isEmpty ? "" : "\n    " + detail)")
  }
  static func slaap(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
  static func alle(_ v: NSView) -> [NSScrollView] { ((v as? NSScrollView).map { [$0] } ?? []) + v.subviews.flatMap(alle) }

  /// `boven`: hoeveel punten van het gesprek boven de rand van het vak staan (0 = het begin van het gesprek is in beeld).
  /// `onder`: hoeveel er nog onder de rand staat (0 = het einde is in beeld).
  static func stand(_ sv: NSScrollView) -> (boven: CGFloat, onder: CGFloat, totaal: CGFloat) {
    let doc = sv.documentView!, zicht = sv.contentView.bounds
    let boven = doc.isFlipped ? zicht.minY : doc.frame.height - zicht.maxY
    return (boven.rounded(), (doc.frame.height - zicht.height - boven).rounded(), doc.frame.height.rounded())
  }

  static func main() async {
    // 1. De regel zelf.
    check(VraagVenster.schuif(zelfGescrold: false, kaartWacht: false, hulplijn: false) == .begin, "gewoon antwoord: het begin bovenaan")
    check(VraagVenster.schuif(zelfGescrold: false, kaartWacht: true, hulplijn: false) == .eind
          && VraagVenster.schuif(zelfGescrold: false, kaartWacht: false, hulplijn: true) == .eind, "een kaart die wacht en de hulplijn: het einde in beeld")
    check(VraagVenster.schuif(zelfGescrold: true, kaartWacht: false, hulplijn: false) == .niets
          && VraagVenster.schuif(zelfGescrold: true, kaartWacht: true, hulplijn: true) == .niets, "wie zelf scrolde, wordt nooit verschoven")

    // 2. Het echte venster.
    let app = NSApplication.shared; app.setActivationPolicy(.accessory)
    let k = SymmetricKey(size: .bits256)
    Kluis.map = FileManager.default.temporaryDirectory.appendingPathComponent("melo-toets-vraagscroll-\(UUID().uuidString)"); Kluis.sleutel = { k }; Kluis.vergeetSleutel = {}
    let vv = VraagVenster.shared
    vv.melo = Melo(geheugen: Geheugen())
    vv.toon(uitBalk: true)
    guard let st = vv.staat else { print("geen vraagvenster"); exit(1) }
    func stuk(_ n: Int) -> String { "**\(n). Stap \(n)**\n- Zet een timer voor een korte pauze na elke vergadering, zo voorkom je uitputting.\n- Kies één moment om echt te luisteren, dat maakt verschil." }
    /// Een antwoord dat binnenkomt: in vier stukken, zoals het model het schrijft.
    func schrijf(_ i: Int, _ tekst: String) async {
      let delen = tekst.components(separatedBy: "\n\n")
      for n in stride(from: max(1, delen.count / 4), through: delen.count, by: max(1, delen.count / 4)) {
        st.chat.msgs[i].text = delen.prefix(n).joined(separator: "\n\n"); await slaap(0.25)
      }
      st.chat.msgs[i].text = tekst; await slaap(0.6)
    }

    st.chat.msgs = [Msg(me: true, text: "Ik heb het te druk, wat kan ik doen?"), Msg(me: false, text: "")]
    await schrijf(1, "Neem vandaag één ding van je lijst af.")
    guard let p = NSApp.windows.first(where: { $0 is VraagPaneel }), let inhoud = p.contentView,
          let sv = alle(inhoud).max(by: { $0.frame.height < $1.frame.height }), sv.documentView != nil else { print("geen gesprek in het venster"); exit(1) }
    var s = stand(sv)
    check(s.boven == 0 && s.onder <= 1, "kort antwoord: alles staat in beeld", "boven \(Int(s.boven)), onder \(Int(s.onder)), totaal \(Int(s.totaal))")

    let lang = "Dit is het begin van het antwoord.\n\n" + (1...9).map(stuk).joined(separator: "\n\n") + "\n\nDit is het einde van het antwoord."
    await schrijf(1, lang)
    s = stand(sv)
    let begin = s.boven
    check(s.totaal > VraagStaat.maxGesprek + 300, "lang antwoord: langer dan het vak", "totaal \(Int(s.totaal))")
    check(begin > 20 && begin < 110 && s.onder > 300, "lang antwoord: het begin van het antwoord staat bovenaan, het einde eronder",
          "boven \(Int(s.boven)), onder \(Int(s.onder))")

    st.chat.msgs[1].text += "\n\nEn nog een regel erbij."; await slaap(0.6)
    s = stand(sv)
    check(abs(s.boven - begin) <= 1, "er komt tekst bij: het begin blijft staan", "boven \(Int(s.boven)), was \(Int(begin))")

    // 3. Zelf scrollen. Een nagemaakte scroll heeft geen plek in het venster, dus macOS kan hem niet zelf naar het gesprek
    // sturen: het venster krijgt hem (zo merkt Melo dat je scrolt) en het gesprek krijgt hem rechtstreeks. Of een echte
    // scroll van trackpad of muis bij het gesprek aankomt, toetst dit dus niet; dat kan alleen met de hand.
    func wiel(_ dy: Int32) -> NSEvent? {
      CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: dy, wheel2: 0, wheel3: 0).flatMap { NSEvent(cgEvent: $0) }
    }
    check(!st.zelfGescrold, "nog niet zelf gescrold")
    for _ in 0..<5 { if let e = wiel(-60) { p.sendEvent(e); sv.scrollWheel(with: e) }; await slaap(0.04) }
    await slaap(0.4)
    let zelf = stand(sv).boven
    check(st.zelfGescrold, "een scroll in het venster telt als zelf scrollen")
    check(abs(zelf - begin) > 50, "scrollen verschuift het gesprek", "boven \(Int(zelf)), was \(Int(begin))")
    st.chat.msgs[1].text += "\n\nNog meer tekst terwijl je leest."; await slaap(0.8)
    s = stand(sv)
    check(abs(s.boven - zelf) <= 1, "er komt tekst bij terwijl je zelf scrolde: je blijft waar je was", "boven \(Int(s.boven)), was \(Int(zelf))")

    // 4. Een volgende vraag: Melo volgt weer, naar het begin van het nieuwe antwoord.
    let vorigTotaal = s.totaal
    st.chat.msgs.append(Msg(me: true, text: "En als het morgen weer zo is?")); st.chat.msgs.append(Msg(me: false, text: "")); await slaap(0.4)
    check(!st.zelfGescrold, "een nieuw bericht: Melo volgt weer")
    await schrijf(3, "Dit is het begin van het tweede antwoord.\n\n" + (1...9).map(stuk).joined(separator: "\n\n"))
    s = stand(sv)
    check(s.boven > vorigTotaal && s.boven < vorigTotaal + 110 && s.onder > 300, "tweede antwoord: het begin daarvan staat bovenaan",
          "boven \(Int(s.boven)), vorig totaal \(Int(vorigTotaal)), onder \(Int(s.onder))")

    // 5. De hulplijn staat achteraan en moet in beeld blijven.
    st.chat.msgs[3].text += "\n\n" + Chat.care; await slaap(0.8)
    s = stand(sv)
    check(s.onder <= 1, "antwoord met de hulplijn: het einde (de hulplijn) staat in beeld", "onder \(Int(s.onder))")

    vv.sluit()
    try? FileManager.default.removeItem(at: Kluis.map)
    print("toets-vraagscroll: \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
