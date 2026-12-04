// "Wie ben jij?" en Instellingen › Profielen (28 nov 2026). De regels staan in Profielen.swift; hier het scherm, Touch ID en het
// opnieuw starten. Zoals Netflix: een rij ronde profielen, klik, dan Touch ID of je code.
import SwiftUI
import AppKit
import LocalAuthentication

enum ProfielStart {
  /// Touch ID (of het wachtwoord van de Mac als Touch ID er niet is).
  static func touchID(_ p: MeloProfiel) async -> Bool {
    let c = LAContext()
    let reden = L("Open het profiel van \(p.naam)", "Open \(p.naam)’s profile", "Öffne das Profil von \(p.naam)")
    return (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reden)) ?? false
  }

  /// Melo opnieuw starten in dit profiel (of dicht, met id nil: dan "Wie ben jij?").
  @MainActor static func herstart(naar id: String?) {
    if let id { Profielen.zetKaart(id) }
    let cfg = NSWorkspace.OpenConfiguration()
    cfg.createsNewApplicationInstance = true
    NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: cfg) { _, _ in
      DispatchQueue.main.async { NSApp.terminate(nil) }
    }
  }
}

/// Het eerste scherm als er meer profielen zijn en Melo dicht staat.
struct WieBenJij: View {
  @State private var lijst = Profielen.lijst
  @State private var codeVoor: MeloProfiel?
  @State private var code = ""
  @State private var fout: String?
  @State private var bezig = false
  @FocusState private var codeVeld: Bool

  var body: some View {
    VStack(spacing: 32) {
      Text(L("Wie ben jij?", "Who’s using Melo?", "Wer bist du?")).font(.system(size: 26, weight: .semibold)).tracking(-0.4)
      HStack(spacing: 24) {
        ForEach(lijst) { p in
          Button { kies(p) } label: {
            VStack(spacing: Ruimte.bij) {
              Text(String(p.naam.prefix(1)).uppercased())
                .font(.system(size: 26, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 72, height: 72)
                .background(Circle().fill(ProfielKleur.van(p.id)))
              Text(p.naam).font(.system(size: 13, weight: .medium))
              Image(systemName: p.slot == .touchID ? "touchid" : "lock.fill").font(.system(size: 11)).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .disabled(bezig)
          .accessibilityLabel(L("Profiel \(p.naam)", "Profile \(p.naam)", "Profil \(p.naam)"))
        }
      }
      if let p = codeVoor {
        VStack(spacing: Ruimte.bij) {
          SecureField(L("Code van \(p.naam)", "\(p.naam)’s code", "Code von \(p.naam)"), text: $code)
            .textFieldStyle(.roundedBorder).frame(width: 220).focused($codeVeld)
            .onSubmit { probeer(p) }
          Button(L("Open", "Open", "Öffnen")) { probeer(p) }.buttonStyle(RandKnop()).keyboardShortcut(.defaultAction)
        }
      }
      if let fout { Text(fout).font(.system(size: 13)).foregroundStyle(.secondary) }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(nsColor: .windowBackgroundColor))
  }

  private func kies(_ p: MeloProfiel) {
    fout = nil
    if p.slot == .code { codeVoor = p; code = ""; codeVeld = true; return }
    bezig = true
    Task {
      if await ProfielStart.touchID(p) { ProfielStart.herstart(naar: p.id) }
      else { fout = L("Niet gelukt. Probeer het nog eens.", "That didn’t work. Try again.", "Hat nicht geklappt. Versuch es noch einmal.") }
      bezig = false
    }
  }

  private func probeer(_ p: MeloProfiel) {
    if Profielen.controleer(p, code: code) { ProfielStart.herstart(naar: p.id) }
    else { code = ""; fout = L("Die code klopt niet.", "That code isn’t right.", "Der Code stimmt nicht.") }
  }
}

enum ProfielKleur {
  /// Eén kameleontint per profiel, vast per id.
  static let tinten = [InstKleur.blauw, InstKleur.teal, InstKleur.groen, InstKleur.amber, InstKleur.roze, InstKleur.oranje]
  static func van(_ id: String) -> Color { tinten[abs(id.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }) % tinten.count] }
}

/// Instellingen › Profielen: wie Melo op deze Mac gebruikt.
struct InstProfielen: View {
  @State private var lijst = Profielen.lijst
  @State private var nieuw = false
  @State private var weg: MeloProfiel?
  var body: some View {
    InstVorm {
      // Zoals "Live participants" en de ledenlijsten op Mobbin: één kaart, rond icoon met de letter, naam met een klein label,
      // rechts één actie (28 nov: "maak het design strakker").
      Section {
        VStack(spacing: 0) {
          if lijst.isEmpty {
            rij(letter: "", kleur: InstKleur.blauw, naam: L("Alleen jij", "Just you", "Nur du"), regel: L("Opent met Touch ID", "Opens with Touch ID", "Öffnet mit Touch ID"), label: nil) { EmptyView() }
          }
          ForEach(Array(lijst.enumerated()), id: \.element.id) { i, p in
            if i > 0 { Divider().padding(.leading, 56) }
            rij(letter: String(p.naam.prefix(1)).uppercased(), kleur: ProfielKleur.van(p.id), naam: p.naam,
                regel: p.slot == .touchID ? L("Opent met Touch ID", "Opens with Touch ID", "Öffnet mit Touch ID") : L("Opent met een code", "Opens with a code", "Öffnet mit einem Code"),
                label: p.id == Profielen.huidig ? L("nu open", "open now", "jetzt offen") : nil) {
              if p.id != MeloProfiel.hoofdID, p.id != Profielen.huidig {
                Button(L("Verwijder", "Remove", "Entfernen")) { weg = p }.buttonStyle(.plain).font(.system(size: 12.5)).foregroundStyle(.red)
              }
            }
          }
        }
        .padding(.horizontal, -12).padding(.vertical, -10)   // de kaart komt van InstVorm
      } footer: {
        HStack(spacing: Ruimte.bij) {
          Button(L("Profiel toevoegen", "Add profile", "Profil hinzufügen")) { nieuw = true }.buttonStyle(RandKnop())
          if Profielen.aan { Button(L("Wissel van profiel", "Switch profile", "Profil wechseln")) { ProfielStart.herstart(naar: nil) }.buttonStyle(RandKnop()) }
        }
        .padding(.top, Ruimte.tegen)
      }
      // Touch ID weet niet wie er drukt; een eigen Mac-account per persoon wel (28 nov: "van de persoon").
      Section {
        InstRij(titel: L("Een eigen Mac-account per persoon", "A Mac account for each person", "Ein eigener Mac-Account pro Person"),
                uitleg: L("Dan opent ieder Melo met de eigen Touch ID, helemaal apart.", "Then everyone opens Melo with their own Touch ID, fully separate.", "Dann öffnet jeder Melo mit der eigenen Touch ID, ganz getrennt.")) {
          Button(L("Gebruikers", "Users", "Benutzer")) {
            if let u = URL(string: "x-apple.systempreferences:com.apple.Users-Groups-Settings.extension") { NSWorkspace.shared.open(u) }
          }
        }
      }
    }
    .sheet(isPresented: $nieuw) { NieuwProfiel(klaar: { lijst = Profielen.lijst; nieuw = false }) }
    .confirmationDialog(L("Profiel verwijderen?", "Remove profile?", "Profil entfernen?"), isPresented: Binding(get: { weg != nil }, set: { if !$0 { weg = nil } })) {
      Button(L("Verwijder met alles erin", "Remove with everything in it", "Mit allem entfernen"), role: .destructive) {
        if let w = weg { Profielen.verwijder(w.id); lijst = Profielen.lijst }; weg = nil
      }
    } message: {
      Text(L("De gesprekken en Over jou van dit profiel worden gewist. Dat kan niet terug.", "This profile’s chats and About you are deleted. This can’t be undone.", "Die Chats und Über dich dieses Profils werden gelöscht. Das lässt sich nicht rückgängig machen."))
    }
  }
}

extension InstProfielen {
  fileprivate func rij<Rechts: View>(letter: String, kleur: Color, naam: String, regel: String, label: String?, @ViewBuilder rechts: () -> Rechts) -> some View {
    HStack(spacing: 12) {
      Group {
        if letter.isEmpty { Image(systemName: "person.fill").font(.system(size: 13)) } else { Text(letter).font(.system(size: 13, weight: .semibold)) }
      }
      .foregroundStyle(.white).frame(width: 32, height: 32).background(Circle().fill(kleur))
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: Ruimte.bij) {
          Text(naam).font(.system(size: 13, weight: .medium))
          if let label {
            Text(label).font(.system(size: 10.5, weight: .medium)).foregroundStyle(.secondary)
              .padding(.horizontal, 6).padding(.vertical, 1)
              .background(Capsule().fill(Color.primary.opacity(0.07)))
          }
        }
        Text(regel).font(.system(size: 12)).foregroundStyle(.secondary)
      }
      Spacer(minLength: Ruimte.groep)
      rechts()
    }
    .padding(.horizontal, 12).padding(.vertical, 10)
  }
}

struct NieuwProfiel: View {
  let klaar: () -> Void
  @State private var naam = ""
  @State private var slot: MeloProfiel.Slot = .touchID   // 28 nov: "gebruik hier gwn face of touch id"; een code blijft kunnen
  @State private var code = ""
  // Bij het eerste extra profiel: jij (wat er al was) krijgt ook een naam en slot.
  @State private var jijNaam = ""
  @State private var jijSlot: MeloProfiel.Slot = .touchID
  @State private var jijCode = ""
  @State private var fout: String?
  private var eerste: Bool { Profielen.lijst.isEmpty }

  var body: some View {
    VStack(alignment: .leading, spacing: Ruimte.groep) {
      Text(L("Profiel toevoegen", "Add profile", "Profil hinzufügen")).font(.system(size: 17, weight: .semibold))
      if eerste {
        Text(L("Eerst jij", "You first", "Zuerst du")).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.secondary)
        velden(naam: $jijNaam, slot: $jijSlot, code: $jijCode)
        Divider()
        Text(L("Het nieuwe profiel", "The new profile", "Das neue Profil")).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.secondary)
      }
      velden(naam: $naam, slot: $slot, code: $code)
      if let fout { Text(fout).font(.system(size: 12.5)).foregroundStyle(.secondary) }
      HStack {
        Spacer()
        Button(L("Annuleer", "Cancel", "Abbrechen")) { klaar() }.buttonStyle(RandKnop())
        Button(L("Voeg toe", "Add", "Hinzufügen")) {
          if Profielen.voegToe(naam: naam, slot: slot, code: code, hoofdNaam: jijNaam, hoofdSlot: jijSlot, hoofdCode: jijCode) != nil { klaar() }
          else { fout = L("Geef een naam, en een code van 4 tot 8 cijfers.", "Enter a name, and a code of 4 to 8 digits.", "Gib einen Namen ein und einen Code mit 4 bis 8 Ziffern.") }
        }.buttonStyle(RandKnop()).keyboardShortcut(.defaultAction)
      }
    }
    .padding(Ruimte.groep + 8).frame(width: 420)
  }

  private func velden(naam: Binding<String>, slot: Binding<MeloProfiel.Slot>, code: Binding<String>) -> some View {
    VStack(alignment: .leading, spacing: Ruimte.bij) {
      TextField(L("Naam", "Name", "Name"), text: naam).textFieldStyle(.roundedBorder)
      Picker("", selection: slot) {
        Text("Touch ID").tag(MeloProfiel.Slot.touchID)
        Text(L("Code", "Code", "Code")).tag(MeloProfiel.Slot.code)
      }.pickerStyle(.segmented).labelsHidden()
      if slot.wrappedValue == .code {
        SecureField(L("Code (4 tot 8 cijfers)", "Code (4 to 8 digits)", "Code (4 bis 8 Ziffern)"), text: code).textFieldStyle(.roundedBorder)
      }
    }
  }
}
