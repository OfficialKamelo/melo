// Het vraagveld van de chat in een eigen klein model (2 dec 2026: "lange tekst in Melo plakken maakt het laggy. Zorg
// ervoor dat dat gewoon smooth werkt.").
//
// Wat het traag maakte: de tekst stond als @State in ChatView, dus elke toets tekende het hele gesprek opnieuw (alle Bubbles),
// en bij elke toets liepen de typkaart (Vormen.herken), de zorgcheck (Chat.needsCare, seconden bij 100.000 tekens), PadInTekst
// en Veldinvoer over de hele tekst, op de hoofddraad. Daarbij kost het tekstveld van SwiftUI zelf per toets 7 ms bij 1.000
// tekens, 29 ms bij 10.000 en 138 ms bij 100.000 (los gemeten): het zet bij elke toets de hele tekst heen en weer.
// Nu: ChatView kijkt niet naar de tekst (alleen of er iets staat), de controles gaan via VormStand en Invoerrust (lang:
// ontdubbeld en buiten de hoofddraad), en lange tekst staat als rustige regel boven het veld ("Lange tekst geplakt · 48.212
// tekens"); klik om te bekijken of te wijzigen in een kale NSTextView. `tekst` blijft de hele tekst: die gaat mee naar Melo.
import SwiftUI
import AppKit
import Combine

@MainActor final class Invoertekst: ObservableObject {
  /// Alles wat er in het veld staat; dit gaat mee bij versturen.
  @Published var tekst = "" { didSet { if tekst != oldValue { volgKop(); gewijzigd.send((oldValue, tekst)) } } }
  /// Oud en nieuw bij elke wijziging (ChatView.opTekst).
  let gewijzigd = PassthroughSubject<(String, String), Never>()

  /// Vanaf zoveel bytes (UTF-8, meteen bekend) staat de tekst als regel boven het veld: rond 8.000 tekens kost het veld van
  /// SwiftUI per toets meer dan een frame.
  static let samenvattenVanaf = 8_000
  /// De lange tekst bovenaan (nil: gewoon alles in het veld). `tekst` begint er altijd mee.
  @Published private(set) var kop: String?
  /// Hoeveel tekens de lange tekst heeft (één keer geteld).
  @Published private(set) var kopTekens = 0
  private var kopZetten = false

  /// Wat het veld laat zien: zonder lange tekst alles, met lange tekst alleen wat erna komt (je vraag).
  var staart: String {
    get { guard let k = kop else { return tekst }; return String(tekst.utf8.dropFirst(k.utf8.count)) ?? "" }
    set {
      // Het veld kan wat net in de regel ging nog één keer terugsturen, voordat het zelf leeg is: dat telt niet dubbel (in de
      // simulator gemeten op de iPhone: zonder dit stond een plak van 10.000 tekens er twee keer in).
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
    // Nieuw lang (geplakt, gesleept, uit de browser, of een tweede lang stuk achter het eerste): het geheel wordt de regel.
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
  /// De lange tekst na bekijken of wijzigen; je vraag eronder blijft staan.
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
  static var vraagPlek: String { L("Wat moet Melo ermee?", "What should Melo do with it?") }
}

/// Het tekstveld zelf, met de regel voor lange tekst erboven. Alleen dit tekent opnieuw bij een toets.
struct VraagTekstveld: View {
  @ObservedObject var invoer: Invoertekst
  let plek: String
  let groot: Bool
  var schrijft: FocusState<Bool>.Binding
  let stuur: () -> Void
  let esc: () -> KeyPress.Result
  let tab: () -> KeyPress.Result

  var body: some View {
    LangeTekstRij(invoer: invoer)
    TextField(invoer.kop == nil ? plek : Invoertekst.vraagPlek, text: $invoer.staart, axis: .vertical)   // zoals de iPhone (15 nov: minimale tekst)
      .textFieldStyle(.plain).font(.system(size: 14.5)).lineLimit(groot ? 2...8 : 1...6)
      .padding(.horizontal, 4).padding(.top, 2)
      .focused(schrijft).onSubmit(stuur)
      .onKeyPress(.escape, action: esc)
      .onKeyPress(.tab, action: tab)
  }
}

/// De lange tekst als één rustige regel. Klik: bekijken of wijzigen; het kruisje haalt hem weg.
private struct LangeTekstRij: View {
  @ObservedObject var invoer: Invoertekst
  @State private var open = false

  var body: some View {
    if invoer.kop != nil {
      HStack(spacing: 10) {
        Button { open = true } label: {
          HStack(spacing: 10) {
            Image(systemName: "doc.plaintext").font(.system(size: 15)).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 1) {
              Text(L("Lange tekst geplakt", "Long text pasted")).font(.system(size: 13, weight: .medium))
              Text(L("\(invoer.kopTekens.formatted()) tekens · klik om te bekijken", "\(invoer.kopTekens.formatted()) characters · click to view"))
                .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("langeTekst")
        .accessibilityHint(L("Bekijk of wijzig de tekst. Hij gaat helemaal mee naar Melo.", "View or edit the text. All of it goes to Melo."))
        Button { invoer.zonderKop() } label: {
          Image(systemName: "xmark").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
            .frame(width: 22, height: 22).background(Color.primary.opacity(0.06), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Lange tekst weghalen", "Remove long text"))
      }
      .padding(.horizontal, 10).padding(.vertical, 8)
      .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
      .sheet(isPresented: $open) { LangeTekstBlad(invoer: invoer, begin: invoer.kop ?? "") }
    }
  }
}

/// De hele lange tekst om te lezen of te wijzigen: een kale NSTextView, snel bij 100.000 tekens, omdat de tekst pas bij het
/// sluiten terug naar het veld gaat (niet bij elke toets).
private struct LangeTekstBlad: View {
  @ObservedObject var invoer: Invoertekst
  let begin: String
  @Environment(\.dismiss) private var weg
  @State private var houder = TekstHouder()

  var body: some View {
    VStack(spacing: 0) {
      KaleTekst(begin: begin, houder: houder)
      Divider()
      HStack {
        Text(L("Dit gaat helemaal mee naar Melo.", "All of this goes to Melo.")).font(.system(size: 12)).foregroundStyle(.secondary)
        Spacer()
        Button(L("Klaar", "Done")) { weg() }.keyboardShortcut(.defaultAction)
      }
      .padding(12)
    }
    .frame(minWidth: 560, idealWidth: 680, minHeight: 420, idealHeight: 560)
    .onDisappear { if let t = houder.view?.string, t != begin { invoer.wijzigKop(t) } }
  }
}

private final class TekstHouder { weak var view: NSTextView? }

private struct KaleTekst: NSViewRepresentable {
  let begin: String
  let houder: TekstHouder
  func makeNSView(context: Context) -> NSScrollView {
    let s = NSTextView.scrollableTextView()
    if let v = s.documentView as? NSTextView {
      v.string = begin
      v.font = .systemFont(ofSize: 13.5)
      v.isRichText = false
      v.allowsUndo = true
      v.textContainerInset = NSSize(width: 10, height: 10)
      v.setAccessibilityIdentifier("langeTekstBlad")
      houder.view = v
    }
    return s
  }
  func updateNSView(_ s: NSScrollView, context: Context) {}
}

extension ChatView {
  /// Bij elke wijziging van het vraagveld (was vier keer .onChange(of: input) op het hele gesprek). Licht op de hoofddraad;
  /// het zware deel (typkaart, zorgcheck) gaat via VormStand en Invoerrust.
  func opTekst(_ oud: String, _ nieuw: String) {
    let wit = Invoerrust.leeg(nieuw)
    // Veldinvoer alleen als er iets verandert: het is @State hier, en elke aanpassing tekende het hele gesprek.
    if wit ? veld != Veldinvoer() : Startpoort.geplakt(oud: oud, nieuw: nieuw) != nil { veld.wijzig(oud: oud, nieuw: nieuw) }
    if heeftTekst == wit { heeftTekst = !wit }
    if oud.isEmpty, !nieuw.isEmpty, chat.available { chat.voorverwarm() }
    if PadInTekst.magPad(nieuw) {
      neemPaden()
      guard input == nieuw else { return }   // een pad werd een bijlage: de wijziging daarna deed de rest al
    }
    vormStand.tekst(nieuw, uit: !chat.available || chat.busy || !stukken.isEmpty, uitBij: { Chat.needsCare($0) })
  }

  /// Lange tekst waarvan de zorgcheck nog niet klaar is (2 dec, plakken soepel): je vraag staat meteen in beeld met Melo die
  /// nadenkt, de check loopt buiten de hoofddraad (Snelvangnet.vooraf), daarna gaat het versturen gewoon verder. Nooit een hapering.
  func wachtOpZorg() -> Bool {
    let t = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard Invoerrust.isLang(t), stukken.isEmpty, chat.available, !chat.busy, !leest, Snelvangnet.bekend(Chat.crisis, t) == nil else { return false }
    let vraag = Msg(me: true, text: t), wacht = Msg(me: false, text: "")
    let tekst = input, bewaard = veld
    withAnimation(Beweging.groei) { chat.msgs += [vraag, wacht] }
    chat.busy = true
    input = ""
    Task {
      _ = await Snelvangnet.vooraf(Chat.crisis, t)
      chat.msgs.removeAll { $0.id == vraag.id || $0.id == wacht.id }
      chat.busy = false
      input = tekst; veld = bewaard
      send()
    }
    return true
  }
}
