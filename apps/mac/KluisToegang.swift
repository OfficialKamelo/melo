// Melo Cloud: van abonnement of TestFlight naar een bewijs voor de kluis (2 dec 2026). Zelfde bestand op de iPhone (App/) en de Mac.
//
// Tester op Discord, 2 dec: "Melo Cloud is part of Pro, and this device doesn't have Pro yet", vlak nadat de onboarding
// "Je bent Pro. Je gratis week is begonnen." zei. Er waren drie gaten:
//  1. Een abonnement werd nooit een bewijs. Niets stuurde de aankoop naar POST /kluis/bewijs (zoek-relay/abonnement.js), en de
//     app verkocht eu.kamelo.melo.plus.*, terwijl de relay alleen pro, ultra en family kent.
//  2. Op de iPhone vroeg de app de TestFlight-proef alleen aan bij terugkomen naar voren (onChange zonder initial), niet bij een
//     verse start. De eerste vraag ging dus zonder bewijs weg.
//  3. De onboarding kocht niets en vroeg niets aan, maar zei wel "Je bent Pro".
// Hier gebeurt het op één plek:
//  - eerst een lopend abonnement (StoreKit 2, Transaction.currentEntitlements) → POST /kluis/bewijs;
//  - anders, in TestFlight (AppTransaction uit Sandbox) → POST /kluis/testflight (zoek-relay/testflight.js);
//  - het bewijs (48 hex, hooguit 26 uur) in de sleutelhanger (Zoekbewijs), met tot, bron, niveau en rol ernaast.
// Wanneer: bij de start, bij terugkomen, na een aankoop of verlenging (Transaction.updates), en vlak vóór een vraag aan de kluis
// als er geen bewijs is of de relay het niet meer kent (KluisLijnTinfoil.zorgVoorBewijs). Eén aanvraag tegelijk.
// Een bewijs van elders (WhatsApp, de test-Pro) blijft staan: alleen een bewijs dat hier vandaan kwam wordt vervangen of gewist.
// Toets: sh toets-kluistoegang.sh (met nep-StoreKit en nep-relay).
import Foundation
import StoreKit

/// Hoe het met de toegang tot Melo Cloud staat.
enum KluisToegangStand: String, Equatable, Sendable {
  /// Er is een geldig bewijs.
  case ok
  /// Geen lopend abonnement en geen TestFlight-proef.
  case geenAbonnement
  /// TestFlight: alle proefplekken zijn bezet (relay 403 "vol").
  case proefVol
  /// TestFlight: de 7 dagen zijn voorbij (relay 402 "proef-voorbij").
  case proefVoorbij
  /// De relay nam de aankoop niet aan (een aankoop uit de sandbox, een ander product, terugbetaald).
  case geweigerd
  /// De relay gaf geen antwoord.
  case onbereikbaar
}

enum KluisToegang {
  /// De drie abonnementen, precies zoals de relay ze kent (ABONNEMENT_PRODUCTEN in zoek-relay/abonnement.js).
  static let producten = ["eu.kamelo.melo.pro.maand", "eu.kamelo.melo.ultra.maand", "eu.kamelo.melo.family.maand"]
  static let bewijsAdres = URL(string: "https://zoek.kamelo.eu/kluis/bewijs")!
  static let testFlightAdres = URL(string: "https://zoek.kamelo.eu/kluis/testflight")!
  /// De sleutels van KluisNiveau (Denkplek.swift): het niveau en de rol die de app gebruikt om een model te kiezen.
  static let niveauSleutel = "kluisNiveau", rolSleutel = "kluisRol"

  /// Het product bij een plan uit de onboarding ("Pro", "Ultra", "Family").
  static func product(plan: String) -> String? {
    switch plan.lowercased() {
    case "pro": producten[0]
    case "ultra", "max": producten[1]
    case "family", "gezin": producten[2]
    default: nil
    }
  }

  /// Het niveau in de app (KluisNiveau: pro, max, gezin) bij het niveau uit het bewijs van de relay (pro, ultra, family).
  static func appNiveau(relay n: String) -> String {
    switch n {
    case "ultra", "max": "max"
    case "family", "gezin", "gezinplus": "gezin"
    default: "pro"
    }
  }

  // MARK: - Bronnen (in de app StoreKit en de relay, in de toets nep)

  struct Aankoop: Sendable { let jws: String; let kind: Bool }
  struct Antwoord: Sendable { let status: Int; let body: Data }
  struct Bronnen: Sendable {
    /// De lopende abonnementen op Pro, Ultra of Family, zoals Apple ze tekende.
    var aankopen: @Sendable () async -> [Aankoop]
    /// De AppTransaction als deze installatie uit TestFlight komt (Sandbox), anders nil.
    var testFlight: @Sendable () async -> String?
    /// POST {"jws": …} naar de relay; nil als er geen antwoord kwam.
    var stuur: @Sendable (_ adres: URL, _ jws: String) async -> Antwoord?
    static let leeg = Bronnen(aankopen: { [] }, testFlight: { nil }, stuur: { _, _ in nil })
  }
  nonisolated(unsafe) static var bronnen: Bronnen = .leeg
  nonisolated(unsafe) static var d: UserDefaults = .standard

  /// Wat de relay teruggaf.
  enum Uitkomst: Equatable, Sendable {
    case bewijs(String, tot: Double, n: String)
    case vol, voorbij, geweigerd, geenAntwoord
  }
  static func lees(_ a: Antwoord?) -> Uitkomst {
    guard let a else { return .geenAntwoord }
    let j = (try? JSONSerialization.jsonObject(with: a.body)) as? [String: Any]
    if a.status == 200, let b = j?["bewijs"] as? String, b.range(of: "^[0-9a-f]{48}$", options: .regularExpression) != nil,
       let tot = (j?["tot"] as? NSNumber)?.doubleValue {
      return .bewijs(b, tot: tot, n: j?["n"] as? String ?? "pro")
    }
    let fout = j?["fout"] as? String
    if a.status == 403, fout == "vol" { return .vol }
    if a.status == 402, fout == "proef-voorbij" { return .voorbij }
    // Te druk of kapot bij de relay: dat is geen nee.
    if a.status == 429 || a.status >= 500 { return .geenAntwoord }
    return .geweigerd
  }

  // MARK: - Bewaren, per profiel (Zoekbewijs.profiel)

  static func totSleutel(_ p: String) -> String { "kluisTot.\(p)" }       // ms sinds 1970, zoals de relay
  static func bronSleutel(_ p: String) -> String { "kluisBron.\(p)" }     // "abonnement" of "testflight"
  static func neeSleutel(_ p: String) -> String { "kluisNee.\(p)" }       // tot wanneer de TestFlight-proef niet opnieuw vragen (s)
  static func standSleutel(_ p: String) -> String { "kluisStand.\(p)" }

  /// De stand van de laatste keer, voor schermen (onboarding, Instellingen).
  static var laatste: KluisToegangStand? {
    Zoekbewijs.profiel().flatMap { d.string(forKey: standSleutel($0)) }.flatMap(KluisToegangStand.init(rawValue:))
  }

  /// Het bewijs van de TestFlight-proef van 30 nov (Zoekbewijs.haalTestFlight) heette anders; één keer overzetten.
  private static func verhuisOud(_ p: String) {
    let oud = "testflightTot.\(p)"
    if d.object(forKey: oud) != nil {
      if d.object(forKey: totSleutel(p)) == nil, Zoekbewijs.waarde != nil {
        d.set(d.double(forKey: oud), forKey: totSleutel(p))
        d.set("testflight", forKey: bronSleutel(p))
      }
      d.removeObject(forKey: oud)
    }
    d.removeObject(forKey: "testflightNee.\(p)")
  }

  private static func bewaar(_ b: String, tot: Double, bron: String, niveau: String, rol: String, _ p: String) {
    Zoekbewijs.waarde = b
    d.set(tot, forKey: totSleutel(p))
    d.set(bron, forKey: bronSleutel(p))
    d.set(niveau, forKey: niveauSleutel)
    d.set(rol, forKey: rolSleutel)
    d.removeObject(forKey: neeSleutel(p))
    Zoekbewijs.bewaarProefReden(nil)
  }

  private static func wis(_ p: String) {
    Zoekbewijs.waarde = nil
    for k in [totSleutel(p), bronSleutel(p)] { d.removeObject(forKey: k) }
    for k in [niveauSleutel, rolSleutel] { d.removeObject(forKey: k) }
  }

  private static func onthoud(_ s: KluisToegangStand, _ p: String) -> KluisToegangStand {
    d.set(s.rawValue, forKey: standSleutel(p))
    return s
  }

  // MARK: - Zorgen voor een bewijs

  /// Zorgt dat er een geldig bewijs is, of zegt waarom niet. `dwing`: ook als er een bewijs is (de relay kende het niet meer,
  /// of er is net iets gekocht). Eén aanvraag tegelijk: wie tijdens een lopende aanvraag vraagt, krijgt dezelfde uitslag.
  static func zorg(dwing: Bool = false, nu: Date = Date()) async -> KluisToegangStand {
    await één.doe { await werk(dwing: dwing, nu: nu) }
  }

  private actor Eén {
    var lopend: Task<KluisToegangStand, Never>?
    func doe(_ f: @escaping @Sendable () async -> KluisToegangStand) async -> KluisToegangStand {
      if let t = lopend { return await t.value }
      let t = Task { await f() }
      lopend = t
      let s = await t.value
      lopend = nil
      return s
    }
  }
  private static let één = Eén()

  static func werk(dwing: Bool, nu: Date) async -> KluisToegangStand {
    guard let p = Zoekbewijs.profiel() else { return .geenAbonnement }
    verhuisOud(p)
    let nuMs = nu.timeIntervalSince1970 * 1000
    let bron = d.string(forKey: bronSleutel(p))
    let tot = d.double(forKey: totSleutel(p))
    let heeft = Zoekbewijs.waarde != nil
    // Een bewijs van elders (WhatsApp, test-Pro): niet aanraken, tenzij de relay het niet meer kende.
    if heeft, bron == nil, !dwing { return onthoud(.ok, p) }
    // Een eigen bewijs dat nog ruim een uur geldt: niets vragen.
    if heeft, bron != nil, !dwing, tot > nuMs + 3_600_000 { return onthoud(.ok, p) }

    var stand = KluisToegangStand.geenAbonnement
    // 1. Een lopend abonnement (ook via Delen met gezin).
    for a in await bronnen.aankopen() {
      switch lees(await bronnen.stuur(bewijsAdres, a.jws)) {
      case let .bewijs(b, t, n):
        bewaar(b, tot: t, bron: "abonnement", niveau: appNiveau(relay: n), rol: a.kind ? "kind" : "ouder", p)
        return onthoud(.ok, p)
      case .geenAntwoord: stand = .onbereikbaar
      default: if stand == .geenAbonnement { stand = .geweigerd }
      }
    }
    // 2. De TestFlight-proef: 7 dagen Pro. Na "vol" een uur niet opnieuw vragen, na "voorbij" een dag.
    if d.double(forKey: neeSleutel(p)) > nu.timeIntervalSince1970 {
      if stand == .geenAbonnement || stand == .geweigerd,
         let oud = d.string(forKey: standSleutel(p)).flatMap(KluisToegangStand.init(rawValue:)), oud == .proefVol || oud == .proefVoorbij {
        stand = oud
      }
    } else if let jws = await bronnen.testFlight() {
      switch lees(await bronnen.stuur(testFlightAdres, jws)) {
      case let .bewijs(b, t, n):
        bewaar(b, tot: t, bron: "testflight", niveau: appNiveau(relay: n), rol: "ouder", p)
        return onthoud(.ok, p)
      case .vol:
        // De reden ook bewaren (Zoekbewijs.proefReden): een 401 in de chat zegt dan "proef vol", niet "geen Pro" (KluisWeigering.van).
        d.set(nu.addingTimeInterval(3600).timeIntervalSince1970, forKey: neeSleutel(p)); stand = .proefVol
        Zoekbewijs.bewaarProefReden("vol")
      case .voorbij:
        d.set(nu.addingTimeInterval(86400).timeIntervalSince1970, forKey: neeSleutel(p)); stand = .proefVoorbij
        Zoekbewijs.bewaarProefReden("proef-voorbij")
      case .geenAntwoord: if stand == .geenAbonnement || stand == .geweigerd { stand = .onbereikbaar }
      case .geweigerd: if stand == .geenAbonnement { stand = .geweigerd }
      }
    }
    // 3. Geen nieuw bewijs.
    if heeft, bron != nil {
      // Ons eigen bewijs: houden zolang het geldt en de relay alleen even weg was. Anders weg: geen abonnement meer.
      if stand == .onbereikbaar, tot > nuMs, !dwing { return onthoud(.ok, p) }
      wis(p)
    }
    // Een bewijs van elders dat de relay niet meer kende (dwing) blijft staan: WhatsApp beheert dat zelf. De stand zegt wat er is.
    return onthoud(stand, p)
  }

  // MARK: - WhatsApp (een bewijs van elders)

  /// WhatsApp (wa.kamelo.eu) geeft bij elke start zijn eigen Pro-bewijs, of nil zonder WhatsApp Pro. Tot 2 dec schreef
  /// WhatsApp.swift dat rechtstreeks in Zoekbewijs: zonder WhatsApp Pro wiste elke start zo het bewijs van je abonnement
  /// (review 2 dec). Nu: een bewijs uit een abonnement of de proef gaat voor; WhatsApp vult alleen aan of ruimt zijn eigen op.
  /// Wissen gaat via de vingerafdruk in Zoekbewijs (zetVanWhatsApp/wisVanWhatsApp): alleen een bewijs dat echt van WhatsApp
  /// kwam, nooit de test-Pro of een ander bewijs van elders. Eén mechanisme op de iPhone en de Mac.
  static func vanWhatsApp(_ b: String?, nu: Date = Date()) {
    guard let p = Zoekbewijs.profiel() else { return }
    let eigen = d.string(forKey: bronSleutel(p)) != nil && Zoekbewijs.waarde != nil
      && d.double(forKey: totSleutel(p)) > nu.timeIntervalSince1970 * 1000
    if eigen { return }
    if let b, !b.isEmpty {
      Zoekbewijs.zetVanWhatsApp(b)
      for k in [totSleutel(p), bronSleutel(p)] { d.removeObject(forKey: k) }
    } else if d.string(forKey: bronSleutel(p)) == nil {
      Zoekbewijs.wisVanWhatsApp()
    }
  }

  // MARK: - Teksten

  /// Wat de onboarding zegt na Kies je plan: kop, regel en de kleine regel eronder.
  static func klaarTekst(_ s: KluisToegangStand, plan: String, testFlight: Bool) -> (kop: String, regel: String, klein: String?) {
    switch s {
    case .ok where testFlight:
      (L("Je bent Pro.", "You’re Pro."), L("Je 7 dagen zijn begonnen.", "Your 7 days have started."),
       L("TestFlight: iedereen test met Pro. Er wordt niets afgeschreven.", "TestFlight: everyone tests with Pro. Nothing is charged."))
    case .ok:
      (L("Je bent \(plan).", "You’re \(plan)."), L("Je gratis week is begonnen.", "Your free week has started."), nil)
    case .proefVol:
      (L("Bijna klaar.", "Almost there."), L("De TestFlight-proef is vol. Melo Cloud werkt zodra er een plek vrijkomt.", "The TestFlight trial is full. Melo Cloud works as soon as a spot opens up."), nil)
    case .proefVoorbij:
      (L("Bijna klaar.", "Almost there."), L("Je 7 dagen Pro van TestFlight zijn voorbij.", "Your 7 days of Pro from TestFlight are over."), nil)
    case .onbereikbaar:
      (L("Bijna klaar.", "Almost there."), L("Melo kon je proef nog niet starten. Bij je eerste vraag probeert hij het opnieuw.", "Melo couldn’t start your trial yet. It tries again with your first question."), nil)
    case .geenAbonnement, .geweigerd:
      (L("Bijna klaar.", "Almost there."), L("Er is nog geen abonnement op dit toestel. Melo Cloud zit in Pro, Ultra en Family.", "There’s no subscription on this device yet. Melo Cloud comes with Pro, Ultra and Family."), nil)
    }
  }
}

// MARK: - StoreKit en de relay (de echte bronnen)

extension KluisToegang {
  static let echt = Bronnen(
    aankopen: {
      var uit: [Aankoop] = []
      for await r in StoreKit.Transaction.currentEntitlements {
        guard case .verified(let t) = r, producten.contains(t.productID), t.revocationDate == nil else { continue }
        uit.append(Aankoop(jws: r.jwsRepresentation, kind: t.ownershipType == .familyShared))
      }
      return uit
    },
    testFlight: {
      guard let r = try? await AppTransaction.shared, case .verified(let t) = r, t.environment == .sandbox else { return nil }
      return r.jwsRepresentation
    },
    stuur: { adres, jws in
      var v = URLRequest(url: adres, timeoutInterval: 15)
      v.httpMethod = "POST"
      v.setValue("application/json", forHTTPHeaderField: "Content-Type")
      v.httpBody = try? JSONSerialization.data(withJSONObject: ["jws": jws])
      guard let (data, a) = try? await URLSession.shared.data(for: v), let h = a as? HTTPURLResponse else { return nil }
      return Antwoord(status: h.statusCode, body: data)
    })

  /// Luisteren naar aankopen van elders (verlengd, Delen met gezin, terugbetaald, gekocht op een ander toestel): dan meteen een
  /// vers bewijs. Rondt de transactie af (Apple levert hem anders opnieuw).
  static func luister() -> Task<Void, Never> {
    Task.detached {
      for await u in StoreKit.Transaction.updates {
        guard case .verified(let t) = u, producten.contains(t.productID) else { continue }
        _ = await zorg(dwing: true)
        await t.finish()
      }
    }
  }

  enum Koop: Equatable, Sendable { case klaar, geannuleerd, wacht, mislukt(String) }

  /// Kopen in het venster van Apple (Kies je plan), met de gratis week als introductieaanbod in App Store Connect. Na een
  /// gelukte aankoop meteen het bewijs bij de relay.
  @MainActor static func koop(plan: String) async -> Koop {
    guard let id = product(plan: plan) else { return .mislukt(L("Dit plan bestaat niet.", "This plan doesn’t exist.")) }
    guard let p = try? await Product.products(for: [id]).first else {
      return .mislukt(L("De App Store is nu niet bereikbaar. Probeer het zo nog eens.", "The App Store isn’t reachable right now. Try again in a moment."))
    }
    do {
      switch try await p.purchase() {
      case .success(let r):
        guard case .verified(let t) = r else { return .mislukt(L("Apple kon de aankoop niet bevestigen.", "Apple couldn’t confirm the purchase.")) }
        await t.finish()
        let s = await zorg(dwing: true)
        return s == .ok ? .klaar : .mislukt(klaarTekst(s, plan: plan, testFlight: false).regel)
      case .pending: return .wacht
      case .userCancelled: return .geannuleerd
      @unknown default: return .geannuleerd
      }
    } catch {
      return .mislukt(L("Kopen lukte niet. Probeer het zo nog eens.", "The purchase didn’t go through. Try again in a moment."))
    }
  }

  /// Herstel aankopen (Apple vraagt deze knop): de App Store opnieuw vragen wat je hebt, en dan het bewijs.
  static func herstel() async -> KluisToegangStand {
    try? await AppStore.sync()
    return await zorg(dwing: true)
  }
}

extension Zoekbewijs {
  /// Sinds 2 dec: KluisToegang.zorg (eerst een abonnement, dan de TestFlight-proef). Blijft voor de bestaande aanroepen.
  static func haalTestFlight() async { _ = await KluisToegang.zorg() }
}
