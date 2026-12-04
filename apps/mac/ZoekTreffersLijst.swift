// De treffers in de zijbalk bij zoeken (28 nov 2026, Muse-functies stap 2): titel, het stukje met de vondst vet, de datum.
// Klik: het gesprek open op dat bericht (Melo.springNaar). De gesprekken staan al ontsleuteld in het geheugen; niets naar schijf.
import SwiftUI

extension Melo {
  var zoekBronnen: [GesprekZoeken.Bron] {
    gesprekken.filter { !$0.msgs.isEmpty }.map { c in
      GesprekZoeken.Bron(id: c.id, titel: c.titel, datum: c.bijgewerkt, berichten: c.msgs.map { ($0.me, $0.text) })
    }
  }
  /// Open een treffer: het gesprek, en daarin het bericht.
  func open(_ t: ZoekTreffer) {
    guard let c = chat(t.gesprek) else { return }
    springNaar = t.bericht >= 0 && t.bericht < c.msgs.count ? c.msgs[t.bericht].id : nil
    keuze = .gesprek(c.id)
  }
}

struct ZoekTreffersLijst: View {
  @EnvironmentObject var melo: Melo
  let zoek: String
  var body: some View {
    let treffers = GesprekZoeken.zoek(zoek, in: melo.zoekBronnen)
    if treffers.isEmpty {
      Text(L("Niets gevonden.", "Nothing found."))
        .font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).padding(.horizontal, Ruimte.bij).padding(.top, Ruimte.groep)
    } else {
      ForEach(treffers) { t in TrefferRij(t: t, gekozen: melo.keuze == .gesprek(t.gesprek)) { melo.open(t) } }
    }
  }
}

struct TrefferRij: View {
  let t: ZoekTreffer
  let gekozen: Bool
  let doe: () -> Void
  @State private var boven = false
  var body: some View {
    Button(action: doe) {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        HStack(spacing: Ruimte.bij) {
          Text(t.titel).font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.tekst).lineLimit(1)
          Spacer(minLength: 0)
          Text(t.datum.formatted(.dateTime.day().month(.abbreviated))).font(.system(size: 11)).foregroundStyle(MeloKleur.grijs)
        }
        stukje.font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).lineLimit(3).fixedSize(horizontal: false, vertical: true)
      }
      .padding(Ruimte.bij)
      .background(gekozen ? Color.primary.opacity(0.08) : boven ? Color.primary.opacity(0.04) : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain).onHover { boven = $0 }
    .accessibilityLabel("\(t.titel). \(t.stukje)")
  }
  /// Het stukje met de vondst in 600 en de tekstkleur.
  var stukje: Text {
    let s = Array(t.stukje)
    guard let v = t.vondst, v.lowerBound >= 0, v.upperBound <= s.count else { return Text(t.stukje) }
    return Text(String(s[..<v.lowerBound])) + Text(String(s[v])).fontWeight(.semibold).foregroundColor(MeloKleur.tekst) + Text(String(s[v.upperBound...]))
  }
}
