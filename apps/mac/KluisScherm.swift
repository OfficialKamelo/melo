// Het kluisscherm (15 nov 2026, proef webklusjes), zoals de mockup "Melo Kluis" die de maker goedkeurde:
// links de lijst (Logins, Ingelogd gebleven), rechts één login met gebruikersnaam, wachtwoord (tonen en kopiëren alleen met
// Touch ID of je Mac-wachtwoord), authenticator, "Alleen op", de schakelaar "zonder te vragen" en "Wat Melo hiermee deed".
// Hoort in de zijbalk van Melo als "Kluis" (onder Melo-map), achter de schakelaar webklusjes.
import SwiftUI
import AppKit
import LocalAuthentication

@MainActor @Observable final class KluisSchermModel {
  let kluis: Inlogkluis
  let sessies: Websessies
  var keuze: Keuze?
  var versie = 0
  enum Keuze: Hashable { case login(UUID), sessie(String) }

  init(kluis: Inlogkluis? = nil, sessies: Websessies? = nil) {
    let kluis = kluis ?? .gedeeld
    self.kluis = kluis; self.sessies = sessies ?? Websessies(map: WebWereldApp().map)
    keuze = kluis.logins.first.map { .login($0.id) }
  }
  func ververs() { versie += 1 }

  /// Touch ID of je Mac-wachtwoord.
  func bevestig(_ reden: String) async -> Bool {
    let c = LAContext()
    return (try? await c.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reden)) == true
  }

  /// Kopiëren als "verborgen" (klembordbeheerders bewaren het niet), alleen op deze Mac, en na 60 seconden weg als het er dan nog staat.
  func kopieer(_ s: String) {
    let pb = NSPasteboard.general
    // Alleen op deze Mac: niet via Universeel klembord naar je iPhone of iPad (review 15 nov, M7).
    pb.prepareForNewContents(with: .currentHostOnly)
    pb.setString(s, forType: .string)
    pb.setString("", forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
    let nummer = pb.changeCount
    Task { @MainActor in
      try? await Task.sleep(for: .seconds(60))
      if pb.changeCount == nummer { pb.clearContents() }
    }
  }
}

struct KluisScherm: View {
  @State private var m = KluisSchermModel()
  @State private var toevoegen = false

  var body: some View {
    let _ = m.versie
    HStack(spacing: 0) {
      lijst.frame(width: 300)
      Divider()
      Group {
        switch m.keuze {
        case let .login(id): if let l = m.kluis.login(id) { LoginDetail(m: m, login: l) } else { leeg }
        case let .sessie(s): SessieDetail(m: m, site: s)
        case nil: leeg
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    .sheet(isPresented: $toevoegen) { LoginToevoegen(m: m) }
  }

  private var leeg: some View {
    VStack(spacing: 8) {
      Image(systemName: "lock").font(.largeTitle).foregroundStyle(.secondary)
      Text(L("Nog niets in de kluis", "Nothing in the vault yet", "Noch nichts im Tresor")).font(.headline)
      Text(L("Voeg een login toe, of log in via Melo: dan vraagt Melo of hij hem mag bewaren.",
             "Add a login, or sign in through Melo: Melo will ask to save it.",
             "Füge ein Login hinzu, oder melde dich über Melo an.")).foregroundStyle(.secondary).multilineTextAlignment(.center)
    }.frame(maxWidth: 360).frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  private var lijst: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(L("Kluis", "Vault", "Tresor")).font(.title2.bold())
        Spacer()
        Button { toevoegen = true } label: { Label(L("Voeg toe", "Add", "Hinzufügen"), systemImage: "plus") }
          .buttonStyle(.borderedProminent)
      }
      if m.kluis.onleesbaar {
        VStack(alignment: .leading, spacing: 6) {
          Label(L("De kluis is nu niet te openen. Er is niets weg.", "The vault can't be opened right now. Nothing is lost.", "Der Tresor lässt sich gerade nicht öffnen."),
                systemImage: "exclamationmark.lock")
          Button(L("Probeer opnieuw", "Try again", "Erneut versuchen")) { m.kluis.probeerOpnieuw(); m.ververs() }
        }.padding(10).background(.orange.opacity(0.12), in: .rect(cornerRadius: 10))
      }
      List(selection: $m.keuze) {
        Section(L("Logins", "Logins", "Logins")) {
          ForEach(m.kluis.logins) { l in
            HStack(spacing: 10) {
              Letter(naam: l.naam)
              VStack(alignment: .leading, spacing: 1) {
                Text(l.naam).fontWeight(.semibold)
                Text(l.gebruiker).font(.caption).foregroundStyle(.secondary)
              }
              Spacer()
              if let s = l.lek, s.keerGelekt > 0 { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            }.tag(KluisSchermModel.Keuze.login(l.id))
          }
        }
        let sessies = m.sessies.sites.filter { s in !m.kluis.logins.contains { $0.site == s } }
        if !sessies.isEmpty {
          Section(L("Ingelogd gebleven", "Still signed in", "Angemeldet geblieben")) {
            ForEach(sessies, id: \.self) { s in
              HStack(spacing: 10) {
                Image(systemName: "globe").frame(width: 32, height: 32).background(.purple.opacity(0.12), in: .rect(cornerRadius: 8)).foregroundStyle(.purple)
                VStack(alignment: .leading, spacing: 1) {
                  Text(s).fontWeight(.semibold)
                  Text(L("Websessie", "Web session", "Websitzung")).font(.caption).foregroundStyle(.secondary)
                }
              }.tag(KluisSchermModel.Keuze.sessie(s))
            }
          }
        }
      }
      .listStyle(.sidebar)
      Toggle(isOn: Binding(get: { m.kluis.lekcheckAan }, set: { aan in
        m.kluis.zetLekcheck(aan); m.ververs()
        if aan { Task { await m.kluis.controleerWachtwoorden(); m.ververs() } }
      })) {
        VStack(alignment: .leading, spacing: 2) {
          Text(L("Waarschuw bij gelekte wachtwoorden", "Warn about leaked passwords", "Bei geleakten Passwörtern warnen"))
          Text(L("Melo stuurt alleen 5 tekens van een versleutelde vingerafdruk naar Have I Been Pwned. Je wachtwoord gaat niet mee.",
                 "Melo only sends 5 characters of a scrambled fingerprint to Have I Been Pwned. Your password never leaves.",
                 "Melo sendet nur 5 Zeichen eines verschlüsselten Fingerabdrucks an Have I Been Pwned."))
            .font(.caption).foregroundStyle(.secondary)
        }
      }.toggleStyle(.switch)
      Label(L("Versleuteld in de Sleutelhanger van deze Mac. Gaat nooit van je Mac af, ook niet naar Kamelo.",
              "Encrypted in this Mac's Keychain. Never leaves your Mac, not even to Kamelo.",
              "Verschlüsselt im Schlüsselbund dieses Macs. Verlässt nie deinen Mac."), systemImage: "lock.shield")
        .font(.caption).foregroundStyle(.secondary)
    }
    .padding(16)
  }
}

private struct Letter: View {
  let naam: String
  var body: some View {
    Text(String(naam.prefix(1)).uppercased()).fontWeight(.bold)
      .frame(width: 32, height: 32).background(.orange.opacity(0.15), in: .rect(cornerRadius: 8)).foregroundStyle(.orange)
  }
}

private struct LoginDetail: View {
  let m: KluisSchermModel
  let login: KluisLogin
  @State private var getoond: String?
  @State private var wissen = false

  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack(spacing: 14) {
        Letter(naam: login.naam).scaleEffect(1.35).frame(width: 44, height: 44)
        VStack(alignment: .leading, spacing: 2) {
          Text(login.naam).font(.title3.bold())
          Text(login.host).foregroundStyle(.secondary)
        }
      }
      if let s = login.lek, !s.inOrde {
        Label(s.keerGelekt > 0
              ? L("Dit wachtwoord staat in een bekend lek. Verander het op \(login.host).", "This password is in a known breach. Change it on \(login.host).", "Dieses Passwort ist in einem bekannten Leck.")
              : L("Dit wachtwoord is zwak of gebruik je ook elders.", "This password is weak or used elsewhere.", "Dieses Passwort ist schwach oder wird anderswo benutzt."),
              systemImage: "exclamationmark.triangle.fill")
          .padding(12).frame(maxWidth: .infinity, alignment: .leading).background(.orange.opacity(0.12), in: .rect(cornerRadius: 10))
      }
      Grid(alignment: .leading, horizontalSpacing: 28, verticalSpacing: 14) {
        GridRow {
          veld(L("Gebruikersnaam", "Username", "Benutzername")) { Text(login.gebruiker).textSelection(.enabled) }
          veld(L("Wachtwoord", "Password", "Passwort")) {
            HStack {
              Text(getoond ?? "••••••••••").monospaced()
              Spacer()
              Button { Task { await toon() } } label: { Image(systemName: getoond == nil ? "eye" : "eye.slash") }
                .help(L("Toon met Touch ID", "Show with Touch ID", "Mit Touch ID zeigen"))
              Button { Task { await kopieer() } } label: { Image(systemName: "doc.on.doc") }
                .help(L("Kopieer met Touch ID", "Copy with Touch ID", "Mit Touch ID kopieren"))
            }
          }
        }
        GridRow {
          veld(L("Code uit authenticator-app", "Authenticator code", "Code aus Authenticator-App")) {
            Text(login.heeftCode ? L("Bewaard (vraagt Touch ID)", "Saved (asks Touch ID)", "Gespeichert") : L("Niet bewaard", "Not saved", "Nicht gespeichert"))
              .foregroundStyle(login.heeftCode ? .primary : .secondary)
          }
          veld(L("Alleen op", "Only on", "Nur auf")) { Text(login.origins.compactMap { URL(string: $0)?.host() }.joined(separator: ", ")) }
        }
      }
      Toggle(isOn: Binding(get: { login.zonderVragen }, set: { m.kluis.zetZonderVragen(login.id, $0); m.ververs() })) {
        VStack(alignment: .leading, spacing: 3) {
          Text(L("Melo mag hiermee inloggen zonder te vragen", "Melo may sign in with this without asking", "Melo darf sich damit ohne Nachfrage anmelden")).fontWeight(.semibold)
          Text(L("Alleen voor klusjes die jij vraagt op deze site, zoals facturen ophalen. Betalen vraagt altijd eerst.",
                 "Only for tasks you ask for on this site, like getting invoices. Paying always asks first.",
                 "Nur für Aufgaben, um die du auf dieser Seite bittest. Bezahlen fragt immer zuerst."))
            .font(.callout).foregroundStyle(.secondary)
        }
      }
      .toggleStyle(.switch).padding(14).background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))

      VStack(alignment: .leading, spacing: 10) {
        Text(L("Wat Melo hiermee deed", "What Melo did with this", "Was Melo damit gemacht hat")).font(.headline)
        let regels = m.kluis.logboek(login.id).prefix(30)
        if regels.isEmpty { Text(L("Nog niets.", "Nothing yet.", "Noch nichts.")).foregroundStyle(.secondary) }
        ForEach(Array(regels)) { r in
          HStack(alignment: .top, spacing: 12) {
            Image(systemName: icoon(r.wat)).frame(width: 28, height: 28).background(.quaternary, in: .circle).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 3) {
              Text(r.titel).fontWeight(.semibold)
              Text("\(r.wanneer.formatted(date: .abbreviated, time: .shortened)) · \(r.reden.tekst)").font(.callout).foregroundStyle(.secondary)
            }
          }
        }
      }
      Spacer()
      HStack(spacing: 18) {
        Button(L("Verwijder login", "Delete login", "Login löschen"), role: .destructive) { wissen = true }.buttonStyle(.link).foregroundStyle(.red)
        Button(L("Log uit bij deze site", "Sign out of this site", "Von dieser Seite abmelden")) {
          Task { await m.sessies.vergeet(login.host); m.ververs() }
        }.buttonStyle(.link)
      }
    }
    .padding(.horizontal, 34).padding(.vertical, 26)
    .onChange(of: login.id) { getoond = nil }
    .confirmationDialog(L("Login voor \(login.site) verwijderen?", "Delete login for \(login.site)?", "Login für \(login.site) löschen?"), isPresented: $wissen) {
      Button(L("Verwijder", "Delete", "Löschen"), role: .destructive) { m.kluis.wis(login.id); m.keuze = nil; m.ververs() }
    } message: {
      Text(L("Het wachtwoord, de code en wat Melo ermee deed gaan weg van deze Mac.", "The password, code and history are removed from this Mac.", "Passwort, Code und Verlauf werden entfernt."))
    }
  }

  private func veld<V: View>(_ titel: String, @ViewBuilder _ inhoud: () -> V) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(titel).font(.caption).foregroundStyle(.secondary)
      inhoud()
    }
    .frame(minWidth: 220, alignment: .leading).padding(.vertical, 4)
  }

  private func icoon(_ w: KluisRegel.Wat) -> String {
    switch w {
    case .ingelogd, .code: "key"
    case .bewaard: "plus"
    case .gewijzigd: "pencil"
    case .getoond: "eye"
    case .gekopieerd: "doc.on.doc"
    case .geweigerd: "hand.raised"
    case .mislukt: "xmark.circle"
    case .lek: "exclamationmark.triangle"
    }
  }

  private func toon() async {
    if getoond != nil { getoond = nil; return }
    guard await m.bevestig(L("Toon het wachtwoord voor \(login.site)", "Show the password for \(login.site)", "Passwort für \(login.site) zeigen")),
          let w = m.kluis.wachtwoord(login.id) else { return }
    getoond = w.onthul()   // jij vroeg het, na Touch ID; 30 seconden in beeld
    m.kluis.log(login, .getoond, host: login.host, reden: .jijToonde); m.ververs()
    // Na 30 seconden weer verborgen.
    try? await Task.sleep(for: .seconds(30)); getoond = nil
  }

  private func kopieer() async {
    guard await m.bevestig(L("Kopieer het wachtwoord voor \(login.site)", "Copy the password for \(login.site)", "Passwort für \(login.site) kopieren")),
          let w = m.kluis.wachtwoord(login.id) else { return }
    m.kopieer(w.onthul())   // jij vroeg het, na Touch ID
    m.kluis.log(login, .gekopieerd, host: login.host, reden: .jijToonde); m.ververs()
  }
}

private struct SessieDetail: View {
  let m: KluisSchermModel
  let site: String
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text(site).font(.title3.bold())
      Text(L("Melo's browser is hier nog ingelogd (cookies), los van Safari. Er staat geen wachtwoord in de kluis.",
             "Melo's browser is still signed in here (cookies), separate from Safari. No password is in the vault.",
             "Melos Browser ist hier noch angemeldet (Cookies), getrennt von Safari."))
        .foregroundStyle(.secondary)
      Button(L("Log uit bij deze site", "Sign out of this site", "Von dieser Seite abmelden")) {
        Task { await m.sessies.vergeet(site); m.keuze = nil; m.ververs() }
      }
      Spacer()
    }.padding(.horizontal, 34).padding(.vertical, 26)
  }
}

private struct LoginToevoegen: View {
  let m: KluisSchermModel
  @Environment(\.dismiss) private var weg
  @State private var naam = ""
  @State private var adres = ""
  @State private var gebruiker = ""
  @State private var wachtwoord = ""
  @State private var code = ""
  @State private var fout: String?
  init(m: KluisSchermModel) { self.m = m }

  var body: some View {
    Form {
      TextField(L("Naam", "Name", "Name"), text: $naam, prompt: Text("Vattenfall"))
      TextField(L("Website", "Website", "Website"), text: $adres, prompt: Text("https://mijn.vattenfall.nl"))
      TextField(L("Gebruikersnaam", "Username", "Benutzername"), text: $gebruiker)
      SecureField(L("Wachtwoord", "Password", "Passwort"), text: $wachtwoord)
      SecureField(L("Authenticator-sleutel (mag leeg)", "Authenticator key (optional)", "Authenticator-Schlüssel (optional)"), text: $code)
      if let fout { Text(fout).foregroundStyle(.red) }
    }
    .formStyle(.grouped).frame(width: 440)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) { Button(L("Annuleer", "Cancel", "Abbrechen")) { weg() } }
      ToolbarItem(placement: .confirmationAction) {
        Button(L("Bewaar", "Save", "Speichern")) { bewaar() }.disabled(adres.isEmpty || gebruiker.isEmpty || wachtwoord.isEmpty)
      }
    }
  }

  private func bewaar() {
    let a = adres.contains("://") ? adres : "https://" + adres
    guard let u = URL(string: a.trimmingCharacters(in: .whitespaces)), Inlogkluis.origin(u) != nil else {
      fout = L("Gebruik een https-adres, zoals https://mijn.vattenfall.nl", "Use an https address, like https://example.com", "Verwende eine https-Adresse."); return
    }
    do {
      let l = try m.kluis.voegToe(naam: naam, adres: u, gebruiker: gebruiker, wachtwoord: wachtwoord, code: code.isEmpty ? nil : code)
      wachtwoord = ""; code = ""
      m.keuze = .login(l.id); m.ververs(); weg()
      Task { await m.kluis.controleerWachtwoorden(); m.ververs() }
    } catch {
      fout = L("Bewaren lukte niet. Klopt de authenticator-sleutel?", "Saving failed. Is the authenticator key right?", "Speichern fehlgeschlagen.")
    }
  }
}
