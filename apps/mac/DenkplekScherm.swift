// Instellingen › Waar Melo denkt, het label bovenaan het gesprek en het bewijsblad (28 nov 2026, mockup schermen 5, 5b, 5c en 7:
// https://claude.ai/artifact/UVxkCGkacXm8g84P9PwGft). Alles in de lijst is privé: groen "Versleuteld" = in de Tinfoil-kluis,
// "Op je Mac" = niets gaat het internet op. OpenAI, Anthropic en Gemini staan er bewust niet in.
import SwiftUI

enum DenkplekKleur {
  static let groen = Color(hex: 0x1A7F3C)
}

/// "● Versleuteld" of "● Op je Mac", klein naast de naam.
struct DenkplekLabel: View {
  let privacy: Denkplek.Privacy
  var body: some View {
    HStack(spacing: Ruimte.tegen) {
      Circle().frame(width: 6, height: 6)
      Text(privacy == .versleuteld ? L("Versleuteld", "Encrypted", "Verschlüsselt") : L("Op je Mac", "On your Mac", "Auf deinem Mac"))
    }
    .font(.system(size: 11, weight: .medium))
    .foregroundStyle(privacy == .versleuteld ? DenkplekKleur.groen : Color.secondary)
    .accessibilityElement(children: .combine)
  }
}

struct InstDenkplek: View {
  @State private var plek = DenkplekKeuze.huidig
  @State private var meer = false
  @ObservedObject private var stand = DenkplekStand.gedeeld
  // Je eigen Tinfoil-sleutel
  @State private var tinfoilSleutel = ""
  @State private var heeftSleutel = DenkplekSleutels.lees(DenkplekSleutels.tinfoil) != nil
  @State private var eigenUitslag: String?
  @State private var eigenGoed = false
  // Je eigen server
  @State private var adres = UserDefaults.standard.string(forKey: DenkplekKeuze.serverSleutel) ?? EigenServer.ollama
  @State private var serverSleutel = ""
  @State private var modellen: [EigenServer.Model] = []
  @State private var serverModel = ""
  @State private var serverUitslag: String?
  @State private var serverGoed = false
  @State private var bezig = false

  private var kluisModel: String {
    switch plek { case .meloKluis(let m), .eigenTinfoil(let m): m; default: Denkplek.standaardModel }
  }

  var body: some View {
    InstVorm {
      // Eén kaart met de keuzes, zoals de modellijsten op Mobbin (Descript › AI models, Base44 › Select model): icoon, naam met
      // label, één korte regel, rechts een vinkje. 28 nov: "maak het design strakker".
      Section {
        VStack(spacing: 0) {
          keuzeRij("lock.shield", L("Melo Kluis", "Melo Vault", "Melo-Tresor"), privacy: .versleuteld,
                   uitleg: DenkplekLijnen.pro
                     ? [KluisNiveau.huidig.model, KluisNiveau.huidig.sterk()].compactMap { $0.flatMap { KluisModel.met($0)?.naam } }.joined(separator: " + ")
                     : L("Zit in Pro. Zonder Pro denkt Melo op deze Mac.", "Part of Pro. Without Pro, Melo thinks on this Mac.", "Gehört zu Pro. Ohne Pro denkt Melo auf diesem Mac."),
                   aan: { if case .meloKluis = plek { true } else { false } }) { plek = .meloKluis(model: kluisModel) }
          Divider().padding(.leading, 44)
          keuzeRij("server.rack", L("Je eigen server", "Your own server", "Dein eigener Server"), privacy: .opToestel,
                   uitleg: "Ollama, LM Studio, llama.cpp, vLLM",
                   server: true, aan: { if case .eigenServer = plek { true } else { false } }) { serverUitslag = nil }
          Divider().padding(.leading, 44)
          keuzeRij("laptopcomputer", L("Op deze Mac", "On this Mac", "Auf diesem Mac"), privacy: .opToestel,
                   uitleg: L("Het model dat bij AI gekozen is.", "The model chosen under AI.", "Das unter KI gewählte Modell."),
                   aan: { plek == .toestel }) { plek = .toestel }
          // Je eigen Tinfoil-sleutel alleen onder Meer (28 nov: "één gedeelde sleutel ... dit sws").
          if meer || { if case .eigenTinfoil = plek { true } else { false } }() {
            Divider().padding(.leading, 44)
            keuzeRij("key", L("Je eigen Tinfoil-sleutel", "Your own Tinfoil key", "Dein eigener Tinfoil-Schlüssel"), privacy: .versleuteld,
                     uitleg: L("Je eigen Tinfoil-abonnement. Dezelfde kluis, rechtstreeks.", "Your own Tinfoil plan. The same vault, directly.", "Dein eigenes Tinfoil-Abo. Derselbe Tresor, direkt."),
                     aan: { if case .eigenTinfoil = plek { true } else { false } }) { plek = .eigenTinfoil(model: kluisModel) }
          }
        }
        .padding(.horizontal, -12).padding(.vertical, -10)   // de kaart komt van InstVorm
      } footer: {
        if !(meer || { if case .eigenTinfoil = plek { true } else { false } }()) {
          Button { meer = true } label: {
            HStack(spacing: Ruimte.tegen) { Text(L("Meer", "More", "Mehr")); Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)) }
              .contentShape(Rectangle())
          }.buttonStyle(.plain)
        }
      }
      // Een model kiezen kan alleen met je eigen Tinfoil-sleutel; bij Melo Kluis volgt het model je abonnement (KluisNiveau).
      if case .eigenTinfoil = plek {
        Section(L("Model in de kluis", "Model in the vault", "Modell im Tresor")) {
          InstRij(titel: L("Model", "Model", "Modell"), uitleg: KluisModel.met(kluisModel)?.regel) {
            Picker("", selection: Binding(get: { kluisModel }, set: { m in
              if case .eigenTinfoil = plek { plek = .eigenTinfoil(model: m) } else { plek = .meloKluis(model: m) }
            })) {
              ForEach(KluisModel.alle) { Text($0.naam).tag($0.id) }
            }
            .labelsHidden().fixedSize()
          }
        }
      }
      if case .eigenTinfoil = plek { eigenTinfoilSectie }
      if serverOpen { eigenServerSectie }
      if plek.gaatNaarKluis {
        Section {
          InstRij(titel: L("Controle van de kluis", "Vault check", "Prüfung des Tresors"),
                  regel: stand.bewijs.map { L("Gecontroleerd om \(tijd($0.gecontroleerd))", "Checked at \(tijd($0.gecontroleerd))", "Geprüft um \(tijd($0.gecontroleerd))") }
                    ?? L("Melo stuurt pas iets als de controle lukt.", "Melo only sends something once the check passes.", "Melo sendet erst, wenn die Prüfung klappt.")) {
            HStack(spacing: Ruimte.bij) {
              if stand.bewijs != nil { Button(L("Bekijk", "View", "Ansehen")) { stand.bewijsOpen = true } }
              Button(L("Controleer nu", "Check now", "Jetzt prüfen")) { controleer() }.disabled(bezig)
            }
          }
        }
      }
    }
    .onChange(of: plek) { _, nieuw in DenkplekKeuze.huidig = nieuw }
    .sheet(isPresented: $stand.bewijsOpen) { BewijsBlad() }
  }

  /// "Je eigen server" is open zolang hij gekozen is of nog verbonden wordt. Hij wordt pas de keuze na een geslaagde test.
  @State private var serverGekozen = false
  private var serverOpen: Bool { serverGekozen || { if case .eigenServer = plek { true } else { false } }() }

  private func keuzeRij(_ icoon: String, _ titel: String, privacy: Denkplek.Privacy, uitleg: String, server: Bool = false, aan: () -> Bool, kies: @escaping () -> Void) -> some View {
    let gekozen = aan()
    return Button {
      serverGekozen = server
      kies()
    } label: {
      HStack(spacing: 12) {
        Image(systemName: icoon).font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary).frame(width: 20)
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: Ruimte.bij) { Text(titel).font(.system(size: 13, weight: .medium)); DenkplekLabel(privacy: privacy) }
          Text(uitleg).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
        }
        Spacer(minLength: Ruimte.groep)
        Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color(hex: 0x1A8CFF)).opacity(gekozen ? 1 : 0)
      }
      .padding(.horizontal, 12).padding(.vertical, 10)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(gekozen ? .isSelected : [])
  }

  @ViewBuilder private var eigenTinfoilSectie: some View {
    Section {
      InstRij(titel: L("Tinfoil-sleutel", "Tinfoil key", "Tinfoil-Schlüssel"),
              uitleg: heeftSleutel ? L("Bewaard in de sleutelhanger van deze Mac.", "Saved in this Mac’s keychain.", "Im Schlüsselbund dieses Macs gespeichert.")
                                   : L("Op tinfoil.sh onder API keys.", "On tinfoil.sh under API keys.", "Auf tinfoil.sh unter API keys.")) {
        HStack(spacing: Ruimte.bij) {
          SecureField(heeftSleutel ? "••••••••" : "tk-…", text: $tinfoilSleutel).textFieldStyle(.roundedBorder).frame(width: 200)
          Button(L("Bewaar", "Save", "Speichern")) {
            DenkplekSleutels.zet(DenkplekSleutels.tinfoil, tinfoilSleutel); tinfoilSleutel = ""
            heeftSleutel = DenkplekSleutels.lees(DenkplekSleutels.tinfoil) != nil
            Task { await DenkplekLijnen.eigen.vergeet() }
            controleer()
          }.disabled(tinfoilSleutel.trimmingCharacters(in: .whitespaces).isEmpty)
        }
      }
      if let eigenUitslag { uitslag(eigenUitslag, goed: eigenGoed) }
    } footer: {
      Text(L("Je sleutel gaat alleen naar Tinfoil. Kamelo ziet hem niet.", "Your key only goes to Tinfoil. Kamelo never sees it.", "Dein Schlüssel geht nur an Tinfoil. Kamelo sieht ihn nicht."))
    }
  }

  @ViewBuilder private var eigenServerSectie: some View {
    Section(L("Je eigen server", "Your own server", "Dein eigener Server")) {
      InstRij(titel: L("Serveradres", "Server address", "Serveradresse")) {
        TextField(EigenServer.ollama, text: $adres).textFieldStyle(.roundedBorder).frame(width: 260).font(.system(size: 12.5, design: .monospaced))
      }
      InstRij(titel: L("Sleutel", "Key", "Schlüssel"), uitleg: L("Alleen als je server erom vraagt.", "Only if your server asks for one.", "Nur wenn dein Server einen verlangt.")) {
        SecureField(L("Leeg laten", "Leave empty", "Leer lassen"), text: $serverSleutel).textFieldStyle(.roundedBorder).frame(width: 260)
      }
      InstRij(titel: "") {
        Button(bezig ? L("Bezig…", "Working…", "Läuft…") : L("Verbind", "Connect", "Verbinden")) { verbind() }.disabled(bezig)
      }
      if !modellen.isEmpty {
        InstRij(titel: L("Model", "Model", "Modell"),
                uitleg: L("\(modellen.count) modellen die tools kunnen gebruiken", "\(modellen.count) models that can use tools", "\(modellen.count) Modelle, die Tools nutzen können")) {
          Picker("", selection: $serverModel) { ForEach(modellen) { Text($0.id).tag($0.id) } }
            .labelsHidden().fixedSize()
            .onChange(of: serverModel) { _, _ in test() }
        }
        if let m = modellen.first(where: { $0.id == serverModel }), !m.genoegContext {
          uitslag(L("Werkt Melo raar of vergeet het dingen? Zet het geheugen (context) van je model op 65.536 of meer.",
                    "Does Melo act oddly or forget things? Set your model’s memory (context) to 65,536 or more.",
                    "Wirkt Melo seltsam oder vergisst Dinge? Stell den Speicher (Kontext) deines Modells auf 65.536 oder mehr."), goed: false)
        }
      }
      if let serverUitslag { uitslag(serverUitslag, goed: serverGoed) }
    }
  }

  private func uitslag(_ t: String, goed: Bool) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: Ruimte.bij) {
      Image(systemName: goed ? "checkmark.circle.fill" : "exclamationmark.circle").foregroundStyle(goed ? DenkplekKleur.groen : Color.secondary)
      Text(t).font(.system(size: 12.5)).foregroundStyle(goed ? DenkplekKleur.groen : Color.secondary).fixedSize(horizontal: false, vertical: true)
    }
  }

  private func tijd(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }

  private func controleer() {
    bezig = true
    let eigen = { if case .eigenTinfoil = plek { true } else { false } }()
    Task {
      do {
        _ = try await (eigen ? DenkplekLijnen.eigen : DenkplekLijnen.kluis).controleer()
        if eigen { eigenGoed = true; eigenUitslag = L("De kluis is gecontroleerd. Melo stuurt alleen versleuteld.", "The vault is verified. Melo only sends encrypted.", "Der Tresor ist geprüft. Melo sendet nur verschlüsselt.") }
      } catch let w as KluisWeigering {
        if eigen { eigenGoed = false; eigenUitslag = w.zin }
      } catch {
        if eigen { eigenGoed = false; eigenUitslag = KluisWeigering.controleMislukt.zin }
      }
      bezig = false
    }
  }

  private func verbind() {
    guard let u = EigenServer.adres(adres) else {
      serverGoed = false
      serverUitslag = L("Dit adres kan niet. Op het internet alleen https.", "This address won’t work. On the internet, only https.", "Diese Adresse geht nicht. Im Internet nur https.")
      return
    }
    adres = u.absoluteString
    DenkplekSleutels.zet(DenkplekSleutels.server, serverSleutel.isEmpty ? DenkplekSleutels.lees(DenkplekSleutels.server) : serverSleutel)
    bezig = true; serverUitslag = nil; modellen = []
    Task {
      do {
        let lijst = try await EigenServer(adres: u, sleutel: DenkplekSleutels.lees(DenkplekSleutels.server)).modellen()
        modellen = lijst
        serverModel = lijst.first(where: \.genoegContext)?.id ?? lijst[0].id
        bezig = false
        test()
      } catch let f as EigenServer.Fout {
        serverGoed = false; serverUitslag = f.zin; bezig = false
      } catch {
        serverGoed = false; serverUitslag = EigenServer.Fout.onbereikbaar.zin; bezig = false
      }
    }
  }

  /// Het kleine testverzoek. Lukt het, dan is dit de denkplek.
  private func test() {
    guard let u = EigenServer.adres(adres), !serverModel.isEmpty else { return }
    let model = serverModel
    bezig = true
    Task {
      do {
        try await EigenServer(adres: u, sleutel: DenkplekSleutels.lees(DenkplekSleutels.server)).test(model: model)
        serverGoed = true
        serverUitslag = L("Getest: \(model) antwoordt.", "Tested: \(model) answers.", "Getestet: \(model) antwortet.")
        plek = .eigenServer(adres: u, model: model)
      } catch let f as EigenServer.Fout {
        serverGoed = false; serverUitslag = f.zin
      } catch {
        serverGoed = false; serverUitslag = EigenServer.Fout.onbereikbaar.zin
      }
      bezig = false
    }
  }
}

/// Bovenaan het gesprek: groen "Versleuteld · gecontroleerd" als de kluis net gecontroleerd is, anders grijs. Klik = het bewijs.
/// Alleen als Melo echt in de kluis denkt (Melo Kluis met Pro, of je eigen Tinfoil-sleutel).
struct DenkplekChip: View {
  @ObservedObject private var stand = DenkplekStand.gedeeld
  var body: some View {
    let plek = DenkplekKeuze.huidig
    let inKluis: Bool = { switch plek { case .meloKluis: DenkplekLijnen.pro; case .eigenTinfoil: true; default: false } }()
    if inKluis {
      let vers = stand.bewijs?.vers() == true && !stand.mislukt
      Button { stand.bewijsOpen = true } label: {
        // 28 nov, naar "Private" rechtsboven bij Grok: een slotje en één woord, zonder rand. Groen = net gecontroleerd.
        HStack(spacing: 5) {
          Image(systemName: vers ? "lock.fill" : "lock.open").font(.system(size: 11, weight: .medium))
            .foregroundStyle(vers ? DenkplekKleur.groen : Color.secondary)
          Text(vers ? L("Privé", "Private", "Privat") : L("Niet gecontroleerd", "Not verified", "Nicht geprüft"))
        }
        .font(.system(size: 12.5, weight: .medium))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .fixedSize()
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .help(vers ? "" : L("Mislukt de controle? Dan stuurt Melo niets en zegt dat meteen.", "If the check fails, Melo sends nothing and tells you right away.", "Schlägt die Prüfung fehl, sendet Melo nichts und sagt es sofort."))
      .sheet(isPresented: $stand.bewijsOpen) { BewijsBlad() }
    }
  }
}

/// Het bewijsblad (mockup scherm 7): wat er gecontroleerd is, wie wat ziet, en waar je het zelf nakijkt.
struct BewijsBlad: View {
  @ObservedObject private var stand = DenkplekStand.gedeeld
  @Environment(\.dismiss) private var weg
  @State private var bezig = false
  var body: some View {
    let b = stand.bewijs
    let goed = b?.vers() == true && !stand.mislukt
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: Ruimte.groep - 4) {
        Image(systemName: goed ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
          .font(.system(size: 28)).foregroundStyle(goed ? DenkplekKleur.groen : Color.secondary)
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(goed ? L("De kluis is gecontroleerd", "The vault is verified", "Der Tresor ist geprüft")
                    : L("De kluis is niet gecontroleerd", "The vault isn’t verified", "Der Tresor ist nicht geprüft"))
            .font(.system(size: 15, weight: .semibold))
          Text(b.map { L("Om \($0.gecontroleerd.formatted(date: .abbreviated, time: .shortened)), op deze Mac", "At \($0.gecontroleerd.formatted(date: .abbreviated, time: .shortened)), on this Mac", "Um \($0.gecontroleerd.formatted(date: .abbreviated, time: .shortened)), auf diesem Mac") }
               ?? L("Melo stuurt pas iets als de controle lukt.", "Melo only sends something once the check passes.", "Melo sendet erst, wenn die Prüfung klappt."))
            .font(.system(size: 12)).foregroundStyle(.secondary)
        }
      }
      .padding(Ruimte.groep)
      Divider()
      VStack(spacing: 0) {
        // 29 nov: codes en vingerafdruk standaard als bolletjes, tonen met het oogje na Touch ID.
        if let b, !b.kluis.isEmpty { rij(L("De kluis", "The vault", "Der Tresor"), b.kluis) }
        if let b, !b.code.isEmpty { geheimRij(L("Code", "Code", "Code"), b.code) }
        if let b { geheimRij(L("Vingerafdruk", "Fingerprint", "Fingerabdruck"), b.kort) }
        rij(L("Je sleutels", "Your keys", "Deine Schlüssel"), L("Op deze Mac, in de sleutelhanger.", "On this Mac, in the keychain.", "Auf diesem Mac, im Schlüsselbund."))
        // Melo Kluis: één gedeelde sleutel van Kamelo, dus Tinfoil ziet niet van wie een vraag komt (28 nov). Met je eigen
        // sleutel weet Tinfoil wel dat het jouw account is.
        if case .eigenTinfoil = DenkplekKeuze.huidig {
          rij(L("Wat Tinfoil ziet", "What Tinfoil sees", "Was Tinfoil sieht"), L("Dat er een vraag was, wanneer en hoe lang. Niet wat erin staat.", "That there was a question, when, and how long. Not what’s in it.", "Dass es eine Frage gab, wann und wie lang. Nicht, was drinsteht."))
        } else {
          rij(L("Wat Tinfoil ziet", "What Tinfoil sees", "Was Tinfoil sieht"), L("Dat Kamelo een vraag stuurde, wanneer en hoe lang. Niet van wie, en niet wat erin staat.", "That Kamelo sent a question, when, and how long. Not from whom, and not what’s in it.", "Dass Kamelo eine Frage geschickt hat, wann und wie lang. Nicht von wem und nicht, was drinsteht."))
        }
        rij(L("Wat niemand ziet", "What nobody sees", "Was niemand sieht"), L("Je tekst. Ook wij niet.", "Your text. Not even us.", "Deinen Text. Auch wir nicht."))
      }
      HStack(spacing: Ruimte.bij) {
        if let url = bewijsLink(b) { Link(L("Bekijk het bewijs", "View the proof", "Nachweis ansehen"), destination: url).font(.system(size: 13)) }
        Spacer()
        Button(L("Controleer nu", "Check now", "Jetzt prüfen")) {
          bezig = true
          Task {
            let lijn = { if case .eigenTinfoil = DenkplekKeuze.huidig { DenkplekLijnen.eigen } else { DenkplekLijnen.kluis } }()
            _ = try? await lijn.controleer()
            bezig = false
          }
        }.buttonStyle(RandKnop()).disabled(bezig)
        Button(L("Klaar", "Done", "Fertig")) { weg() }.buttonStyle(RandKnop()).keyboardShortcut(.defaultAction)
      }
      .padding(Ruimte.groep)
    }
    .frame(width: 460)
  }

  private func geheimRij(_ links: String, _ rechts: String) -> some View {
    VStack(spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep - 4) {
        Text(links).font(.system(size: 13)).foregroundStyle(.secondary).frame(width: 120, alignment: .leading)
        StrakGeheim(tekst: rechts, maat: 12)
      }
      .padding(.horizontal, Ruimte.groep).padding(.vertical, 6)
      Divider()
    }
  }
  private func rij(_ links: String, _ rechts: String, mono: Bool = false) -> some View {
    VStack(spacing: 0) {
      HStack(alignment: .firstTextBaseline, spacing: Ruimte.groep - 4) {
        Text(links).font(.system(size: 13)).foregroundStyle(.secondary).frame(width: 120, alignment: .leading)
        Text(rechts).font(mono ? .system(size: 12, design: .monospaced) : .system(size: 13)).textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, Ruimte.groep).padding(.vertical, 10)
      Divider()
    }
  }

  /// De ondertekende release van de code in de kluis, op GitHub ("tinfoilsh/confidential-model-router v0.0.179").
  private func bewijsLink(_ b: KluisBewijs?) -> URL? {
    guard let delen = b?.code.split(separator: " "), let repo = delen.first, repo.contains("/") else { return nil }
    let tag = delen.count > 1 ? "/releases/tag/\(delen[1])" : ""
    return URL(string: "https://github.com/\(repo)\(tag)")
  }
}
