// Live meekijken met de browser van Melo (28 nov 2026, Muse-functies stap 11). Alleen met webklusjes aan (proef, standaard uit).
// - In het gesprek, zolang een webklus loopt: een kaart met de site en Open browser, Stop taak en Neem over.
// - Open browser: een venster met precies wat de onzichtbare browser ziet. Melo rijdt: je kijkt alleen (klikken gaat niet door).
//   Neem over: jij rijdt zelf in hetzelfde venster en Melo wacht bij zijn volgende stap; Geef terug: Melo gaat verder.
// - Bovenaan het venster van Melo: "Melo wacht op jou · Bekijk" als een kaart op je ja wacht en je ergens anders kijkt.
// Melo betaalt nooit: bij de kassa stopt de klus ("Je mandje staat klaar. Afrekenen doe jij.", Winkelregels).
import SwiftUI
import AppKit

struct WebLiveKaart: View {
  @ObservedObject private var live = WebLive.gedeeld
  var body: some View {
    if live.stand != .uit {
      HStack(spacing: Ruimte.groep) {
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(live.stand == .overgenomen ? L("Jij bent aan de beurt in de browser", "You're driving the browser") : L("Melo werkt in de browser", "Melo is working in the browser"))
            .font(.system(size: 15, weight: .semibold)).foregroundStyle(MeloKleur.tekst)
          Text(!live.zin.isEmpty ? live.zin : live.host.isEmpty ? L("Even laden…", "Loading…") : live.host).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs).lineLimit(1)
        }
        Spacer(minLength: Ruimte.groep)
        MuseKnop(titel: L("Open browser", "Open browser")) { WebLiveVenster.gedeeld.toon() }
        if live.stand == .overgenomen { MuseKnop(titel: L("Geef terug", "Hand back")) { live.geefTerug() } }
        else { MuseKnop(titel: L("Neem over", "Take over")) { live.neemOver(); WebLiveVenster.gedeeld.toon() } }
        MuseKnop(titel: L("Stop taak", "Stop task"), hoofd: true) { live.stop() }
      }
      .padding(Ruimte.groep)
      .background(MeloKleur.vlak, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
      .padding(.horizontal, Ruimte.groep).padding(.bottom, Ruimte.bij)
      .transition(Beweging.komt(.opacity))
    }
  }
}

/// Een doorzichtige laag over de browser: zolang Melo rijdt, gaan klikken en toetsen niet naar de pagina.
final class AlleenKijken: NSView {
  var aan = true
  override func hitTest(_ p: NSPoint) -> NSView? { aan ? self : nil }
  override func mouseDown(with e: NSEvent) {}
  override func scrollWheel(with e: NSEvent) { if !aan { super.scrollWheel(with: e) } }
}

@MainActor final class WebLiveVenster: NSObject, NSWindowDelegate {
  static let gedeeld = WebLiveVenster()
  private var venster: NSWindow?
  private var laag: AlleenKijken?
  private var kijker: Any?

  func toon() {
    guard !ZonderVenster.aan, let z = WebLive.gedeeld.zandbak else { return }
    if let w = venster { w.makeKeyAndOrderFront(nil); return }
    let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 760), styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
    w.title = L("Browser van Melo", "Melo's browser")
    w.isReleasedWhenClosed = false
    w.sharingType = .none
    w.delegate = self
    let houder = NSView(frame: w.contentLayoutRect)
    z.web.frame = houder.bounds; z.web.autoresizingMask = [.width, .height]
    houder.addSubview(z.web)
    let l = AlleenKijken(frame: houder.bounds); l.autoresizingMask = [.width, .height]
    houder.addSubview(l)
    w.contentView = houder
    laag = l; venster = w
    zetLaag()
    // Neem over / Geef terug in de kaart: de laag mee.
    kijker = WebLive.gedeeld.$stand.sink { [weak self] s in
      Task { @MainActor in
        self?.zetLaag()
        if s == .uit { self?.venster?.close() }
      }
    }
    w.center(); w.makeKeyAndOrderFront(nil); NSApp.activate()
  }

  /// Staat het venster in beeld (niet geminimaliseerd, op het scherm)? Voor de veiligheidscheck van het invullen.
  var zichtbaar: Bool { venster.map { $0.isVisible && !$0.isMiniaturized && $0.occlusionState.contains(.visible) } ?? false }

  private func zetLaag() { laag?.aan = WebLive.gedeeld.stand != .overgenomen }

  func windowWillClose(_ n: Notification) {
    if let z = WebLive.gedeeld.zandbak { z.web.removeFromSuperview(); z.web.frame = NSRect(x: 0, y: 0, width: 1440, height: 900) }
    // Sluit je het venster terwijl jij reed, dan gaat Melo verder.
    WebLive.gedeeld.geefTerug()
    kijker = nil; laag = nil; venster = nil
  }
}

/// Bovenaan het venster: Melo wacht op jou, als de kaart niet in beeld is.
struct WachtBanner: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject private var g = Goedkeuring.gedeeld
  var body: some View {
    if g.verzoek != nil, g.kijkers == 0 {
      HStack(spacing: Ruimte.bij) {
        Text(L("Melo wacht op jou", "Melo is waiting for you")).font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.opHoofd)
        Text("·").foregroundStyle(MeloKleur.opHoofd.opacity(0.6))
        Button(L("Bekijk", "Review")) { melo.toonKaart() }.buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.opHoofd).underline()
      }
      .padding(.horizontal, Ruimte.groep).padding(.vertical, Ruimte.bij)
      .frame(maxWidth: .infinity)
      .background(MeloKleur.hoofd)
      .transition(Beweging.komt(.move(edge: .top)))
    }
  }
}
