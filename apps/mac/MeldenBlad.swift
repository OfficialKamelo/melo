// Instellingen › Over Melo › Probleem melden (28 nov 2026, Muse-functies stap 14). Het blad met onderwerp, tekst, de keuze
// voor een schermafbeelding van alleen het venster van Melo, en precies wat er weggaat. Pas Verstuur stuurt (Melden.swift).
import SwiftUI
import AppKit

struct MeldenRij: View {
  @State private var open = false
  var body: some View {
    InstRij(titel: L("Probleem melden", "Report a problem"), uitleg: L("Je ziet vooraf precies wat er naar Kamelo gaat.", "You see exactly what goes to Kamelo first.")) {
      Button(L("Meld…", "Report…")) { open = true }
    }
    .sheet(isPresented: $open) { MeldenBlad { open = false } }
  }
}

struct MeldenBlad: View {
  let sluit: () -> Void
  @State private var m = Melding(versie: InstOver.versie, systeem: "macOS " + ProcessInfo.processInfo.operatingSystemVersionString)
  @State private var metScherm = false
  @State private var bezig = false
  @State private var uitslag: String?
  @State private var weg = false
  var body: some View {
    MuseBlad(titel: L("Probleem melden", "Report a problem"), sluit: sluit) {
      if weg, let uitslag {
        Text(uitslag).font(.system(size: 15)).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
      } else {
        Picker("", selection: $m.onderwerp) { ForEach(Melding.Onderwerp.allCases, id: \.self) { Text($0.naam).tag($0) } }
          .pickerStyle(.segmented).labelsHidden().padding(.bottom, Ruimte.groep)
        TextEditor(text: $m.tekst).font(.system(size: 15)).frame(minHeight: 100)
          .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(MeloKleur.lijn, lineWidth: 1))
        Toggle(L("Schermafbeelding van het venster van Melo erbij", "Include a screenshot of Melo's window"), isOn: $metScherm)
          .toggleStyle(.switch).padding(.vertical, Ruimte.bij)
          .onChange(of: metScherm) { m.scherm = metScherm ? Self.venster() : nil }
        Text(L("Dit gaat weg", "This is sent")).font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.grijs).padding(.top, Ruimte.bij)
        Text(m.voorbeeld()).font(.system(size: 12, design: .monospaced)).foregroundStyle(MeloKleur.grijs).textSelection(.enabled)
          .padding(Ruimte.bij).frame(maxWidth: .infinity, alignment: .leading).background(MeloKleur.vlak, in: RoundedRectangle(cornerRadius: 8))
        if let uitslag { Text(uitslag).font(.system(size: 13)).foregroundStyle(MeloKleur.rood).padding(.top, Ruimte.bij) }
        HStack {
          Spacer()
          MuseKnop(titel: bezig ? L("Even…", "One moment…") : L("Verstuur", "Send"), hoofd: true) { Task { await stuur() } }
            .disabled(bezig || m.probleem != nil)
        }
        .padding(.top, Ruimte.groep)
      }
    }
  }

  /// Alleen het venster van Melo, nooit het hele scherm (geen toestemming voor schermopname nodig).
  static func venster() -> Data? {
    guard let w = NSApp.windows.first(where: { $0.isVisible && $0.title == "Melo" }) ?? NSApp.mainWindow, let v = w.contentView?.superview ?? w.contentView,
          let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return nil }
    v.cacheDisplay(in: v.bounds, to: rep)
    return rep.representation(using: .png, properties: [:])
  }

  func stuur() async {
    guard m.probleem == nil else { return }
    bezig = true; defer { bezig = false }
    let sessie = URLSession(configuration: .ephemeral)
    let ok = ((try? await sessie.data(for: m.verzoek()))?.1 as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) } ?? false
    if ok {
      weg = true
      uitslag = L("Verstuurd. Je meldingsnummer is \(m.ticket).", "Sent. Your report number is \(m.ticket).")
    } else {
      uitslag = L("Versturen lukte niet. Probeer het later, of mail hello@kamelo.eu met nummer \(m.ticket).", "Sending failed. Try later, or email hello@kamelo.eu with number \(m.ticket).")
    }
  }
}
