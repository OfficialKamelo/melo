// Gedaan (23 nov 2026, bord "Gedaan met Zet terug"): na je ja krimpt de kaart tot één bon-regel (groen vinkje, "4 mails in
// Archief", "Gecontroleerd in Outlook", Zet terug), daarna een gewone zin. Onderin staat 8 seconden een donkere balk met dezelfde
// knop; een lijntje telt af. Alleen als de app het echt nakeek. Bon en balk doen precies hetzelfde: één plek (BonLoop in Melo.swift).
// Gelijk met App/Bon.swift van de iPhone, met kleinere letters, en de balk alleen in het gesprek waar de bon staat.
import SwiftUI

/// Hoe het met één bon staat: nog terug te zetten, bezig, of terug (met de zin).
enum BonStand: Equatable { case open, bezig, terug(String) }

#if !TOETS   // toets-kaart.sh bouwt zonder het gesprek
/// De bon in het gesprek (Msg.mailTerug), met dezelfde stand als de balk.
struct Bon: View {
  let t: MailTerug
  @ObservedObject var loop: BonLoop
  var body: some View {
    BonRegel(titel: t.titel, regel: t.regel, knop: t.knop, stand: loop.klaar.map { .terug($0) } ?? (loop.bezig ? .bezig : .open)) { loop.tik(t) }
      .frame(maxWidth: 560, alignment: .leading)
  }
}
#endif

struct BonRegel: View {
  let titel: String
  let regel: String
  /// Leeg: niet terug te zetten.
  let knop: String
  var stand: BonStand = .open
  let zetTerug: () -> Void

  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 8) { HStack(spacing: 16) { teken; tekst(kort: true).frame(minWidth: 120, idealWidth: 136, maxWidth: .infinity, alignment: .leading) }; knopje }
      VStack(alignment: .leading, spacing: 16) { HStack(spacing: 16) { teken; tekst(kort: false).frame(maxWidth: .infinity, alignment: .leading) }; knopje }
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(MeloKleur.vlak))
    .transition(Beweging.bon)
    .accessibilityElement(children: .contain)
  }

  private var terug: String? { if case .terug(let z) = stand { z } else { nil } }

  private var teken: some View {
    Image(systemName: terug == nil ? "checkmark" : "arrow.uturn.backward").font(.system(size: 11, weight: .heavy)).foregroundStyle(.white)
      .frame(width: 24, height: 24).background(terug == nil ? MeloKleur.groen : MeloKleur.grijs, in: Circle())
      .accessibilityHidden(true)
  }
  /// `kort`: naast de knop, de regel eronder op één regel.
  private func tekst(kort: Bool) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(terug ?? titel).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
      if terug == nil, !regel.isEmpty { Text(regel).font(.system(size: 12.5)).foregroundStyle(MeloKleur.grijs).lineLimit(kort ? 1 : nil).minimumScaleFactor(kort ? 0.8 : 1).fixedSize(horizontal: false, vertical: true) }
    }
  }
  @ViewBuilder private var knopje: some View {
    if terug == nil, !knop.isEmpty {
      Button(action: zetTerug) {
        HStack(spacing: 8) {
          if stand == .bezig { ProgressView().controlSize(.small) }
          Text(knop).font(.system(size: 12.5, weight: .semibold)).lineLimit(1).fixedSize()
        }
        .foregroundStyle(MeloKleur.link).padding(.horizontal, 16).frame(minHeight: 32)
        .background(Capsule().fill(MeloKleur.knop)).contentShape(Capsule())
      }
      .buttonStyle(KaalKnop()).disabled(stand == .bezig).accessibilityIdentifier("bonTerug")
    }
  }
}

/// De donkere balk onderin: 8 seconden, voor precies één bon.
@MainActor final class TerugBalkStand: ObservableObject {
  static let gedeeld = TerugBalkStand()
  static let tijd: Double = 8
  struct Balk: Equatable, Identifiable { let id: UUID; let tekst: String; let knop: String; let tot: Date }
  @Published private(set) var balk: Balk?
  private var doe: (() -> Void)?
  private var wekker: Task<Void, Never>?

  /// `bij`: het bericht met de bon. Alleen aanroepen na een nagekeken actie die terug kan.
  func toon(bij: UUID, tekst: String, knop: String, nu: Date = Date(), doe: @escaping () -> Void) {
    guard !knop.isEmpty else { return }
    wekker?.cancel()
    self.doe = doe
    withAnimation(Beweging.groei) { balk = Balk(id: bij, tekst: tekst, knop: knop, tot: nu.addingTimeInterval(Self.tijd)) }
    wekker = Task { [weak self] in
      try? await Task.sleep(for: .seconds(Self.tijd))
      if !Task.isCancelled { self?.weg(bij) }
    }
  }
  func tik() {
    guard balk != nil else { return }
    let d = doe
    weg(nil)
    d?()
  }
  /// De balk weg: na 8 s, na de tik, als de bon zelf terugzette, of bij een ander gesprek. Andere bon: laat staan.
  func weg(_ bij: UUID?) {
    if let bij, balk?.id != bij { return }
    wekker?.cancel(); doe = nil
    withAnimation(Beweging.groei) { balk = nil }
  }
}

struct TerugBalk: View {
  @ObservedObject var stand = TerugBalkStand.gedeeld
  @Environment(\.accessibilityReduceMotion) private var rustig
  /// Alleen in het gesprek met deze bon (nil: altijd, voor een tekening).
  var hier: Set<UUID>? = nil
  /// Alleen voor een tekening zonder venster: hoeveel er nog over is.
  var vast: Double? = nil
  var body: some View {
    VStack(spacing: 0) {
      if let b = stand.balk, hier?.contains(b.id) ?? true {
        VStack(spacing: 0) {
          HStack(spacing: 16) {
            Text(b.tekst).font(.system(size: 13.5)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            Button { stand.tik() } label: {
              Text(b.knop).font(.system(size: 12.5, weight: .bold)).foregroundStyle(Color(red: 0.114, green: 0.114, blue: 0.122)).lineLimit(1)
                .padding(.horizontal, 16).frame(minHeight: 32).background(.white, in: .capsule).contentShape(Capsule())
            }
            .buttonStyle(KaalKnop()).accessibilityIdentifier("balkTerug")
          }
          .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8).frame(minHeight: 48)
          // Het lijntje telt af. Met Minder beweging alleen een streep: de balk verdwijnt gewoon na 8 s.
          TimelineView(.animation(minimumInterval: 1 / 30, paused: rustig || vast != nil)) { t in
            GeometryReader { g in
              MeloKleur.tijdlijn.frame(width: g.size.width * (vast ?? (rustig ? 1 : max(0, min(1, b.tot.timeIntervalSince(t.date) / TerugBalkStand.tijd)))))
            }
          }
          .frame(height: 4)
          .accessibilityHidden(true)
        }
        .background(MeloKleur.balk)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .frame(maxWidth: 720).padding(.horizontal, 16).padding(.bottom, 8)
        .transition(Beweging.balk)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("terugBalk")
        .id(b.id)
      }
    }
  }
}
