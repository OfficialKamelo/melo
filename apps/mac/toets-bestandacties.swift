// Toets voor bestanden ordenen (Gedeeld/BestandActies.swift, 15 nov 2026): herkennen (nl/en), welke bestanden, wat Graph en
// Dropbox krijgen, nakijken, terugzetten, en wat er gebeurt als nakijken mislukt of Dropbox geen schrijfrecht geeft.
// Nagebootste OneDrive en Dropbox, geen netwerk. Vaste "nu": zondag 15 nov 2026 12:29. Draaien: sh toets-bestandacties.sh.
import Foundation
import SwiftUI

/// Proef staat in Koppelingen.swift (hoort niet bij deze toets).
enum Proef { static let zonderKoppelingen = false; static var args: [String] { CommandLine.arguments } }
extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

/// OneDrive: items met naam, map en deellinks. DELETE = naar de Prullenbak (restore haalt hem terug).
final class NepOneDrive: @unchecked Sendable {
  struct Item { var naam: String; var map: String; var map_: Bool; var links: [String] }
  var items: [String: Item] = [:], prullenbak: [String: Item] = [:]
  var log: [String] = []
  var negeer = false
  var teller = 0
  func doe(_ m: String, _ pad: String, _ body: [String: Any]?) throws -> [String: Any] {
    log.append("\(m) \(pad)")
    if pad.hasPrefix("/me/drive/root/search") {
      let q = pad.components(separatedBy: "q='").last?.components(separatedBy: "'").first?.removingPercentEncoding?.lowercased() ?? ""
      return ["value": items.filter { $0.value.naam.lowercased().contains(q) }.map { ["id": $0.key, "name": $0.value.naam, "parentReference": ["id": $0.value.map, "path": "/drive/root:/" + (items[$0.value.map]?.naam ?? "")], "lastModifiedDateTime": "2026-11-10T10:00:00Z"].merging($0.value.map_ ? ["folder": [:]] : ["file": [:]]) { a, _ in a } }]
    }
    if pad == "/me/drive/root/children", m == "POST" {
      teller += 1; let id = "map\(teller)"; items[id] = Item(naam: body?["name"] as? String ?? "", map: "root", map_: true, links: []); return ["id": id]
    }
    let delen = pad.split(separator: "?").first!.split(separator: "/").map(String.init)   // me drive items id (permissions|createLink|restore) (pid)
    guard delen.count >= 4 else { throw ConnectorFout.dienst("404") }
    let id = delen[3]
    if delen.count == 5, delen[4] == "restore" { guard let x = prullenbak[id] else { throw ConnectorFout.dienst("404") }; prullenbak[id] = nil; items[id] = x; return ["id": id] }
    guard var x = items[id] else { throw ConnectorFout.dienst("itemNotFound") }
    if negeer && m != "GET" { return ["id": "spook"] }
    if delen.count == 4 {
      switch m {
      case "PATCH":
        if let n = body?["name"] as? String { x.naam = n }
        if let p = (body?["parentReference"] as? [String: Any])?["id"] as? String { x.map = p }
        items[id] = x; return ["id": id]
      case "DELETE": items[id] = nil; prullenbak[id] = x; return [:]
      default: return ["id": id, "name": x.naam, "parentReference": ["id": x.map]].merging(x.map_ ? ["folder": [:]] : [:]) { a, _ in a }
      }
    }
    if delen[4] == "createLink" { teller += 1; let p = "perm\(teller)"; x.links.append(p); items[id] = x; return ["id": p, "link": ["webUrl": "https://1drv.ms/\(p)"]] }
    if delen[4] == "permissions" {
      if m == "DELETE", delen.count == 6 { x.links.removeAll { $0 == delen[5] }; items[id] = x; return [:] }
      return ["value": [["id": "eigenaar", "roles": ["owner"]]] + x.links.map { ["id": $0, "link": ["webUrl": "https://1drv.ms/\($0)"]] }]
    }
    throw ConnectorFout.dienst("400")
  }
}

/// Dropbox: paden, verwijderde bestanden met hun versie, deellinks. Zonder schrijfrecht: missing_scope.
final class NepDropbox: @unchecked Sendable {
  var paden: Set<String> = [], mappen: Set<String> = [], weg: [String: String] = [:], links: [String: [String]] = [:]
  var log: [String] = []
  var schrijven = true
  func doe(_ e: String, _ b: [String: Any]) throws -> [String: Any] {
    log.append(e)
    let lezen = ["files/get_metadata", "files/search_v2", "sharing/list_shared_links"]
    if !schrijven && !lezen.contains(e) { throw ConnectorFout.dienst("missing_scope/files.content.write") }
    switch e {
    case "files/get_metadata": let p = b["path"] as? String ?? ""; guard paden.contains(p) || mappen.contains(p) else { throw ConnectorFout.dienst("path/not_found/") }; return ["path_display": p]
    case "files/search_v2":
      let q = (b["query"] as? String ?? "").lowercased()
      return ["matches": mappen.filter { ($0 as NSString).lastPathComponent.lowercased() == q }.map { ["metadata": ["metadata": [".tag": "folder", "name": ($0 as NSString).lastPathComponent, "path_display": $0]]] }]
    case "files/move_v2":
      let van = b["from_path"] as? String ?? "", naar = b["to_path"] as? String ?? ""
      guard paden.remove(van) != nil else { throw ConnectorFout.dienst("from_lookup/not_found/") }
      paden.insert(naar); return ["metadata": ["path_display": naar]]
    case "files/create_folder_v2": mappen.insert(b["path"] as? String ?? ""); return ["metadata": [:]]
    case "files/delete_v2":
      let p = b["path"] as? String ?? ""
      if mappen.remove(p) != nil { return ["metadata": [".tag": "folder"]] }
      guard paden.remove(p) != nil else { throw ConnectorFout.dienst("path_lookup/not_found/") }
      weg[p] = "rev-\(p.count)"; return ["metadata": ["rev": "rev-\(p.count)"]]
    case "files/restore":
      let p = b["path"] as? String ?? ""
      guard weg[p] == b["rev"] as? String else { throw ConnectorFout.dienst("invalid_revision") }
      weg[p] = nil; paden.insert(p); return ["path_display": p]
    case "sharing/create_shared_link_with_settings":
      let p = b["path"] as? String ?? "", u = "https://www.dropbox.com/s/\(links[p, default: []].count + 1)"
      links[p, default: []].append(u); return ["url": u]
    case "sharing/list_shared_links": return ["links": (links[b["path"] as? String ?? ""] ?? []).map { ["url": $0] }]
    case "sharing/revoke_shared_link":
      let u = b["url"] as? String ?? ""
      for k in links.keys { links[k]?.removeAll { $0 == u } }; return [:]
    default: throw ConnectorFout.dienst("400")
    }
  }
}

/// Met de tik van de toets (Poort.toetsTik): zoals jij op Doe het tikt voor precies dit bestand.
@MainActor func doeMetTik(_ a: BestandActies.Actie, _ x: BestandDoel, nu: Date) async -> BestandDoel? {
  await BestandActies.doe(a, x, nu: nu, toestemming: Poort.toetsTik(BestandActies.handeling(a, [x])))
}

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: @autoclosure () -> String = "") {
    if ok { goed += 1 } else { fout += 1; print("✗ \(naam)  \(uitleg())") }
  }
  @MainActor static func main() async {
    // De poort (Poort.swift): deze toets toetst de echte weg met nagebootste diensten, dus geen proef, eigen lege regels,
    // en de toets tikt zelf (Poort.toetsTik, alleen met -D TOETS).
    Poort.inProef = false
    let toetsRegels = JouwRegels(bestand: nil)
    Poort.regels = { toetsRegels }
    let k = Calendar.current
    let nu = k.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 12, minute: 29))!
    typealias A = BestandActies.Actie

    // Herkennen
    func h(_ t: String, _ a: A?, naam: String? = nil, periode: Bool = false, bron: BestandBron? = nil) {
      let o = BestandActies.herken(t, nu: nu)
      check(o?.actie == a && (naam == nil || o?.naam == naam) && (!periode || o?.periode != nil) && (bron == nil || o?.bron == bron), t, "\(String(describing: o))")
    }
    h("verplaats het bestand offerte naar de map Klanten", .verplaats(naar: "Klanten"), naam: "offerte")
    h("move the invoice pdf to the Taxes folder", .verplaats(naar: "Taxes"), naam: "invoice pdf")
    h("hernoem het bestand notities.docx naar vergadering.docx", .hernoem(naar: "vergadering.docx"), naam: "notities.docx")
    h("rename the file draft.pdf to final.pdf", .hernoem(naar: "final.pdf"), naam: "draft.pdf")
    h("maak een map Belasting 2026 aan in mijn OneDrive", .nieuweMap("Belasting 2026"), bron: .onedrive)
    h("create a folder called Receipts in Dropbox", .nieuweMap("Receipts"), bron: .dropbox)
    h("gooi het bestand oud-cv.pdf weg", .prullenbak, naam: "oud-cv.pdf")
    h("delete the pdfs from last week in my Dropbox", .prullenbak, periode: true, bron: .dropbox)
    h("maak een deellink voor het contract voor 3 dagen", .deellink(dagen: 3), naam: "contract")
    h("share the presentation file for 2 weeks", .deellink(dagen: 14), naam: "presentation")
    h("deel het bestand rapport.pdf", .deellink(dagen: 7), naam: "rapport.pdf")
    h("stop met delen van het bestand rapport.pdf", .stopDelen, naam: "rapport.pdf")
    h("waar is mijn contract?", nil)
    h("hoe deel ik een bestand in OneDrive?", nil)
    h("verwijder de mail van Zalando", nil)
    h("verplaats de afspraak naar vrijdag", nil)

    // Welke bestanden
    let lijst = [BestandDoel(bron: .onedrive, id: "a", naam: "Offerte Jansen.pdf", map: "r", mapNaam: "Documenten", gewijzigd: k.date(byAdding: .day, value: -8, to: nu)),
                 BestandDoel(bron: .onedrive, id: "b", naam: "Offerte oud.pdf", map: "k", mapNaam: "Klanten", gewijzigd: k.date(byAdding: .day, value: -40, to: nu)),
                 BestandDoel(bron: .onedrive, id: "c", naam: "Vakantie.jpg", map: "r", mapNaam: "Documenten", gewijzigd: nu)]
    check(BestandActies.kies(lijst, voor: .init(actie: .verplaats(naar: "Klanten"), naam: "offerte")).map(\.id) == ["a"], "verplaatsen: niet wat er al staat")
    check(BestandActies.kies(lijst, voor: .init(actie: .prullenbak, naam: "offerte", periode: MailPeriode.uit("vorige week", nu: nu))).map(\.id) == ["a"], "tijdvak: alleen wat toen gewijzigd is")

    // OneDrive: wat Graph krijgt
    let x = BestandDoel(bron: .onedrive, id: "f1", naam: "rapport.pdf", map: "root", mapNaam: "")
    check(BestandActies.onedriveVerzoek(.verplaats(naar: "Klanten"), x, doelMap: "m9").body?["parentReference"] as? [String: String] == ["id": "m9"], "Graph: verplaatsen = PATCH parentReference")
    let link = BestandActies.onedriveVerzoek(.deellink(dagen: 3), x, nu: nu)
    check(link.pad == "/me/drive/items/f1/createLink" && link.body?["type"] as? String == "view" && link.body?["expirationDateTime"] as? String == "2026-11-18T11:29:00Z", "Graph: alleen-lezen deellink met einddatum", "\(link)")
    check(BestandActies.onedriveVerzoek(.prullenbak, x).methode == "DELETE" && BestandActies.onedriveVerzoek(.terugzetten, x).pad.hasSuffix("/restore"), "Graph: Prullenbak en terugzetten")

    // OneDrive uitvoeren en nakijken
    let od = NepOneDrive()
    od.items = ["root": .init(naam: "", map: "", map_: true, links: []), "klanten": .init(naam: "Klanten", map: "root", map_: true, links: []), "f1": .init(naam: "rapport.pdf", map: "root", map_: false, links: [])]
    BestandActies.graph = { m, p, b in try od.doe(m, p, b) }
    let v = await doeMetTik(.verplaats(naar: "Klanten"), x, nu: nu)
    check(v?.map == "klanten" && od.items["f1"]?.map == "klanten", "OneDrive: verplaatst naar Klanten, nagekeken", "\(String(describing: v))")
    if let v, let (a, d) = BestandActies.terug(.verplaats(naar: "Klanten"), was: x, nu: v) {
      check(await doeMetTik(a, d, nu: nu) != nil && od.items["f1"]?.map == "root", "OneDrive: terug naar de oude map")
    } else { check(false, "OneDrive: terugzetten mogelijk") }
    let r = await doeMetTik(.hernoem(naar: "rapport-def.pdf"), x, nu: nu)
    check(r?.naam == "rapport-def.pdf" && od.items["f1"]?.naam == "rapport-def.pdf", "OneDrive: hernoemd")
    _ = await doeMetTik(.hernoem(naar: "rapport.pdf"), r!, nu: nu)
    let d = await doeMetTik(.deellink(dagen: 3), x, nu: nu)
    check(d?.link.hasPrefix("perm") == true && d?.adres.hasPrefix("https://1drv.ms/") == true && od.items["f1"]?.links.count == 1, "OneDrive: deellink, nagekeken, met adres")
    if let d { check(await doeMetTik(.stopDelen, d, nu: nu) != nil && od.items["f1"]?.links.isEmpty == true, "OneDrive: link ingetrokken (terugzetten)") }
    _ = await doeMetTik(.deellink(dagen: 1), x, nu: nu); _ = await doeMetTik(.deellink(dagen: 1), x, nu: nu)
    check(await doeMetTik(.stopDelen, x, nu: nu) != nil && od.items["f1"]?.links.isEmpty == true, "OneDrive: stop met delen haalt alle links weg, niet de eigenaar")
    let m = await doeMetTik(.nieuweMap("Belasting 2026"), x, nu: nu)
    check(m?.isMap == true && od.items[m?.id ?? ""]?.naam == "Belasting 2026", "OneDrive: map gemaakt")
    let p = await doeMetTik(.prullenbak, x, nu: nu)
    check(p != nil && od.items["f1"] == nil && od.prullenbak["f1"] != nil, "OneDrive: naar de Prullenbak (niet definitief)")
    if let p, let (a, dd) = BestandActies.terug(.prullenbak, was: x, nu: p) { check(await doeMetTik(a, dd, nu: nu) != nil && od.items["f1"] != nil, "OneDrive: teruggezet uit de Prullenbak") }
    od.negeer = true
    check(await doeMetTik(.hernoem(naar: "x.pdf"), x, nu: nu) == nil, "OneDrive: nakijken mislukt, niet gedaan")
    od.negeer = false
    check(await doeMetTik(.verplaats(naar: "Bestaat niet"), x, nu: nu) == nil, "OneDrive: onbekende map, niets gedaan")
    check(!od.log.contains { $0.contains("permanentDelete") }, "OneDrive: nooit definitief wissen")

    // Dropbox
    let db = NepDropbox()
    db.paden = ["/Documenten/factuur.pdf"]; db.mappen = ["/Belasting", "/Documenten"]
    BestandActies.dropbox = { e, b in try db.doe(e, b) }
    let y = BestandDoel(bron: .dropbox, id: "/Documenten/factuur.pdf", naam: "factuur.pdf", map: "/Documenten", mapNaam: "Documenten")
    check(BestandActies.dropboxVerzoek(.verplaats(naar: "Belasting"), y, doelMap: "/Belasting").body["to_path"] as? String == "/Belasting/factuur.pdf", "Dropbox: move_v2 naar de map")
    check(BestandActies.dropboxVerzoek(.deellink(dagen: 2), y, nu: nu).endpoint == "sharing/create_shared_link_with_settings"
          && (BestandActies.dropboxVerzoek(.deellink(dagen: 2), y, nu: nu).body["settings"] as? [String: Any])?["access"] as? String == "viewer", "Dropbox: alleen-lezen link")
    let dv = await doeMetTik(.verplaats(naar: "Belasting"), y, nu: nu)
    check(dv?.id == "/Belasting/factuur.pdf" && db.paden == ["/Belasting/factuur.pdf"], "Dropbox: verplaatst, nagekeken")
    if let dv, let (a, dd) = BestandActies.terug(.verplaats(naar: "Belasting"), was: y, nu: dv) { check(await doeMetTik(a, dd, nu: nu) != nil && db.paden == ["/Documenten/factuur.pdf"], "Dropbox: terug naar Documenten") }
    let dw = await doeMetTik(.prullenbak, y, nu: nu)
    check(dw?.versie.isEmpty == false && db.paden.isEmpty, "Dropbox: verwijderd (terug te zetten, met versie)")
    if let dw, let (a, dd) = BestandActies.terug(.prullenbak, was: y, nu: dw) { check(await doeMetTik(a, dd, nu: nu) != nil && db.paden.contains(y.id), "Dropbox: teruggezet op de laatste versie") }
    let dl = await doeMetTik(.deellink(dagen: 7), y, nu: nu)
    check(dl?.adres.hasPrefix("https://www.dropbox.com/s/") == true, "Dropbox: deellink, nagekeken")
    if let dl { check(await doeMetTik(.stopDelen, dl, nu: nu) != nil && db.links[y.id]?.isEmpty == true, "Dropbox: link ingetrokken") }
    let dm = await doeMetTik(.nieuweMap("Bonnen"), y, nu: nu)
    check(dm != nil && db.mappen.contains("/Bonnen"), "Dropbox: map gemaakt")
    if let dm, let (a, dd) = BestandActies.terug(.nieuweMap("Bonnen"), was: dm, nu: dm) { check(await doeMetTik(a, dd, nu: nu) != nil && !db.mappen.contains("/Bonnen"), "Dropbox: nieuwe map weer weg") }
    db.schrijven = false
    check(await doeMetTik(.prullenbak, y, nu: nu) == nil && db.paden.contains(y.id), "Dropbox zonder schrijfrecht: niets gedaan")
    check(BestandActies.dropboxGeenRecht.contains("alleen lezen"), "Dropbox zonder schrijfrecht: eerlijke zin")
    check(BestandActies.terug(.stopDelen, was: y, nu: y) == nil, "stoppen met delen kan niet terug (nieuwe link nodig)")
    check(BestandActies.zin(.prullenbak, gelukt: 2, mislukt: ["a.pdf"]) == "2 bestanden staan in de Prullenbak. 1 lukte niet: a.pdf.", "zin", BestandActies.zin(.prullenbak, gelukt: 2, mislukt: ["a.pdf"]))
    check(A.deellink(dagen: 3).kop(1) == "Deellink voor 1 bestand, 3 dagen geldig", "kop", A.deellink(dagen: 3).kop(1))

    print("BestandActies: \(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
  }
}
