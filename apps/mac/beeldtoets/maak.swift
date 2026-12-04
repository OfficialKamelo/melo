// Tekent de vaste toetsset voor "afbeeldingen lezen" (22 okt 2026: "train de ai dat het afbeeldingen altijd goed kan
// lezen"): 26 screenshots en foto's met tekst, in het Nederlands, Engels en Duits. Alles verzonnen, geen echte mensen.
// Wat er bij elke afbeelding gevraagd wordt en wat in het antwoord moet staan: vragen.json. Gebruik: meet-beelden.sh.
//   swift beeldtoets/maak.swift <uitmap>
import AppKit
import CoreImage

let uit = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".toets/beelden")
try? FileManager.default.createDirectory(at: uit, withIntermediateDirectories: true)

struct Doek {
  let w: Int, h: Int
  let rep: NSBitmapImageRep
  init(_ w: Int, _ h: Int, _ achter: NSColor) {
    self.w = w; self.h = h
    rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                           isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    achter.setFill(); NSRect(x: 0, y: 0, width: w, height: h).fill()
  }
  /// Tekst met de bovenkant op y (van boven gerekend).
  func tekst(_ s: String, _ x: CGFloat, _ y: CGFloat, _ grootte: CGFloat, _ kleur: NSColor = .black, vet: Bool = false, breed: CGFloat = 0) {
    let f = vet ? NSFont.boldSystemFont(ofSize: grootte) : NSFont.systemFont(ofSize: grootte)
    let a: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: kleur]
    let b = breed > 0 ? breed : CGFloat(w) - x - 20
    let r = (s as NSString).boundingRect(with: NSSize(width: b, height: 2000), options: [.usesLineFragmentOrigin], attributes: a)
    (s as NSString).draw(with: NSRect(x: x, y: CGFloat(h) - y - r.height, width: b, height: r.height), options: [.usesLineFragmentOrigin], attributes: a)
  }
  func vak(_ x: CGFloat, _ y: CGFloat, _ bw: CGFloat, _ bh: CGFloat, _ kleur: NSColor, rond: CGFloat = 18) {
    kleur.setFill(); NSBezierPath(roundedRect: NSRect(x: x, y: CGFloat(h) - y - bh, width: bw, height: bh), xRadius: rond, yRadius: rond).fill()
  }
  /// Een chatballon: links (de ander) of rechts (jij).
  func ballon(_ s: String, _ y: CGFloat, rechts: Bool, kleur: NSColor, tekstKleur: NSColor = .black, grootte: CGFloat = 34) {
    let a: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: grootte)]
    let r = (s as NSString).boundingRect(with: NSSize(width: CGFloat(w) * 0.62, height: 2000), options: [.usesLineFragmentOrigin], attributes: a)
    let bw = r.width + 48, bh = r.height + 32
    let x = rechts ? CGFloat(w) - bw - 40 : 40
    vak(x, y, bw, bh, kleur, rond: 30)
    tekst(s, x + 24, y + 16, grootte, tekstKleur, breed: r.width + 4)
  }
  func klaar(_ naam: String) {
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: uit.appendingPathComponent(naam + ".png"))
  }
}

let grijs = NSColor(white: 0.92, alpha: 1), groen = NSColor(red: 0.86, green: 0.97, blue: 0.78, alpha: 1)
let blauw = NSColor(red: 0.04, green: 0.52, blue: 1, alpha: 1)

// 1. Een som (huiswerk)
do { let d = Doek(1179, 900, .white); d.tekst("Wiskunde, opgave 4", 80, 120, 36, vet: true); d.tekst("Los op: 3x + 7 = 22", 80, 210, 44); d.tekst("Laat je berekening zien.", 80, 300, 44); d.klaar("01-som") }
// 2. Kwadratische vergelijking met exponent
do { let d = Doek(1179, 900, .white); d.tekst("Hoofdstuk 6: kwadratische vergelijkingen", 80, 120, 36, vet: true); d.tekst("Opgave 12. Los op:", 80, 210, 44); d.tekst("x² − 5x + 6 = 0", 80, 300, 44); d.klaar("02-kwadratisch") }
// 3. Kassabon (twee kolommen)
do { let d = Doek(800, 1200, NSColor(white: 0.98, alpha: 1))
  d.tekst("SUPERMARKT DE HOEK", 120, 80, 40, vet: true); d.tekst("Dorpsstraat 1, Ergenshuizen", 150, 140, 26)
  for (i, (a, b)) in [("Melk halfvol", "1,29"), ("Volkorenbrood", "2,49"), ("Jonge kaas", "4,99"), ("Appels 1 kg", "2,15")].enumerated() {
    d.tekst(a, 80, 260 + CGFloat(i) * 70, 34); d.tekst(b, 600, 260 + CGFloat(i) * 70, 34)
  }
  d.tekst("TOTAAL", 80, 600, 38, vet: true); d.tekst("10,92", 600, 600, 38, vet: true); d.tekst("Pin  22-10-2026  14:32", 80, 700, 28); d.klaar("03-kassabon") }
// 4. Appgesprek (ballonnen links en rechts)
do { let d = Doek(1179, 1500, NSColor(red: 0.93, green: 0.90, blue: 0.85, alpha: 1))
  d.vak(0, 0, 1179, 150, NSColor(white: 0.97, alpha: 1), rond: 0); d.tekst("Sanne", 500, 60, 40, vet: true)
  d.ballon("Hoi! Zullen we zaterdag om 14:00 bij het station afspreken?", 220, rechts: false, kleur: .white)
  d.ballon("Prima, tot dan!", 420, rechts: true, kleur: groen)
  d.ballon("Neem jij de kaartjes mee?", 560, rechts: false, kleur: .white); d.klaar("04-appgesprek") }
// 5. Menukaart
do { let d = Doek(900, 1300, NSColor(red: 0.99, green: 0.97, blue: 0.92, alpha: 1))
  d.tekst("Café de Linde", 260, 80, 52, vet: true); d.tekst("Lunchkaart", 340, 170, 34)
  for (i, (a, b)) in [("Soep van de dag", "€ 6,50"), ("Pasta pesto", "€ 14,00"), ("Tosti ham-kaas", "€ 5,75"), ("Tiramisu", "€ 7,25")].enumerated() {
    d.tekst(a, 90, 300 + CGFloat(i) * 110, 38); d.tekst(b, 650, 300 + CGFloat(i) * 110, 38)
  }
  d.klaar("05-menu") }
// 6. Screenshot van een AI-chat
do { let d = Doek(1179, 1300, .white)
  d.ballon("Wat is de hoofdstad van Australië?", 120, rechts: true, kleur: grijs)
  d.tekst("De hoofdstad van Australië is Canberra, niet Sydney. Canberra werd gekozen als compromis tussen Sydney en Melbourne.", 60, 300, 36)
  d.klaar("06-ai-chat") }
// 7. Screenshot van Melo zelf (zoals die van de maker: zoekresultaten, een vraag, een antwoord)
do { let d = Doek(1600, 900, .white)
  d.tekst("…en toepassingen in de toekomst.", 200, 40, 26)
  d.tekst("Gezocht: ai werking", 200, 110, 26, .gray)
  for (i, t) in ["Kunstmatige intelligentie", "AI-effect", "Verordening Kunstmatige Intelligentie"].enumerated() { d.tekst(t, 200, 160 + CGFloat(i) * 45, 26, blauw) }
  d.ballon("kan je een presentatie maken?", 360, rechts: true, kleur: grijs, grootte: 28)
  d.tekst("Er is geen onbekende in de som. Je kunt de formule als volgt schrijven:", 200, 500, 28)
  d.tekst("3*a + 7 = 22", 200, 570, 28); d.tekst("Om de waarde van a te vinden, moet je de som oplossen.", 200, 640, 28)
  d.vak(160, 760, 1280, 80, NSColor(white: 0.97, alpha: 1)); d.tekst("Vraag maar", 200, 780, 28, .gray); d.klaar("07-melo-scherm") }
// 8. Staafgrafiek
do { let d = Doek(1200, 900, .white); d.tekst("Omzet per kwartaal 2026 (× € 1000)", 120, 60, 38, vet: true)
  for (i, (k, v)) in [("Q1", 120), ("Q2", 150), ("Q3", 90), ("Q4", 200)].enumerated() {
    let x = 180 + CGFloat(i) * 230, hoog = CGFloat(v) * 2.6
    d.vak(x, 760 - hoog, 140, hoog, blauw, rond: 6); d.tekst("\(v)", x + 40, 760 - hoog - 50, 30); d.tekst(k, x + 45, 780, 32, vet: true)
  }
  d.klaar("08-grafiek") }
// 9. Foto van een bord (scheef, op een gekleurde muur)
do { let d = Doek(1200, 900, NSColor(red: 0.55, green: 0.42, blue: 0.33, alpha: 1))
  let ctx = NSGraphicsContext.current!.cgContext
  ctx.translateBy(x: 600, y: 450); ctx.rotate(by: 0.05); ctx.translateBy(x: -600, y: -450)
  d.vak(220, 250, 760, 380, NSColor(red: 0.97, green: 0.94, blue: 0.62, alpha: 1), rond: 8)
  d.tekst("GESLOTEN", 400, 310, 70, .red, vet: true); d.tekst("wegens verbouwing", 350, 420, 46); d.tekst("tot 1 november", 400, 500, 46)
  d.klaar("09-bord") }
// 10. Agenda
do { let d = Doek(1179, 1200, .white); d.tekst("Deze week", 60, 80, 48, vet: true)
  for (i, (dag, wat)) in [("Maandag", "09:00  Werkoverleg"), ("Dinsdag", "10:30  Tandarts"), ("Donderdag", "19:00  Sporten met Noor")].enumerated() {
    d.tekst(dag, 60, 220 + CGFloat(i) * 160, 34, .gray); d.tekst(wat, 60, 270 + CGFloat(i) * 160, 40)
  }
  d.klaar("10-agenda") }
// 11. Brief van de gemeente
do { let d = Doek(1000, 1300, .white); d.tekst("Gemeente Ergenshuizen", 60, 60, 40, vet: true)
  d.tekst("Aanslag gemeentelijke belastingen 2026", 60, 180, 32, vet: true)
  d.tekst("Het totale bedrag van deze aanslag is € 245,00. Betaal dit bedrag vóór 30 november 2026 op rekening NL00 BANK 0000 0000 00 onder vermelding van het aanslagnummer.", 60, 260, 30)
  d.klaar("11-brief") }
// 12. Doosje medicijn
do { let d = Doek(1100, 800, NSColor(red: 0.93, green: 0.96, blue: 1, alpha: 1)); d.tekst("Paracetamol 500 mg", 80, 100, 56, vet: true)
  d.tekst("Volwassenen: 1 à 2 tabletten per keer, maximaal 6 tabletten per dag.", 80, 260, 36); d.tekst("Niet langer dan 3 dagen gebruiken zonder advies van een arts.", 80, 420, 32)
  d.klaar("12-medicijn") }
// 13. Foto zonder tekst (lucht, zee, zon)
do { let d = Doek(1200, 900, NSColor(red: 0.53, green: 0.78, blue: 0.96, alpha: 1))
  d.vak(0, 560, 1200, 340, NSColor(red: 0.1, green: 0.35, blue: 0.6, alpha: 1), rond: 0)
  NSColor(red: 1, green: 0.85, blue: 0.2, alpha: 1).setFill(); NSBezierPath(ovalIn: NSRect(x: 820, y: 560, width: 180, height: 180)).fill()
  d.klaar("13-foto-zee") }
// 14. Receipt (English)
do { let d = Doek(800, 1100, NSColor(white: 0.98, alpha: 1)); d.tekst("CORNER CAFE", 240, 80, 40, vet: true)
  for (i, (a, b)) in [("Coffee", "3.50"), ("Bagel", "2.75")].enumerated() { d.tekst(a, 80, 240 + CGFloat(i) * 70, 34); d.tekst(b, 600, 240 + CGFloat(i) * 70, 34) }
  d.tekst("TOTAL", 80, 420, 38, vet: true); d.tekst("6.25", 600, 420, 38, vet: true); d.klaar("14-receipt-en") }
// 15. Message (English)
do { let d = Doek(1179, 1000, .white); d.tekst("Team chat", 60, 60, 40, vet: true)
  d.ballon("Heads up: the meeting moved to Friday at 9am, room B.", 200, rechts: false, kleur: grijs); d.klaar("15-message-en") }
// 16. Math (English)
do { let d = Doek(1179, 700, .white); d.tekst("Homework, exercise 2", 80, 120, 36, vet: true); d.tekst("Solve: 2x − 4 = 10", 80, 220, 44); d.klaar("16-math-en") }
// 17. Error screenshot (English)
do { let d = Doek(1300, 800, NSColor(white: 0.96, alpha: 1)); d.tekst("404", 520, 200, 120, .gray, vet: true)
  d.tekst("Page not found", 470, 380, 48); d.tekst("The page you are looking for doesn't exist or has been moved.", 230, 470, 30, .gray); d.klaar("17-error-en") }
// 18. Rechnung (Deutsch)
do { let d = Doek(800, 1000, NSColor(white: 0.98, alpha: 1)); d.tekst("BÄCKEREI SONNE", 200, 80, 40, vet: true)
  for (i, (a, b)) in [("Brot", "2,20"), ("Milch", "1,10")].enumerated() { d.tekst(a, 80, 240 + CGFloat(i) * 70, 34); d.tekst(b, 600, 240 + CGFloat(i) * 70, 34) }
  d.tekst("SUMME", 80, 420, 38, vet: true); d.tekst("3,30", 600, 420, 38, vet: true); d.klaar("18-rechnung-de") }
// 19. Nachricht (Deutsch)
do { let d = Doek(1179, 900, NSColor(red: 0.93, green: 0.90, blue: 0.85, alpha: 1))
  d.ballon("Treffen wir uns morgen um 18 Uhr am Bahnhof?", 200, rechts: false, kleur: .white); d.klaar("19-nachricht-de") }
// 20. Melding in donkere modus
do { let d = Doek(1179, 700, NSColor(white: 0.08, alpha: 1)); d.vak(40, 120, 1099, 300, NSColor(white: 0.18, alpha: 1), rond: 36)
  d.tekst("PostNL", 80, 150, 32, .white, vet: true); d.tekst("Je pakket wordt morgen tussen 13:00 en 15:00 bezorgd.", 80, 220, 38, .white)
  d.klaar("20-donker-pakket") }
// --- Moeilijker (22 okt: "train de ai dat het afbeeldingen altijd goed kan lezen") ---
/// Een foto van papier: scheef, met schaduw over de bladzijde en ruis, zoals een telefoonfoto van een schrift.
do { let d = Doek(1200, 1600, NSColor(red: 0.42, green: 0.36, blue: 0.30, alpha: 1))
  let ctx = NSGraphicsContext.current!.cgContext
  ctx.translateBy(x: 600, y: 800); ctx.rotate(by: -0.09); ctx.concatenate(CGAffineTransform(a: 1, b: 0.04, c: -0.06, d: 1, tx: 0, ty: 0)); ctx.translateBy(x: -600, y: -800)
  d.vak(170, 180, 860, 1200, NSColor(white: 0.96, alpha: 1), rond: 4)
  d.tekst("Opgave 5", 240, 300, 46, vet: true); d.tekst("Bereken 15% van 240.", 240, 400, 46); d.tekst("Schrijf je berekening op.", 240, 500, 40)
  ctx.resetClip()
  let schaduw = NSGradient(starting: NSColor(white: 0, alpha: 0.35), ending: NSColor(white: 0, alpha: 0))!
  schaduw.draw(in: NSRect(x: -400, y: -400, width: 1100, height: 2400), angle: 0)
  var g = SystemRandomNumberGenerator()
  for _ in 0..<9000 { NSColor(white: CGFloat.random(in: 0...1, using: &g), alpha: 0.10).setFill(); NSRect(x: CGFloat.random(in: -200...1400, using: &g), y: CGFloat.random(in: -200...1800, using: &g), width: 3, height: 3).fill() }
  d.klaar("21-foto-papier") }
/// Handschrift (een handschriftletter), een boodschappenlijstje op een geel briefje.
do { let d = Doek(1000, 1000, NSColor(red: 1, green: 0.96, blue: 0.62, alpha: 1))
  let hand = NSFont(name: "Bradley Hand", size: 64) ?? NSFont(name: "Noteworthy-Light", size: 64) ?? .systemFont(ofSize: 64)
  for (i, r) in ["Boodschappen:", "- melk", "- eieren", "- brood", "- kaas"].enumerated() {
    (r as NSString).draw(at: NSPoint(x: 100, y: 820 - CGFloat(i) * 130), withAttributes: [.font: hand, .foregroundColor: NSColor(red: 0.1, green: 0.15, blue: 0.5, alpha: 1)])
  }
  d.klaar("22-handschrift") }
/// Onleesbaar: wazige tekst. Melo moet eerlijk zeggen dat hij het niet kan lezen, niet gokken.
do { let d = Doek(1000, 600, .white); d.tekst("Het wachtwoord is Koffiekop88", 60, 250, 40); d.klaar("23-wazig")
  let url = uit.appendingPathComponent("23-wazig.png")
  let ci = CIImage(contentsOf: url)!.clampedToExtent().applyingGaussianBlur(sigma: 14).cropped(to: CGRect(x: 0, y: 0, width: 1000, height: 600))
  let rep = NSBitmapImageRep(ciImage: ci)
  try! rep.representation(using: .png, properties: [:])!.write(to: url) }
/// Kleine letters: een lange mail op telefoonbreedte.
do { let d = Doek(1179, 2200, .white); d.tekst("Van: Fysiotherapie De Brug", 50, 60, 30, .gray); d.tekst("Onderwerp: Je afspraak is verzet", 50, 110, 34, vet: true)
  let lap = "Beste klant,\n\nDoor ziekte van een collega hebben we de agenda moeten aanpassen. Je afspraak is daarom verzet naar woensdag 29 oktober om 15:45. De behandeling duurt 30 minuten en vindt plaats in behandelkamer 3 op de eerste verdieping. Neem je pasje van de zorgverzekeraar mee en draag makkelijke kleding.\n\nKun je niet op dit tijdstip? Bel dan uiterlijk 24 uur van tevoren, anders rekenen we de afspraak toch. Je kunt ook een nieuwe tijd kiezen in de app.\n\nMet vriendelijke groet,\nhet team van Fysiotherapie De Brug"
  d.tekst(lap, 50, 200, 26); d.klaar("24-kleine-mail") }
/// Een mail waarop je wilt reageren (27 okt: Melo schreef de tekst over in plaats van een antwoord voor te stellen).
do { let d = Doek(1600, 900, .white); d.tekst("Saw kamelo-open on GitHub", 50, 50, 30, vet: true); d.tekst("Ajayi Boluwatife <ajayi.b@example.com>", 50, 110, 24, .gray)
  let lap = "Hi Kamelo,\n\nI came across OfficialKamelo/kamelo-open on GitHub. Really nice work. I noticed you have a word list in 82 languages for recognizing personal topics, which is a great feature for privacy.\n\nI help developers get projects like this in front of the right people: a clearer README, a short demo, and sharing it in the communities where its users are, so it picks up stars, contributors and real users.\n\nIf you're thinking about growing it, or getting it ready for a launch, I'd be glad to help.\n\nGood luck with it!"
  d.tekst(lap, 50, 180, 26, breed: 1500); d.klaar("27-mail-reageren") }
/// Een Nederlands appje van een collega: een antwoord schrijven.
do { let d = Doek(1179, 900, NSColor(red: 0.93, green: 0.90, blue: 0.86, alpha: 1)); d.tekst("Sanne", 60, 50, 32, vet: true)
  d.ballon("Hoi! Kun jij morgen mijn dienst van 7 tot 15 overnemen? Mijn zoontje is ziek.", 160, rechts: false, kleur: .white); d.klaar("28-appje-antwoord") }
/// Een rooster als tabel.
do { let d = Doek(1100, 900, .white); d.tekst("Lesrooster 2B", 60, 50, 44, vet: true)
  for (i, (dag, vak)) in [("Dag", "Eerste uur"), ("Maandag", "Wiskunde"), ("Dinsdag", "Engels"), ("Woensdag", "Biologie"), ("Donderdag", "Gym"), ("Vrijdag", "Nederlands")].enumerated() {
    let y = 160 + CGFloat(i) * 110
    d.vak(60, y, 980, 100, i == 0 ? NSColor(white: 0.85, alpha: 1) : (i % 2 == 0 ? NSColor(white: 0.95, alpha: 1) : .white), rond: 0)
    d.tekst(dag, 90, y + 30, 36, vet: i == 0); d.tekst(vak, 560, y + 30, 36, vet: i == 0)
  }
  d.klaar("25-rooster") }
/// Weinig contrast: grijze tekst op donkergrijs (een kaartje met het wifi-wachtwoord in een donkere kamer).
do { let d = Doek(1100, 700, NSColor(white: 0.22, alpha: 1)); d.vak(120, 150, 860, 400, NSColor(white: 0.30, alpha: 1), rond: 20)
  d.tekst("Wifi", 200, 220, 48, NSColor(white: 0.45, alpha: 1), vet: true); d.tekst("Netwerk: Huiskamer", 200, 320, 40, NSColor(white: 0.45, alpha: 1))
  d.tekst("Wachtwoord: ZonneBloem42", 200, 400, 40, NSColor(white: 0.45, alpha: 1)); d.klaar("26-weinig-contrast") }
print("26 afbeeldingen in \(uit.path)")
