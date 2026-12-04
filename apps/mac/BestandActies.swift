// Bestanden ordenen na jouw ja: OneDrive en Dropbox (15 nov 2026: "dit moet ook zo bij alle andere connectors").
// Hetzelfde patroon als MailActies en AgendaActies: de code leest de opdracht in jouw vraag en zoekt de bestanden, jij vinkt
// af op de kaart, de app kijkt na of het echt zo is, en één knop zet het terug.
// - OneDrive (Graph, Files.ReadWrite: één keer opnieuw inloggen, Microsoft.bestandenSchrijfSleutel): verplaatsen, hernoemen,
//   een map maken, naar de Prullenbak (DELETE gaat naar de Prullenbak van OneDrive; terugzetten met restore, dat kan Graph
//   alleen bij een persoonlijk OneDrive), een deellink alleen-lezen met einddatum, en stoppen met delen.
// - Dropbox (API v2): move_v2 (verplaatsen en hernoemen), create_folder_v2, delete_v2 (30 dagen terug te zetten met
//   restore, op de laatste versie), create_shared_link_with_settings (alleen-lezen, einddatum) en revoke_shared_link.
//   De Dropbox-app "Melo by Kamelo" heeft nu alleen leesrechten: voor deze acties moeten in de App Console
//   files.content.write en sharing.write aan. Tot dan zegt Melo dat eerlijk (missing_scope).
// Nooit definitief wissen. Een deellink geeft anderen toegang: daarom de verstuur-kaart.
// Toets: sh toets-bestandacties.sh (nagebootste Graph en Dropbox). Hetzelfde bestand in melo-ios en melo-mac.
import Foundation

enum BestandBron: String, Sendable { case onedrive, dropbox
  var naam: String { self == .onedrive ? "OneDrive" : "Dropbox" }
}

struct BestandDoel: Equatable, Sendable, Identifiable {
  var bron: BestandBron
  /// OneDrive: de item-id. Dropbox: het pad (path_lower of path_display).
  var id: String
  var naam: String
  /// De map waar hij staat: OneDrive de id van de map, Dropbox het pad van de map.
  var map: String
  var mapNaam = ""
  var gewijzigd: Date? = nil
  var isMap = false
  /// Na een deellink: de id van de toestemming (OneDrive) of de link (Dropbox), om hem weer in te trekken.
  var link = ""
  /// Na verwijderen in Dropbox: de versie om terug te zetten.
  var versie = ""
  /// Na een deellink: het adres om te delen.
  var adres = ""
}

enum BestandActies {
  enum Actie: Equatable, Sendable {
    case verplaats(naar: String), hernoem(naar: String), nieuweMap(String), prullenbak, deellink(dagen: Int), stopDelen, terugzetten
    /// Terug naar de map waar hij stond (id bij OneDrive, pad bij Dropbox): alleen voor terugzetten.
    case terugNaarMap(id: String, naam: String)
    func kop(_ n: Int, naam: String = "") -> String {
      let b = n == 1 ? L("1 bestand", "1 file", "1 Datei") : L("\(n) bestanden", "\(n) files", "\(n) Dateien")
      switch self {
      case .verplaats(let m): return b + L(" naar \(m)", " to \(m)", " nach \(m)")
      case .hernoem(let x): return L("\(naam) hernoemen naar \(x)", "Rename \(naam) to \(x)", "\(naam) umbenennen in \(x)")
      case .nieuweMap(let m): return L("Map \(m) maken", "Create folder \(m)", "Ordner \(m) anlegen")
      case .prullenbak: return b + L(" naar de Prullenbak", " to the Trash", " in den Papierkorb")
      case .deellink(let d): return L("Deellink voor \(b), \(d) dagen geldig", "Share link for \(b), valid \(d) days", "Freigabelink für \(b), \(d) Tage gültig")
      case .stopDelen: return L("Stoppen met delen: \(b)", "Stop sharing: \(b)", "Freigabe beenden: \(b)")
      case .terugzetten: return b + L(" terugzetten", " restore", " wiederherstellen")
      case .terugNaarMap(_, let m): return b + L(" terug naar \(m)", " back to \(m)", " zurück nach \(m)")
      }
    }
    func gedaan(_ n: Int) -> String {
      let een = n == 1
      let b = een ? L("1 bestand", "1 file", "1 Datei") : L("\(n) bestanden", "\(n) files", "\(n) Dateien")
      switch self {
      case .verplaats(let m): return b + L(een ? " staat in \(m)" : " staan in \(m)", een ? " is in \(m)" : " are in \(m)", " in \(m)")
      case .hernoem(let x): return L("Heet nu \(x)", "Now called \(x)", "Heißt jetzt \(x)")
      case .nieuweMap(let m): return L("Map \(m) gemaakt", "Folder \(m) created", "Ordner \(m) angelegt")
      case .prullenbak: return b + L(een ? " staat in de Prullenbak" : " staan in de Prullenbak", een ? " is in the Trash" : " are in the Trash", " im Papierkorb")
      case .deellink: return L("Deellink gemaakt", "Share link created", "Freigabelink erstellt")
      case .stopDelen: return L("Niet meer gedeeld", "No longer shared", "Nicht mehr freigegeben")
      case .terugzetten: return b + L(een ? " staat er weer" : " staan er weer", een ? " is back" : " are back", " wieder da")
      case .terugNaarMap(_, let m): return b + L(een ? " staat weer in \(m)" : " staan weer in \(m)", een ? " is back in \(m)" : " are back in \(m)", " wieder in \(m)")
      }
    }
  }
  struct Opdracht: Equatable, Sendable {
    var actie: Actie
    var naam: String? = nil
    var periode: DateInterval? = nil
    var bron: BestandBron? = nil
  }

  private static let woord = AgendaGraph.rx(#"\b(bestand|bestanden|document|documenten|pdf|pdfs|map|mappen|folder|folders|file|files|datei|dateien|ordner|onedrive|dropbox|foto'?s|spreadsheet|presentatie|\w*contract|\w*factuur|\w*offerte)\b"#)
  private static let uitleg = AgendaGraph.rx(#"^\s*(hoe|how|waarom|why|wat is|what is|wie|warum|kan (onedrive|dropbox))\b"#)
  private static let nieuweMapRx = AgendaGraph.rx(#"\b(?:maak|create|make|erstelle|leg)\b.{0,25}\b(?:map|folder|ordner)\b\s*(?:aan\s+)?(?:genaamd|met de naam|called|named|namens|mit dem namen)?\s*["“]?([\p{L}0-9][\p{L}0-9 '&_.-]{0,40}?)["”]?\s*(?:aan|an)?(?:\s+(?:in|op)\s+(?:mijn\s+|my\s+)?(?:onedrive|dropbox))?\s*[.!?]*$"#)
  private static let hernoemRx = AgendaGraph.rx(#"\b(?:hernoem|rename|benenne)\s+(?:het bestand |de map |the file |the folder |die datei |den ordner )?["“]?(.+?)["”]?\s+(?:naar|to|in|zu)\s+["“]?(.+?)["”]?(?:\s+um)?\s*[.!?]*$"#)
  private static let verplaatsRx = AgendaGraph.rx(#"\b(?:verplaats|zet|move|put|verschieb\w*|leg)\s+(.+?)\s+(?:naar|in|into|to|nach)\s+(?:de |het |mijn |my |the |den |die |meinen )?(?:map |folder |ordner )?["“]?([\p{L}0-9][\p{L}0-9 '&_./-]{0,50}?)["”]?(?:\s+(?:map|folder|ordner))?\s*[.!?]*$"#)
  private static let prullenbakRx = AgendaGraph.rx(#"\b(verwijder\w*|gooi\b.{0,50}\bweg|weggooien|prullenbak|delete|trash|lösch\w*|papierkorb)\b"#)
  private static let deelRx = AgendaGraph.rx(#"\b(deellink|deel\b|delen|share|link\b|freigab\w*|teile)"#)
  private static let stopDeelRx = AgendaGraph.rx(#"\b(stop (met )?delen|niet meer delen|deel(link)? (intrekken|weg|uit)|trek .{0,30}(link|deellink) in|stop sharing|unshare|revoke|remove the (share )?link|freigabe (beenden|aufheben))\b"#)
  private static let dagenRx = AgendaGraph.rx(#"\b(\d{1,3})\s*(dag|dagen|days?|tage?n?)\b|\b(een|één|a|one|eine)\s+(week|woche)\b|\b(\d{1,2})\s*(weken|weeks|wochen)\b"#)
  private static let vul = #"(?i)\b(kun je|kan je|wil je|can you|could you|please|even|eens|graag|mijn|m'n|my|de|het|een|the|die|der|das|bestand|bestanden|document|documenten|map|folder|file|files|datei|ordner|in|op|van|from|on|uit|alle|alles|all|onedrive|dropbox|verwijder\w*|gooi|weg|delete|trash|deel|delen|deellink|link|share|stop|met|niet|meer|voor|for|dagen|days|day|week|weken|weeks|tage|tagen|wochen|woche|alleen|lezen|read|only|maak|een)\b"#

  /// De opdracht in jouw vraag, of nil.
  static func herken(_ t: String, nu: Date = Date()) -> Opdracht? {
    // "Hernoem jaaroverzicht naar jaaroverzicht 2026" (16 nov): hernoemen is altijd een bestand of map, ook zonder dat woord.
    guard t.count < 220, !AgendaGraph.treft(uitleg, t), AgendaGraph.treft(woord, t) || AgendaGraph.treft(hernoemRx, t) else { return nil }
    // Mail, agenda en taken hebben hun eigen acties.
    guard !AgendaGraph.treft(AgendaGraph.rx(#"\b(mail|mails|e-?mails?|inbox|spam|afspraak|meeting|agenda|calendar|taak|taken|to ?do|herinnering)\b"#), t) else { return nil }
    let bron: BestandBron? = t.range(of: "dropbox", options: .caseInsensitive) != nil ? .dropbox : t.range(of: "onedrive", options: .caseInsensitive) != nil ? .onedrive : nil
    func schoon(_ s: String) -> String? {
      let n = s.replacingOccurrences(of: vul, with: " ", options: .regularExpression)
        .replacingOccurrences(of: #"[^\p{L}0-9'&_. -]"#, with: " ", options: .regularExpression)
        .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
      return n.count >= 2 ? n : nil
    }
    var o: Opdracht
    if let m = AgendaGraph.groep(nieuweMapRx, t) {
      o = Opdracht(actie: .nieuweMap(m.trimmingCharacters(in: .whitespaces)))
    } else if AgendaGraph.treft(stopDeelRx, t) {
      o = Opdracht(actie: .stopDelen); o.naam = schoon(t.replacingOccurrences(of: #"(?i)\b(stop|intrekken|trek|revoke|unshare|sharing|freigabe|beenden|aufheben)\b"#, with: " ", options: .regularExpression))
    } else if let oud = AgendaGraph.groep(hernoemRx, t, 1), let nieuw = AgendaGraph.groep(hernoemRx, t, 2) {
      o = Opdracht(actie: .hernoem(naar: nieuw)); o.naam = schoon(oud) ?? oud
    } else if AgendaGraph.treft(prullenbakRx, t) {
      o = Opdracht(actie: .prullenbak); o.naam = schoon(t.replacingOccurrences(of: #"(?i)\b(prullenbak|papierkorb|weggooien|lösch\w*)\b"#, with: " ", options: .regularExpression))
    } else if AgendaGraph.treft(deelRx, t) {
      var dagen = 7
      if let m = dagenRx.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) {
        func g(_ i: Int) -> String? { Range(m.range(at: i), in: t).map { String(t[$0]) } }
        if let n = g(1).flatMap({ Int($0) }) { dagen = n } else if g(3) != nil { dagen = 7 } else if let w = g(5).flatMap({ Int($0) }) { dagen = w * 7 }
      }
      o = Opdracht(actie: .deellink(dagen: max(1, min(dagen, 90))))
      o.naam = schoon(t.replacingOccurrences(of: #"(?i)\b\d+\b|\b(share|teile|freigab\w*|voor|for|met|with|iemand|someone)\b"#, with: " ", options: .regularExpression))
    } else if let wat = AgendaGraph.groep(verplaatsRx, t, 1), let naar = AgendaGraph.groep(verplaatsRx, t, 2) {
      o = Opdracht(actie: .verplaats(naar: naar)); o.naam = schoon(wat)
    } else { return nil }
    o.bron = bron
    o.periode = MailPeriode.uit(t, nu: nu)
    if let n = o.naam {
      // Tijdwoorden horen bij het tijdvak, niet bij de naam ("de pdf's van vorige week").
      let zonder = n.split(separator: " ").filter { !Herken.tijdwoord($0.lowercased()) && MailPeriode.maand(String($0)) == nil && !["geleden", "ago", "sinds", "since", "afgelopen", "laatste"].contains($0.lowercased()) }.joined(separator: " ")
      o.naam = zonder.count >= 2 ? zonder : nil
    }
    // Iets om te zoeken, behalve bij een nieuwe map.
    if case .nieuweMap = o.actie { return o }
    return o.naam != nil || o.periode != nil ? o : nil
  }

  /// Welke bestanden (code): passend bij de naam, in het tijdvak, hooguit 10. Een map maken heeft er geen nodig.
  static func kies(_ b: [BestandDoel], voor o: Opdracht) -> [BestandDoel] {
    Array(b.filter { x in
      (o.naam == nil || AgendaGraph.past(o.naam, bij: x.naam) || x.naam.localizedCaseInsensitiveContains(o.naam ?? ""))
        && (o.periode.map { p in x.gewijzigd.map { p.contains($0) } ?? false } ?? true)
        && { if case .verplaats(let m) = o.actie { return x.mapNaam.localizedCaseInsensitiveCompare(m) != .orderedSame } else { return true } }()
    }.prefix(10))
  }

  // MARK: diensten (de toets zet hier nagebootste)

  /// Graph voor OneDrive.
  nonisolated(unsafe) static var graph: (_ methode: String, _ pad: String, _ body: [String: Any]?) async throws -> [String: Any] = { m, p, b in try await AgendaGraph.doe(m, p, b) }
  /// Dropbox API v2: het endpoint na /2/ en de body (altijd POST).
  nonisolated(unsafe) static var dropbox: (_ endpoint: String, _ body: [String: Any]) async throws -> [String: Any] = { e, b in
    let t = try await Dropbox.toegang()
    return try await OAuth.haal("https://api.dropboxapi.com/2/" + e, t, body: try JSONSerialization.data(withJSONObject: b)) as? [String: Any] ?? [:]
  }

  static func iso(_ d: Date) -> String { ISO8601DateFormatter().string(from: d) }

  // MARK: OneDrive

  static func onedrive(uit j: [String: Any]) -> [BestandDoel] {
    ((j["value"] as? [[String: Any]]) ?? []).compactMap { b in
      guard let id = b["id"] as? String else { return nil }
      let ouder = b["parentReference"] as? [String: Any]
      return BestandDoel(bron: .onedrive, id: id, naam: b["name"] as? String ?? "?", map: ouder?["id"] as? String ?? "",
                         mapNaam: ((ouder?["path"] as? String) ?? "").components(separatedBy: "/").last ?? "",
                         gewijzigd: Tekst.datum(b["lastModifiedDateTime"] as? String), isMap: b["folder"] != nil)
    }
  }
  static func zoekPad(_ woord: String) -> String {
    "/me/drive/root/search(q='\(Tekst.q(woord.replacingOccurrences(of: "'", with: "''")))')?$select=id,name,parentReference,lastModifiedDateTime,folder,file&$top=25"
  }

  /// Wat Graph krijgt (los te toetsen). `doelMap`: de id van de map bij verplaatsen.
  static func onedriveVerzoek(_ a: Actie, _ x: BestandDoel, doelMap: String = "", nu: Date = Date()) -> (methode: String, pad: String, body: [String: Any]?) {
    let pad = "/me/drive/items/\(OutlookPad.id(x.id))"
    switch a {
    case .verplaats: return ("PATCH", pad, ["parentReference": ["id": doelMap]])
    case .terugNaarMap(let id, _): return ("PATCH", pad, ["parentReference": ["id": id]])
    case .hernoem(let n): return ("PATCH", pad, ["name": n])
    case .nieuweMap(let m): return ("POST", "/me/drive/root/children", ["name": m, "folder": [String: Any](), "@microsoft.graph.conflictBehavior": "fail"])
    case .prullenbak: return ("DELETE", pad, nil)
    case .deellink(let d): return ("POST", pad + "/createLink", ["type": "view", "scope": "anonymous", "expirationDateTime": iso(nu.addingTimeInterval(Double(d) * 86400))])
    case .stopDelen: return ("DELETE", pad + "/permissions/\(OutlookPad.id(x.link))", nil)
    case .terugzetten: return ("POST", pad + "/restore", [:])
    }
  }

  /// Eén actie bij OneDrive, en nakijken. Geeft het doel zoals het nu is (met nieuwe id, link of map), of nil.
  static func onedriveDoe(_ a: Actie, _ x: BestandDoel, nu: Date = Date()) async -> BestandDoel? {
    var doelMap = ""
    if case .terugNaarMap(let id, _) = a { doelMap = id }
    if case .verplaats(let m) = a {
      // De map bij naam: de eerste map die zo heet.
      let mappen = onedrive(uit: (try? await graph("GET", zoekPad(m), nil)) ?? [:]).filter { $0.isMap && $0.naam.localizedCaseInsensitiveCompare(m) == .orderedSame }
      guard let d = mappen.first else { return nil }
      doelMap = d.id
    }
    if case .stopDelen = a, x.link.isEmpty {
      // Alle deellinks van dit bestand intrekken (niet de eigenaar).
      guard let p = try? await graph("GET", "/me/drive/items/\(OutlookPad.id(x.id))/permissions", nil) else { return nil }
      let links = ((p["value"] as? [[String: Any]]) ?? []).filter { $0["link"] != nil }.compactMap { $0["id"] as? String }
      for l in links { var y = x; y.link = l; guard await onedriveDoe(.stopDelen, y, nu: nu) != nil else { return nil } }
      return x
    }
    let v = onedriveVerzoek(a, x, doelMap: doelMap, nu: nu)
    guard let r = try? await graph(v.methode, v.pad, v.body) else { return nil }
    var n = x
    switch a {
    case .verplaats, .terugNaarMap:
      guard let j = try? await graph("GET", "/me/drive/items/\(OutlookPad.id(x.id))?$select=id,parentReference", nil),
            (j["parentReference"] as? [String: Any])?["id"] as? String == doelMap else { return nil }
      n.map = doelMap
      if case .verplaats(let m) = a { n.mapNaam = m } else if case .terugNaarMap(_, let m) = a { n.mapNaam = m }
    case .hernoem(let naam):
      guard (try? await graph("GET", "/me/drive/items/\(OutlookPad.id(x.id))?$select=id,name", nil))?["name"] as? String == naam else { return nil }
      n.naam = naam
    case .nieuweMap(let m):
      guard let id = r["id"] as? String, (try? await graph("GET", "/me/drive/items/\(OutlookPad.id(id))?$select=id,name,folder", nil))?["folder"] != nil else { return nil }
      n = BestandDoel(bron: .onedrive, id: id, naam: m, map: "", isMap: true)
    case .prullenbak:
      // Weg uit je OneDrive (in de Prullenbak): ophalen moet mislukken.
      if (try? await graph("GET", "/me/drive/items/\(OutlookPad.id(x.id))?$select=id", nil)) != nil { return nil }
    case .deellink:
      guard let id = r["id"] as? String, let p = try? await graph("GET", "/me/drive/items/\(OutlookPad.id(x.id))/permissions", nil),
            ((p["value"] as? [[String: Any]]) ?? []).contains(where: { $0["id"] as? String == id }) else { return nil }
      n.link = id; n.adres = linkAdres(r) ?? ""
    case .stopDelen:
      guard let p = try? await graph("GET", "/me/drive/items/\(OutlookPad.id(x.id))/permissions", nil),
            !((p["value"] as? [[String: Any]]) ?? []).contains(where: { $0["id"] as? String == x.link }) else { return nil }
      n.link = ""
    case .terugzetten:
      guard (try? await graph("GET", "/me/drive/items/\(OutlookPad.id(x.id))?$select=id", nil)) != nil else { return nil }
    }
    return n
  }

  /// De webUrl van een net gemaakte deellink (staat in het antwoord van createLink), voor op de kaart.
  static func linkAdres(_ r: [String: Any]) -> String? { ((r["link"] as? [String: Any])?["webUrl"] as? String) ?? (r["url"] as? String) }

  // MARK: Dropbox

  static func dropbox(uit j: [String: Any]) -> [BestandDoel] {
    let uitZoeken = ((j["matches"] as? [[String: Any]]) ?? []).compactMap { (($0["metadata"] as? [String: Any])?["metadata"] as? [String: Any]) }
    let lijst = uitZoeken.isEmpty ? ((j["entries"] as? [[String: Any]]) ?? []) : uitZoeken
    return lijst.compactMap { b in
      guard let pad = (b["path_display"] as? String) ?? (b["path_lower"] as? String) else { return nil }
      let map = (pad as NSString).deletingLastPathComponent
      return BestandDoel(bron: .dropbox, id: pad, naam: b["name"] as? String ?? (pad as NSString).lastPathComponent, map: map == "/" ? "" : map,
                         mapNaam: (map as NSString).lastPathComponent, gewijzigd: Tekst.datum(b["server_modified"] as? String), isMap: b[".tag"] as? String == "folder")
    }
  }

  /// Wat Dropbox krijgt (los te toetsen): endpoint en body. `doelMap`: het pad van de map bij verplaatsen.
  static func dropboxVerzoek(_ a: Actie, _ x: BestandDoel, doelMap: String = "", nu: Date = Date()) -> (endpoint: String, body: [String: Any]) {
    switch a {
    case .verplaats: return ("files/move_v2", ["from_path": x.id, "to_path": doelMap + "/" + x.naam, "autorename": false])
    case .terugNaarMap(let pad, _): return ("files/move_v2", ["from_path": x.id, "to_path": pad + "/" + x.naam, "autorename": false])
    case .hernoem(let n): return ("files/move_v2", ["from_path": x.id, "to_path": x.map + "/" + n, "autorename": false])
    case .nieuweMap(let m): return ("files/create_folder_v2", ["path": "/" + m, "autorename": false])
    case .prullenbak: return ("files/delete_v2", ["path": x.id])
    case .deellink(let d):
      let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]
      return ("sharing/create_shared_link_with_settings", ["path": x.id, "settings": ["audience": "public", "access": "viewer", "expires": f.string(from: nu.addingTimeInterval(Double(d) * 86400))]])
    case .stopDelen: return ("sharing/revoke_shared_link", ["url": x.link])
    case .terugzetten: return ("files/restore", ["path": x.id, "rev": x.versie])
    }
  }

  static func dropboxDoe(_ a: Actie, _ x: BestandDoel, nu: Date = Date()) async -> BestandDoel? {
    var doelMap = ""
    if case .terugNaarMap(let pad, _) = a { doelMap = pad }
    if case .verplaats(let m) = a {
      let mappen = dropbox(uit: (try? await dropbox("files/search_v2", ["query": m, "options": ["max_results": 20, "file_categories": ["folder"]]])) ?? [:])
        .filter { $0.isMap && $0.naam.localizedCaseInsensitiveCompare(m) == .orderedSame }
      guard let d = mappen.first else { return nil }
      doelMap = d.id
    }
    if case .stopDelen = a, x.link.isEmpty {
      guard let l = try? await dropbox("sharing/list_shared_links", ["path": x.id, "direct_only": true]) else { return nil }
      for u in ((l["links"] as? [[String: Any]]) ?? []).compactMap({ $0["url"] as? String }) { var y = x; y.link = u; guard await dropboxDoe(.stopDelen, y, nu: nu) != nil else { return nil } }
      return x
    }
    let v = dropboxVerzoek(a, x, doelMap: doelMap, nu: nu)
    let r: [String: Any]
    do { r = try await dropbox(v.endpoint, v.body) } catch {
      if case ConnectorFout.dienst(let c) = error, c.hasPrefix("missing_scope") { geenDropboxRecht = true }
      return nil
    }
    func bestaat(_ pad: String) async -> Bool { (try? await dropbox("files/get_metadata", ["path": pad])) != nil }
    var n = x
    switch a {
    case .verplaats, .terugNaarMap:
      let nieuw = doelMap + "/" + x.naam
      guard await bestaat(nieuw), !(await bestaat(x.id)) else { return nil }
      n.id = nieuw; n.map = doelMap
      if case .verplaats(let m) = a { n.mapNaam = m } else if case .terugNaarMap(_, let m) = a { n.mapNaam = m }
    case .hernoem(let naam):
      let nieuw = x.map + "/" + naam
      guard await bestaat(nieuw) else { return nil }
      n.id = nieuw; n.naam = naam
    case .nieuweMap(let m):
      guard await bestaat("/" + m) else { return nil }
      n = BestandDoel(bron: .dropbox, id: "/" + m, naam: m, map: "", isMap: true)
    case .prullenbak:
      guard !(await bestaat(x.id)) else { return nil }
      n.versie = ((r["metadata"] as? [String: Any])?["rev"] as? String) ?? ""
    case .deellink:
      guard let u = r["url"] as? String, let l = try? await dropbox("sharing/list_shared_links", ["path": x.id, "direct_only": true]),
            ((l["links"] as? [[String: Any]]) ?? []).contains(where: { $0["url"] as? String == u }) else { return nil }
      n.link = u; n.adres = u
    case .stopDelen:
      guard let l = try? await dropbox("sharing/list_shared_links", ["path": x.id, "direct_only": true]),
            !((l["links"] as? [[String: Any]]) ?? []).contains(where: { $0["url"] as? String == x.link }) else { return nil }
      n.link = ""
    case .terugzetten:
      guard await bestaat(x.id) else { return nil }
    }
    return n
  }

  /// Voor de poort (Gedeeld/Poort.swift): Prullenbak = verwijderen, een deellink = versturen (iedereen met de link),
  /// verplaatsen = verplaatsen, de rest wijzigen. De doelen: dezelfde id's als op de kaart (bron:id).
  static func soort(_ a: Actie) -> Handeling.Soort {
    switch a {
    case .prullenbak: .verwijderen
    case .deellink: .versturen
    case .verplaats, .terugNaarMap: .verplaatsen
    case .hernoem, .nieuweMap, .stopDelen, .terugzetten: .wijzigen
    }
  }
  static func sleutel(_ x: BestandDoel) -> String { x.bron.rawValue + ":" + x.id }
  static func handeling(_ a: Actie, _ doelen: [BestandDoel]) -> Handeling {
    Handeling(soort: soort(a), dienst: "bestanden", doelen: doelen.map(sleutel), actie: Poort.naam(a))
  }

  /// Eén actie, bij de goede dienst. `toestemming`: jouw tik op de kaart; zonder tik, of tegen een regel in: nil, niets gedaan.
  static func doe(_ a: Actie, _ x: BestandDoel, nu: Date = Date(), toestemming: Toestemming?) async -> BestandDoel? {
    // De poort, vlak voor het echte verzoek. Een proef (-droog, een toets): niets bij OneDrive of Dropbox, doen alsof.
    // De uitgang (28 nov): een deellink maakt een bestand van buitenaf te lezen.
    if case .deellink = a, case .nee(let z) = Uitgang.mag(Uitgang.Verzoek(kanaal: .koppeling, tekst: x.naam, bronnen: 1, dienst: x.bron.rawValue)) {
      print("[Uitgang] bestand niet gedeeld: \(z)"); return nil
    }
    switch Poort.mag(handeling(a, [x]), toestemming) {
    case .nee(let z): print("[Poort] bestand \(a) niet: \(z)"); return nil
    case .nep: print("[Poort] bestand \(a) niet uitgevoerd, proef"); return x
    case .ja: break
    }
    return x.bron == .onedrive ? await onedriveDoe(a, x, nu: nu) : await dropboxDoe(a, x, nu: nu)
  }

  /// Wat terugzetten doet: de omgekeerde actie op het doel zoals het nu is. Nil: kan niet terug.
  static func terug(_ a: Actie, was: BestandDoel, nu: BestandDoel) -> (Actie, BestandDoel)? {
    switch a {
    case .verplaats, .terugNaarMap: return (.terugNaarMap(id: was.map, naam: was.mapNaam.isEmpty ? "/" : was.mapNaam), nu)
    case .hernoem: return (.hernoem(naar: was.naam), nu)
    case .nieuweMap: return (.prullenbak, nu)
    case .prullenbak: return nu.bron == .dropbox && nu.versie.isEmpty ? nil : (.terugzetten, nu)
    case .deellink: return (.stopDelen, nu)
    case .stopDelen, .terugzetten: return nil
    }
  }

  /// Zet de laatste Dropbox-actie op missing_scope (de app heeft nog geen schrijfrecht): dan zegt de chat dropboxGeenRecht.
  nonisolated(unsafe) static var geenDropboxRecht = false
  /// Dropbox weigert omdat de app nog geen schrijfrecht heeft (missing_scope): eerlijk zeggen wat er moet.
  static var dropboxGeenRecht: String {
    L("Dropbox laat Melo dit nog niet doen: de app van Melo mag je Dropbox nu alleen lezen. Dat komt in een volgende versie.",
      "Dropbox doesn't let Melo do this yet: Melo's app can only read your Dropbox for now. It's coming in a later version.",
      "Dropbox lässt Melo das noch nicht tun: Melos App darf deine Dropbox vorerst nur lesen. Das kommt in einer späteren Version.")
  }
  static func zin(_ a: Actie, gelukt: Int, mislukt: [String]) -> String {
    if gelukt == 0 { return L("Dat lukte niet: ik kon niet nagaan dat het gelukt is. Er is verder niets veranderd.", "That didn't work: I couldn't confirm it. Nothing else changed.", "Das hat nicht geklappt: Ich konnte es nicht bestätigen. Sonst wurde nichts geändert.") }
    return a.gedaan(gelukt) + "." + (mislukt.isEmpty ? "" : L(" \(mislukt.count) lukte niet: \(mislukt.prefix(3).joined(separator: ", ")).", " \(mislukt.count) didn't work: \(mislukt.prefix(3).joined(separator: ", ")).", " \(mislukt.count) hat nicht geklappt: \(mislukt.prefix(3).joined(separator: ", "))."))
  }
}
