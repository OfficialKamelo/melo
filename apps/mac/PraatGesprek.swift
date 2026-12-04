// Praten met Melo zonder klikken, op de Mac (14 nov 2026: "alles op telefoon moet ook op macbook"; op de iPhone is
// dit App/Spraakgesprek.swift). Eén knop in de invoer start het gesprek: Melo luistert, hoort aan de stilte dat je klaar
// bent (Spraak.swift), stuurt je vraag door de gewone route van de chat (Chat.send), leest het antwoord voor en luistert
// weer. Twee keer niets gehoord (±16 s): het gesprek stopt met een zin.
// Eenvoudiger dan de iPhone: geen eigen geluidsmotor met echo-onderdrukking tijdens het spreken. De microfoon staat uit
// zolang Melo spreekt; klik op de balk om Melo te onderbreken. Een kaart (agenda, mail) wacht op jouw klik, zoals altijd.
// Alles op deze Mac: SpeechAnalyzer en de stem van Apple of Supertonic, geen cloud.
import SwiftUI

@MainActor final class PraatGesprek: ObservableObject {
  static let gedeeld = PraatGesprek()
  enum Stand: Equatable { case uit, luistert, denkt, spreekt }
  @Published private(set) var stand: Stand = .uit
  /// Waarom het gesprek stopte (boven de invoer); nil na sluiten.
  @Published var melding: String?
  private weak var chat: Chat?
  private var stilteRondes = 0
  private var taak: Task<Void, Never>?

  func start(_ c: Chat) {
    guard stand == .uit else { return }
    chat = c; melding = nil; stilteRondes = 0
    luister()
  }

  func stop(_ zin: String? = nil) {
    taak?.cancel(); taak = nil
    if Spraak.gedeeld.luistert { Spraak.gedeeld.breekAf() }
    Spraak.gedeeld.zwijg()
    stand = .uit
    melding = zin
  }

  /// Een klik op de balk terwijl Melo spreekt: stil, en luisteren.
  func onderbreek() {
    guard stand == .spreekt else { return }
    taak?.cancel()
    Spraak.gedeeld.zwijg()
    luister()
  }

  private func luister() {
    stand = .luistert
    taak = Task { [weak self] in
      // Even wachten: de laatste klank van de stem moet weg zijn voor de microfoon aangaat.
      try? await Task.sleep(for: .milliseconds(300))
      guard let self, !Task.isCancelled, self.stand == .luistert else { return }
      await Spraak.gedeeld.begin(klaar: { [weak self] t in self?.gehoord(t) }, niets: { [weak self] in self?.niets() })
      if let f = Spraak.gedeeld.fout, self.stand == .luistert { Spraak.gedeeld.fout = nil; self.stop(f) }
    }
  }

  private func niets() {
    guard stand == .luistert else { return }
    stilteRondes += 1
    if stilteRondes >= 2 {
      stop(L("Ik hoor niets meer, dus ik stop met luisteren. Klik op de golf om verder te praten.",
             "I can't hear anything, so I've stopped listening. Click the wave to keep talking.",
             "Ich höre nichts mehr, also höre ich auf zuzuhören. Klicke auf die Welle, um weiterzusprechen."))
    } else { luister() }
  }

  private func gehoord(_ t: String) {
    guard stand == .luistert, let chat else { return }
    stilteRondes = 0
    let woorden = t.lowercased().trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
    if ["stop", "stoppen", "klaar", "dat was het", "stopp", "that's all"].contains(woorden) {
      stop(); Spraak.gedeeld.leesHardop(L("Oké, ik stop.", "Okay, I'll stop.", "Okay, ich höre auf.")); return
    }
    guard chat.available, !chat.busy else { luister(); return }
    stand = .denkt
    let voor = Set(chat.msgs.map(\.id))
    chat.send(t)
    taak = Task { [weak self] in
      // Wacht tot het antwoord er staat en Melo klaar is (hooguit 3 minuten), dan voorlezen.
      let begin = Date()
      var vorige = ""
      while !Task.isCancelled, Date().timeIntervalSince(begin) < 180 {
        try? await Task.sleep(for: .milliseconds(250))
        guard let self, let chat = self.chat, self.stand == .denkt else { return }
        guard let a = chat.msgs.last(where: { !$0.me && !voor.contains($0.id) }) else {
          if !chat.busy, Date().timeIntervalSince(begin) > 3 { self.luister(); return }
          continue
        }
        if chat.busy || a.text.isEmpty { continue }
        if a.text != vorige { vorige = a.text; continue }   // nog even: een zin die de app bijwerkt
        self.spreek(Interactief.uitBericht(a.text).map { L("Ik heb \($0.titel) voor je klaargezet op het scherm.", "I've put \($0.titel) on the screen for you.", "Ich habe \($0.titel) auf dem Bildschirm vorbereitet.") } ?? a.text)
        return
      }
      self?.stop(L("Dat duurt te lang. Klik op de golf om het nog eens te vragen.", "That's taking too long. Click the wave to ask again.", "Das dauert zu lange. Klicke auf die Welle, um noch einmal zu fragen."))
    }
  }

  private func spreek(_ tekst: String) {
    stand = .spreekt
    Spraak.gedeeld.zwijg()
    Spraak.gedeeld.leesHardop(tekst)
    taak = Task { [weak self] in
      try? await Task.sleep(for: .milliseconds(300))
      while !Task.isCancelled, Spraak.gedeeld.leest != nil { try? await Task.sleep(for: .milliseconds(150)) }
      guard let self, !Task.isCancelled, self.stand == .spreekt else { return }
      self.luister()
    }
  }
}

/// De balk tijdens het gesprek, boven de invoer: wat Melo doet, wat er verstaan is, en een stopknop.
struct PraatBalk: View {
  @ObservedObject private var g = PraatGesprek.gedeeld
  @ObservedObject private var spraak = Spraak.gedeeld
  private var titel: String {
    switch g.stand {
    case .uit: ""
    case .luistert: spraak.laadt ? L("Spraakmodel ophalen…", "Getting the speech model…", "Sprachmodell wird geladen…") : L("Luistert", "Listening", "Hört zu")
    case .denkt: L("Denkt na", "Thinking", "Denkt nach")
    case .spreekt: L("Spreekt", "Speaking", "Spricht")
    }
  }
  private var regel: String {
    switch g.stand {
    case .luistert: spraak.tekst.isEmpty ? L("Praat maar.", "Go ahead.", "Sprich einfach.") : spraak.tekst
    case .spreekt: L("Klik om te onderbreken", "Click to interrupt", "Klicke zum Unterbrechen")
    default: ""
    }
  }
  private var icoon: String {
    switch g.stand {
    case .uit, .luistert: "waveform"
    case .denkt: "ellipsis"
    case .spreekt: "speaker.wave.2.fill"
    }
  }
  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: icoon)
        .font(.system(size: 14, weight: .semibold))
        .symbolEffect(.variableColor.iterative, isActive: !Beweging.rustig && (g.stand == .luistert || g.stand == .spreekt))
        .foregroundStyle(g.stand == .luistert ? Color.white : Color.primary)
        .frame(width: 32, height: 32)
        .background(Circle().fill(g.stand == .luistert ? AnyShapeStyle(Color(hex: 0x1A8CFF)) : AnyShapeStyle(Color.primary.opacity(0.08))))
      VStack(alignment: .leading, spacing: 1) {
        Text(titel).font(.system(size: 13, weight: .semibold))
        if !regel.isEmpty { Text(regel).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2) }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
      .onTapGesture { g.onderbreek() }
      Button { g.stop() } label: {
        Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Color(nsColor: .textBackgroundColor))
          .frame(width: 28, height: 28).background(Circle().fill(Color.primary))
      }
      .buttonStyle(.plain).help(L("Stop het gesprek", "End the conversation", "Gespräch beenden"))
    }
    .animation(Beweging.groei, value: g.stand)
    .accessibilityIdentifier("praatBalk")
  }
}

/// De knop die het gesprek start, naast de ronde knop.
struct PraatKnop: View {
  let chat: Chat
  let kan: Bool
  @ObservedObject private var g = PraatGesprek.gedeeld
  var body: some View {
    Button { g.stand == .uit ? g.start(chat) : g.stop() } label: {
      Image(systemName: g.stand == .uit ? "bubble.left.and.text.bubble.right" : "stop.circle")
        .font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary)
        .frame(width: 28, height: 28).contentShape(Rectangle())
    }
    .buttonStyle(.plain).disabled(!kan && g.stand == .uit)
    .help(g.stand == .uit ? L("Gesprek: praat met Melo zonder klikken", "Conversation: talk to Melo hands-free", "Gespräch: sprich mit Melo ohne Klicken") : L("Stop het gesprek", "End the conversation", "Gespräch beenden"))
  }
}
