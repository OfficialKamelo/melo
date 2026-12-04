// De tekst in het invoerveld (uit App/Chat.swift, 2 dec 2026) en lange tekst als rustige regel boven het veld.
// 2 dec: "lange tekst in Melo plakken maakt het laggy. Zorg ervoor dat dat gewoon smooth werkt." Gemeten in de simulator
// (een los SwiftUI-veld, zonder Melo eromheen): het tekstveld van SwiftUI zelf kost per toets 6 ms bij 1.000 tekens, 20 ms bij
// 10.000, 92 ms bij 50.000 en 177 ms bij 100.000; een kale UITextView 3 ms, ook bij 100.000. Het verschil zit in het heen en weer
// zetten van de hele tekst bij elke toets. Daarom: vanaf `samenvattenVanaf` staat de lange tekst als regel boven het veld
// ("Lange tekst geplakt · 48.212 tekens"), tik om te bekijken of te wijzigen (een kale UITextView), en typ je je vraag eronder in
// het gewone veld. `tekst` blijft de hele tekst: die gaat mee naar Melo, met de herkomst (Veldinvoer) zoals altijd.
// Daarna (zelfde proef, met deze VeldTekst): plakken 30–60 ms één keer, typen 5–12 ms per toets bij 10.000 tot 100.000 tekens.
import SwiftUI
import UIKit

/// De tekst in het invoerveld (alleen InvoerVeld kijkt ernaar).
@MainActor final class VeldTekst: ObservableObject {
  /// Alles wat er in het veld staat; dit gaat mee bij versturen.
  @Published var tekst = "" { didSet { volgKop() } }
  /// Nieuw na een overgang (welkom klaar, nieuw gesprek): het veld wordt opnieuw gemaakt en toont dan precies wat erin staat.
  /// Kreeg het veld focus tijdens zo'n overgang, dan bleef wat je typte onzichtbaar en ging het later tóch mee, midden in je
  /// volgende vraag ("…onder de 500Ik ben allergisch…kcal kcal", klanttest 1 nov).
  @Published var versie = 0
  /// Wat er in het veld geplakt werd (17 nov, startpoort: Gedeeld/Startpoort.swift). Bij versturen wordt dat tekst van buiten:
  /// informatie, nooit een opdracht. Leeg als het veld leeg is.
  /// Sinds 28 nov via Veldinvoer (gelijk aan de Mac): een plaksel dat je daarna aanpaste telt bij twijfel helemaal als tekst
  /// van buiten, en tekst uit een link, Siri of Delen staat er als stuk van buiten in, met een regel boven het veld.
  @Published var herkomst = Veldinvoer()
  var geplakt: [String] { herkomst.geplakt }

  /// Vanaf zoveel bytes (UTF-8, meteen bekend) staat de tekst als regel boven het veld: rond 8.000 tekens kost het veld van
  /// SwiftUI per toets een frame (16 ms).
  nonisolated static let samenvattenVanaf = 8_000
  /// De lange tekst bovenaan (nil: gewoon alles in het veld). `tekst` begint er altijd mee.
  @Published private(set) var kop: String?
  /// Hoeveel tekens de lange tekst heeft (één keer geteld).
  @Published private(set) var kopTekens = 0
  private var kopZetten = false

  /// Wat het veld laat zien: zonder lange tekst alles, met lange tekst alleen wat erna komt (je vraag).
  var staart: String {
    get { guard let k = kop else { return tekst }; return String(tekst.utf8.dropFirst(k.utf8.count)) ?? "" }
    set {
      // Het veld kan wat net in de regel ging nog één keer terugsturen, voordat het zelf leeg is: dat telt niet dubbel (simulator,
      // 2 dec: zonder dit stond een plak van 10.000 tekens er twee keer in).
      var n = newValue
      if let o = opgenomen, n.utf8.starts(with: o.utf8) { n = String(n.utf8.dropFirst(o.utf8.count)) ?? n }
      tekst = (kop ?? "") + n
    }
  }
  /// Wat er net uit het veld in de regel ging (tot de volgende ronde van de runloop).
  private var opgenomen: String?
  private func volgKop() {
    guard !kopZetten else { return }
    if let k = kop, !tekst.utf8.starts(with: k.utf8) { zetKop(nil) }
    // Nieuw lang (geplakt, gedeeld, of een tweede lang stuk achter het eerste): het geheel wordt de regel.
    if tekst.utf8.count - (kop?.utf8.count ?? 0) >= Self.samenvattenVanaf {
      opgenomen = staart
      zetKop(tekst)
      DispatchQueue.main.async { [weak self] in self?.opgenomen = nil }
    }
  }
  private func zetKop(_ k: String?) {
    kop = k
    let n = k?.count ?? 0
    if n != kopTekens { kopTekens = n }
  }
  /// De lange tekst na bekijken of wijzigen (LangeTekstBlad); je vraag eronder blijft staan.
  func wijzigKop(_ nieuw: String) {
    let s = staart
    kopZetten = true
    tekst = nieuw + s
    kopZetten = false
    zetKop(nil)
    volgKop()
  }
  /// De lange tekst weg; je vraag blijft.
  func zonderKop() { wijzigKop("") }

  func merk(oud: String, nieuw: String) {
    if nieuw.isEmpty { if herkomst != Veldinvoer() { herkomst.leeg() }; return }
    // Alleen als er iets verandert (2 dec): `herkomst` is @Published, en elke aanpassing tekende het veld nog een keer.
    let wit = Invoerrust.leeg(nieuw)
    guard wit ? herkomst != Veldinvoer() : Startpoort.geplakt(oud: oud, nieuw: nieuw) != nil else { return }
    // Alleen als er iets op het klembord staat (hasStrings leest de tekst niet). Dicteren dat jij in de app begon, telt als
    // getypt; staat er toevallig iets op het klembord, dan telt een lang stuk in één keer bij twijfel als geplakt.
    if UIPasteboard.general.hasStrings { herkomst.wijzig(oud: oud, nieuw: nieuw) }
  }
  /// Geen typkaart bij deze tekst: zorg, een wekker of een treinvraag voor NS. Mag buiten de hoofddraad (VormStand.tekst).
  nonisolated static let geenKaart: @Sendable (String) -> Bool = { MeloRegels.zorgNodig($0) || Wekker.gaatOver($0) || NS.gaatVoor($0) }
  /// Tekst die de app uit een link, opdracht of Delen in het veld zet: nooit als jouw woorden.
  func zetVanBuiten(_ t: String, bron: Veldinvoer.Bron) { herkomst.leeg(); tekst = t; herkomst.zet(t, bron: bron) }
}

/// De lange tekst als één rustige regel boven het veld. Tik: bekijken of wijzigen; het kruisje haalt hem weg.
struct LangeTekstRij: View {
  @ObservedObject var veld: VeldTekst
  @State private var open = false

  var body: some View {
    if veld.kop != nil {
      HStack(spacing: 10) {
        Button { open = true } label: {
          HStack(spacing: 10) {
            Image(systemName: "doc.plaintext").font(.system(size: meeschalend(17))).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 2) {
              Text(L("Lange tekst geplakt", "Long text pasted", "Langer Text eingefügt"))
                .font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.primary)
              Text(L("\(veld.kopTekens.formatted()) tekens · tik om te bekijken", "\(veld.kopTekens.formatted()) characters · tap to view",
                     "\(veld.kopTekens.formatted()) Zeichen · zum Ansehen tippen"))
                .font(.system(size: meeschalend(13))).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("langeTekst")
        .accessibilityHint(L("Bekijk of wijzig de tekst. Hij gaat helemaal mee naar Melo.", "View or edit the text. All of it goes to Melo.",
                             "Text ansehen oder ändern. Er geht vollständig an Melo."))
        Button { veld.zonderKop() } label: {
          Image(systemName: "xmark").font(.system(size: meeschalend(13), weight: .bold)).foregroundStyle(.secondary)
            .frame(width: 28, height: 28).background(Color.primary.opacity(0.06), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Lange tekst weghalen", "Remove long text", "Langen Text entfernen"))
      }
      .padding(.horizontal, 12).padding(.vertical, 10)
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.05)))
      .padding(.horizontal, 8).padding(.top, 8)
      .sheet(isPresented: $open) { LangeTekstBlad(veld: veld, begin: veld.kop ?? "") }
    }
  }
}

/// De hele lange tekst om te lezen of te wijzigen. Een kale UITextView: snel bij 100.000 tekens, omdat de tekst pas bij het
/// sluiten terug naar het veld gaat (niet bij elke toets).
private struct LangeTekstBlad: View {
  @ObservedObject var veld: VeldTekst
  let begin: String
  @Environment(\.dismiss) private var weg
  @State private var houder = TekstHouder()

  var body: some View {
    NavigationStack {
      KaleTekst(begin: begin, houder: houder)
        .ignoresSafeArea(.container, edges: .bottom)
        .navigationTitle(L("Lange tekst", "Long text", "Langer Text"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Klaar", "Done", "Fertig")) { weg() } } }
    }
    .onDisappear { if let t = houder.view?.text, t != begin { veld.wijzigKop(t) } }
  }
}

private final class TekstHouder { weak var view: UITextView? }

private struct KaleTekst: UIViewRepresentable {
  let begin: String
  let houder: TekstHouder
  func makeUIView(context: Context) -> UITextView {
    let v = UITextView()
    v.text = begin
    v.font = .preferredFont(forTextStyle: .body)
    v.adjustsFontForContentSizeCategory = true
    v.backgroundColor = .clear
    v.alwaysBounceVertical = true
    v.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
    v.accessibilityIdentifier = "langeTekstBlad"
    houder.view = v
    return v
  }
  func updateUIView(_ v: UITextView, context: Context) {}
}

extension VeldTekst {
  /// Het veld onder een lange tekst: daar typ je wat Melo ermee moet.
  static var vraagPlek: String { L("Wat moet Melo ermee?", "What should Melo do with it?", "Was soll Melo damit machen?") }
}
