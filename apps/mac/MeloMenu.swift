// De menubalk van Melo (25 okt 2026: "bouw de acht HIG-punten"). Apple-richtlijnen: alles wat in de zijbalk of de
// invoer staat, staat ook in een menu, met de standaardtoetsen: ⌘N nieuw, ⌘. stoppen, ⌥⌘F naar het zoekveld, ⌃⌘S de
// zijbalk, ⌘+ ⌘− ⌘0 de tekstgrootte. Het menu Chat werkt op het gesprek dat openstaat (ChatView.focusedSceneObject).
import SwiftUI

struct MeloMenu: Commands {
  let melo: Melo
  @FocusedObject var chat: Chat?
  @AppStorage("zijbalk") var zijbalk = true
  @AppStorage("tekstgrootte") var grootte = 15.0
  @AppStorage(Zoeken.instelling) var zoeken = false

  /// De tekst in het gesprek: 12 tot 24 punt, standaard 15.
  static let standaard = 15.0
  static func zetGrootte(_ stap: Int) {
    let d = UserDefaults.standard, nu = d.object(forKey: "tekstgrootte") as? Double ?? standaard
    d.set(stap == 0 ? standaard : min(24, max(12, nu + Double(stap))), forKey: "tekstgrootte")
  }

  @Environment(\.openWindow) var openWindow

  var body: some Commands {
    CommandGroup(replacing: .appSettings) {
      Button(L("Instellingen…", "Settings…")) { openWindow(id: "melo"); melo.keuze = .instellingen }.keyboardShortcut(",")
    }
    CommandGroup(replacing: .newItem) {
      Button(L("Nieuwe chat", "New Chat")) { melo.nieuw() }.keyboardShortcut("n")
    }
    CommandGroup(after: .newItem) {
      Button(L("Nieuwe chat zonder Over jou", "New Chat Without About You")) {
        melo.nieuw(); melo.huidig?.zonderOverJou = true
      }
      .keyboardShortcut("n", modifiers: [.command, .shift])
      Divider()
      Button(L("Voeg bestand toe…", "Attach File…")) { chat?.kiesBijlage = true }
        .keyboardShortcut("a", modifiers: [.command, .shift])
        .disabled(chat == nil || chat?.busy == true || chat?.available == false)
      FacturenKnop()
      // Het laatste bestand dat Melo in dit gesprek maakte (Bestanden.swift, 8 nov).
      Button(L("Bewaar bestand als…", "Save File As…", "Datei sichern unter…")) {
        if let f = chat?.msgs.last(where: { $0.bestand != nil })?.bestand { BestandKaart.bewaarAls(f.url) }
      }
      .keyboardShortcut("s", modifiers: .command)
      .disabled(chat?.msgs.contains(where: { $0.bestand != nil }) != true)
    }
    CommandGroup(after: .textEditing) {
      Divider()
      Button(L("Zoek in gesprekken", "Search Chats")) {
        zijbalk = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { melo.zoekFocus += 1 }
      }
      .keyboardShortcut("f", modifiers: [.command, .option])
    }
    CommandGroup(replacing: .sidebar) {
      Button(zijbalk ? L("Verberg zijbalk", "Hide Sidebar") : L("Toon zijbalk", "Show Sidebar")) {
        withAnimation(Beweging.snel) { zijbalk.toggle() }
      }
      .keyboardShortcut("s", modifiers: [.command, .control])
      Divider()
      Button(L("Groter", "Bigger")) { Self.zetGrootte(+1) }.keyboardShortcut("+").disabled(grootte >= 24)
      Button(L("Kleiner", "Smaller")) { Self.zetGrootte(-1) }.keyboardShortcut("-").disabled(grootte <= 12)
      Button(L("Normale grootte", "Actual Size")) { Self.zetGrootte(0) }.keyboardShortcut("0").disabled(grootte == Self.standaard)
    }
    CommandMenu(L("Chat", "Chat")) {
      Button(L("Stop antwoord", "Stop Answer")) { chat?.stop() }
        .keyboardShortcut(".").disabled(chat?.busy != true)
      Button(L("Opnieuw", "Retry")) { chat?.opnieuw() }
        .keyboardShortcut("r").disabled(chat?.kanOpnieuw != true)
      Button(L("Kopieer laatste antwoord", "Copy Last Answer")) {
        guard let t = chat?.laatsteAntwoord else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(Bubble.leesbaar(t), forType: .string)
      }
      .keyboardShortcut("c", modifiers: [.command, .shift]).disabled(chat?.laatsteAntwoord == nil)
      Divider()
      // Aanzetten vraagt eerst toestemming (Hoofd.zoekToestemming), net als de knop Zoeken in de invoer.
      Toggle(L("Zoeken op internet", "Search the Web"), isOn: Binding(get: { zoeken }, set: { aan in if aan { melo.vraagZoeken = true } else { zoeken = false } }))
      Divider()
      Button(L("Over jou", "About You")) { melo.keuze = .overJou }.keyboardShortcut("j", modifiers: [.command, .shift])
      Button(L("Taken", "Tasks")) { melo.keuze = .taken }.keyboardShortcut("t", modifiers: [.command, .shift])
    }
  }
}
