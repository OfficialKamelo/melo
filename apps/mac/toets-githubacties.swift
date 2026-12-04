// Toets voor GitHub na jouw ja (Gedeeld/GitHubActies.swift, 15 nov 2026): herkennen (nl/en), welke items, wat GitHub krijgt,
// nakijken, terugzetten, en dat Melo nooit merget, pusht of released. Nagebootste GitHub, geen netwerk.
// Draaien: sh toets-githubacties.sh.
import Foundation
import SwiftUI

/// Proef staat in Koppelingen.swift (hoort niet bij deze toets).
enum Proef { static let zonderKoppelingen = false; static var args: [String] { CommandLine.arguments } }
extension Color { init(hex: UInt32) { self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255) } }

final class NepGitHub: @unchecked Sendable {
  var issues: [String: [String: Any]] = [:]      // "owner/repo#12" → state, labels, assignees
  var reviewers: [String: [String]] = [:]
  var draden: [String: (unread: Bool, ignored: Bool)] = [:]
  var reacties: [Int: String] = [:]
  var log: [String] = []
  var negeer = false
  func doe(_ m: String, _ pad: String, _ body: [String: Any]?) throws -> Any {
    log.append("\(m) \(pad)")
    let d = pad.split(separator: "?").first!.split(separator: "/").map(String.init)
    if d.first == "notifications", d.count >= 3 {
      guard var t = draden[d[2]] else { throw ConnectorFout.dienst("404") }
      if d.count == 4 {
        if m == "PUT", !negeer { t.ignored = body?["ignored"] as? Bool ?? false; draden[d[2]] = t }
        return ["ignored": t.ignored]
      }
      if m == "PATCH", !negeer { t.unread = false; draden[d[2]] = t; return [:] }
      return ["unread": t.unread]
    }
    guard d.count >= 3, d[0] == "repos" else { throw ConnectorFout.dienst("404") }
    let repo = d[1] + "/" + d[2]
    if d.count == 6, d[3] == "issues", d[4] == "comments", let id = Int(d[5]) {
      if m == "DELETE" { reacties[id] = nil; return [:] }
      guard let b = reacties[id] else { throw ConnectorFout.dienst("404") }
      return ["id": id, "body": b]
    }
    guard d.count >= 5, let n = Int(d[4]) else { throw ConnectorFout.dienst("404") }
    let sleutel = "\(repo)#\(n)"
    guard var i = issues[sleutel] else { throw ConnectorFout.dienst("404") }
    if negeer && m != "GET" { return ["id": 1] }
    if d[3] == "pulls" {
      if m == "POST" { reviewers[sleutel, default: []] += (body?["reviewers"] as? [String]) ?? [] }
      if m == "DELETE" { reviewers[sleutel]?.removeAll { ((body?["reviewers"] as? [String]) ?? []).contains($0) } }
      return ["users": (reviewers[sleutel] ?? []).map { ["login": $0] }]
    }
    if d.count == 5 {
      if m == "PATCH", let s = body?["state"] { i["state"] = s; issues[sleutel] = i }
      return i
    }
    switch d[5] {
    case "comments": let id = reacties.count + 100; reacties[id] = body?["body"] as? String; return ["id": id]
    case "labels":
      var l = (i["labels"] as? [[String: Any]]) ?? []
      if m == "POST" { l += ((body?["labels"] as? [String]) ?? []).map { ["name": $0] } }
      if m == "DELETE", d.count == 7 { l.removeAll { ($0["name"] as? String) == d[6].removingPercentEncoding } }
      i["labels"] = l; issues[sleutel] = i; return l
    case "assignees":
      var a = (i["assignees"] as? [[String: Any]]) ?? []
      let wie = (body?["assignees"] as? [String]) ?? []
      if m == "POST" { a += wie.map { ["login": $0] } } else { a.removeAll { wie.contains($0["login"] as? String ?? "") } }
      i["assignees"] = a; issues[sleutel] = i; return i
    default: throw ConnectorFout.dienst("404")
    }
  }
}

/// Met de tik van de toets (Poort.toetsTik): zoals jij op Doe het tikt voor precies dit item.
@MainActor func doeMetTik(_ a: GitHubActies.Actie, _ x: GitHubDoel) async -> GitHubDoel? {
  await GitHubActies.doe(a, x, toestemming: Poort.toetsTik(GitHubActies.handeling(a, [x])))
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
    typealias A = GitHubActies.Actie
    func h(_ t: String, _ a: A?, nummer: Int? = nil, repo: String? = nil) {
      let o = GitHubActies.herken(t, nu: nu)
      check(o?.actie == a && (nummer == nil || o?.nummer == nummer) && (repo == nil || o?.repo == repo), t, "\(String(describing: o))")
    }
    h("markeer alle GitHub-meldingen als gelezen", .gelezen)
    h("mark my github notifications as read", .gelezen)
    h("demp de melding over #42", .dempen, nummer: 42)
    h("mute the thread for issue 42", .dempen, nummer: 42)
    h("reageer op #12 in OfficialKamelo/melo-ios: dank, ik kijk er maandag naar", .reactie("dank, ik kijk er maandag naar"), nummer: 12, repo: "OfficialKamelo/melo-ios")
    h("comment on PR 7: looks good to me", .reactie("looks good to me"), nummer: 7)
    h("sluit issue #12", .sluit, nummer: 12)
    h("close #31 in melo-mac repo", .sluit, nummer: 31, repo: "melo-mac")
    h("heropen issue #12", .heropen, nummer: 12)
    h("zet het label bug bij #12", .label("bug"), nummer: 12)
    h("add label needs-review to #8", .label("needs-review"), nummer: 8)
    h("vraag @sanne om een review op PR #9", .reviewer("sanne"), nummer: 9)
    h("request review from tom on #9", .reviewer("tom"), nummer: 9)
    h("wijs #12 toe aan priya", .wijsToe("priya"), nummer: 12)
    h("assign issue 12 to priya", .wijsToe("priya"), nummer: 12)
    // Nooit: mergen, pushen, releasen; en uitleg of lezen is geen actie
    h("merge PR #9", nil)
    h("push de branch naar github", nil)
    h("maak een release op github", nil)
    h("welke pull requests wachten op mij?", nil)
    h("hoe sluit ik een issue op GitHub?", nil)
    h("sluit issue", nil)   // geen nummer of naam: niet raden
    check(GitHubActies.herken("reageer op #12: merge maar als je klaar bent", nu: nu)?.actie == .reactie("merge maar als je klaar bent"), "het woord merge in je eigen reactie mag")

    // Welke items
    let items = [GitHubDoel(id: "a/x#12", repo: "OfficialKamelo/melo-ios", nummer: 12, titel: "Login bug", open: true),
                 GitHubDoel(id: "a/y#12", repo: "OfficialKamelo/melo-mac", nummer: 12, titel: "Andere 12", open: true),
                 GitHubDoel(id: "a/x#9", repo: "OfficialKamelo/melo-ios", nummer: 9, titel: "Nieuwe kaart", pr: true, open: true)]
    check(GitHubActies.kies(items, voor: .init(actie: .sluit, nummer: 12)).count == 2, "zelfde nummer in twee repo's: allebei op de kaart, jij kiest")
    check(GitHubActies.kies(items, voor: .init(actie: .sluit, repo: "melo-mac", nummer: 12)).map(\.repo) == ["OfficialKamelo/melo-mac"], "met repo: die ene")
    check(GitHubActies.kies(items, voor: .init(actie: .reviewer("tom"), nummer: 12)).isEmpty, "reviewer alleen bij een pull request")
    check(GitHubActies.kies(items, voor: .init(actie: .heropen, nummer: 12)).isEmpty, "heropenen alleen wat dicht is")
    let zoek = GitHubActies.zoekPad(.init(actie: .sluit, naam: "login", periode: MailPeriode.uit("vorige week", nu: nu))).removingPercentEncoding ?? ""
    check(zoek.contains("involves:@me") && zoek.contains("is:open") && zoek.contains("updated:2026-11-02..2026-11-08") && zoek.contains("login"), "zoeken: betrokken, open, bijgewerkt in het tijdvak", zoek)

    // Wat GitHub krijgt
    let x = items[0]
    check(GitHubActies.verzoek(.sluit, x).methode == "PATCH" && GitHubActies.verzoek(.sluit, x).pad == "/repos/OfficialKamelo/melo-ios/issues/12" && GitHubActies.verzoek(.sluit, x).body?["state"] as? String == "closed", "GitHub: sluiten = PATCH state closed")
    check(GitHubActies.verzoek(.reviewer("tom"), items[2]).pad == "/repos/OfficialKamelo/melo-ios/pulls/9/requested_reviewers", "GitHub: reviewer vragen")
    check(GitHubActies.verzoek(.dempen, GitHubDoel(id: "t1", repo: "", nummer: 0, titel: "", draad: "t1")).body?["ignored"] as? Bool == true, "GitHub: dempen = ignored")
    for a in [A.gelezen, .dempen, .volgen, .reactie("x"), .sluit, .heropen, .label("l"), .reviewer("r"), .wijsToe("w")] {
      let p = GitHubActies.verzoek(a, x).pad
      check(!p.contains("/merge") && !p.contains("/releases") && !p.contains("/git/") && GitHubActies.verzoek(a, x).methode != "DELETE", "GitHub: nooit mergen, releasen of wissen (\(a))")
    }

    // Uitvoeren, nakijken, terugzetten
    let nep = NepGitHub()
    nep.issues = ["OfficialKamelo/melo-ios#12": ["state": "open", "labels": [], "assignees": []], "OfficialKamelo/melo-ios#9": ["state": "open", "labels": []]]
    nep.draden = ["t1": (true, false)]
    GitHubActies.api = { m, p, b in try nep.doe(m, p, b) }
    let dicht = await doeMetTik(.sluit, x)
    check(dicht?.open == false && nep.issues["OfficialKamelo/melo-ios#12"]?["state"] as? String == "closed", "sluiten, nagekeken")
    if let dicht, let t = GitHubActies.terug(.sluit) { check(await doeMetTik(t, dicht) != nil && nep.issues["OfficialKamelo/melo-ios#12"]?["state"] as? String == "open", "terug: heropend") }
    let r = await doeMetTik(.reactie("dank!"), x)
    check(r?.reactie ?? 0 > 0 && nep.reacties.values.contains("dank!"), "reactie geplaatst, nagekeken")
    if let r { check(await doeMetTik(.reactieWeg, r) != nil && nep.reacties.isEmpty, "terug: reactie weg") }
    check(await doeMetTik(.label("bug"), x) != nil, "label erbij, nagekeken")
    check(await doeMetTik(.labelWeg("bug"), x) != nil && ((nep.issues["OfficialKamelo/melo-ios#12"]?["labels"] as? [Any]) ?? [1]).isEmpty, "terug: label weg")
    check(await doeMetTik(.reviewer("tom"), items[2]) != nil && nep.reviewers["OfficialKamelo/melo-ios#9"] == ["tom"], "reviewer gevraagd")
    check(await doeMetTik(.reviewerWeg("tom"), items[2]) != nil && nep.reviewers["OfficialKamelo/melo-ios#9"] == [], "terug: verzoek ingetrokken")
    check(await doeMetTik(.wijsToe("priya"), x) != nil, "toegewezen")
    check(await doeMetTik(.toewijzingWeg("priya"), x) != nil, "terug: toewijzing weg")
    let draad = GitHubDoel(id: "t1", repo: "a/b", nummer: 3, titel: "x", draad: "t1")
    check(await doeMetTik(.gelezen, draad) != nil && nep.draden["t1"]?.unread == false, "melding gelezen")
    check(GitHubActies.terug(.gelezen) == nil, "gelezen kan niet terug (GitHub kent geen ongelezen)")
    check(await doeMetTik(.dempen, draad) != nil && nep.draden["t1"]?.ignored == true, "gedempt")
    check(await doeMetTik(.volgen, draad) != nil && nep.draden["t1"]?.ignored == false, "terug: weer volgen")
    nep.negeer = true
    check(await doeMetTik(.label("x"), x) == nil, "nakijken mislukt: niet gedaan")
    nep.negeer = false
    check(await doeMetTik(.sluit, GitHubDoel(id: "z", repo: "a/b", nummer: 99, titel: "z")) == nil, "onbekend issue: eerlijk mislukt")
    check(!nep.log.contains { $0.contains("/merge") || $0.contains("/releases") }, "nooit mergen of releasen")

    let meld = GitHubActies.meldingen(uit: [["id": "t7", "unread": true, "subject": ["title": "Bug in login", "url": "https://api.github.com/repos/a/b/issues/5", "type": "Issue"], "repository": ["full_name": "a/b"]]])
    check(meld.first?.nummer == 5 && meld.first?.draad == "t7" && meld.first?.repo == "a/b", "meldingen lezen")
    let gevonden = GitHubActies.items(uit: ["items": [["number": 4, "title": "x", "state": "closed", "repository_url": "https://api.github.com/repos/a/b", "pull_request": [:]]]])
    check(gevonden.first?.pr == true && gevonden.first?.open == false && gevonden.first?.repo == "a/b", "zoekresultaten lezen")
    check(GitHubActies.zin(.sluit, gelukt: [x], mislukt: []) == "Gesloten: OfficialKamelo/melo-ios#12.", "zin", GitHubActies.zin(.sluit, gelukt: [x], mislukt: []))

    print("GitHubActies: \(goed) goed, \(fout) fout")
    if fout > 0 { exit(1) }
  }
}
