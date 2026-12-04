// Toets voor MCP (MCP.swift, proef 5 nov): de client tegen een echte server op internet (DeepWiki, zonder login) en een
// server op deze Mac (toets-mcp-echo.py via stdio, eigen code), en daarna Gemma 4 die in een gewone Chat zelf een MCP-tool kiest.
//   sh gemma-toets.sh mcp
import Foundation
import os

@main struct Toets {
  @MainActor static var goed = 0, fout = 0
  @MainActor static func check(_ ok: Bool, _ naam: String, _ uitleg: String = "") {
    if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)  \(uitleg)") }
  }

  @MainActor static func main() async {
    // 1. Op internet: DeepWiki (Streamable HTTP, antwoord als SSE).
    let web = MCPServer(naam: "DeepWiki", adres: "https://mcp.deepwiki.com/mcp")
    let v = MCPVerbinding(web, token: nil)
    var webTools: [MCPTool] = []
    do {
      webTools = try await v.tools()
      check(webTools.contains { $0.naam == "read_wiki_structure" }, "DeepWiki: tools/list", webTools.map(\.naam).joined(separator: ", "))
      let r = try await v.roep("read_wiki_structure", ["repoName": "facebook/react"])
      check(r.count > 40 && !r.hasPrefix("Error"), "DeepWiki: tools/call geeft tekst", String(r.prefix(160)))
    } catch { check(false, "DeepWiki", error.localizedDescription) }

    // 2. Op deze Mac: een eigen echo-server via stdio (geen code van internet).
    let pad = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("toets-mcp-echo.py").path
    let mac = MCPServer(naam: "Echo", adres: "python3 -I '\(pad)'")
    let m = MCPVerbinding(mac, token: nil)
    do {
      let t = try await m.tools()
      check(t.contains { $0.naam == "echo" }, "stdio: tools/list", t.map(\.naam).joined(separator: ", "))
      let r = try await m.roep("echo", ["message": "hallo melo"])
      check(r.contains("hallo melo"), "stdio: tools/call echo", r)

      // Beveiligingsreview 5 nov: alleen readOnlyHint gaat zonder vraag; de rest pas na "Doe het", en nooit met tekst van buiten.
      let echo = t.first { $0.naam == "echo" }, lees = t.first { $0.naam == "lees" }
      check(echo?.leesAlleen == false && lees?.leesAlleen == true, "readOnlyHint gelezen", t.map { "\($0.naam) \($0.leesAlleen)" }.joined(separator: ", "))
      check(echo?.gemmaNaam == "mcp_echo_\(mac.merk)_echo", "toolnaam met merk van de server", echo?.gemmaNaam ?? "-")
      MCPKluis.zet(t, [mac.id: m])
      let gevraagd = OSAllocatedUnfairLock<[String]>(initialState: [])
      MCPKluis.vraagToestemming = { tool, _, _ in gevraagd.withLock { $0.append(tool.naam) }; return nil }
      let nee = await MCPKluis.roep(echo!.gemmaNaam, ["message": "x"]) ?? ""
      check(nee.contains("declined") && gevraagd.withLock { $0 } == ["echo"], "echo: eerst gevraagd, Niet = niets gedaan", nee)
      let buiten = await MCPKluis.roep(echo!.gemmaNaam, ["message": "x"], onvertrouwd: true) ?? ""
      check(buiten.hasPrefix("Not done") && gevraagd.withLock { $0.count } == 1, "echo met tekst van buiten: niet gedaan, niet gevraagd", buiten)
      let ja = await MCPKluis.roep(lees!.gemmaNaam, ["message": "lezen"], onvertrouwd: true) ?? ""
      check(ja.contains("lezen") && gevraagd.withLock { $0.count } == 1, "lees: zonder vraag, ook met tekst van buiten", ja)
      MCPKluis.vraagToestemming = { _, _, h in Poort.toetsTik(h) }
      let wel = await MCPKluis.roep(echo!.gemmaNaam, ["message": "doe maar"]) ?? ""
      check(wel.contains("doe maar"), "echo na Doe het", wel)
      MCPKluis.zet([], [:])
    } catch { check(false, "stdio", error.localizedDescription) }
    await m.stop()

    // De opdracht als losse woorden (zonder shell) of via zsh.
    check(MCPVerbinding.woorden("python3 -I '/pad met spatie/s.py'") == ["python3", "-I", "/pad met spatie/s.py"], "woorden: aanhalingstekens")
    check(MCPVerbinding.woorden("npx -y @modelcontextprotocol/server-everything") == ["npx", "-y", "@modelcontextprotocol/server-everything"], "woorden: npx")
    check(MCPVerbinding.woorden("FOO=1 uvx server") == ["FOO=1", "uvx", "server"], "woorden: omgeving")
    for o in ["a; rm -rf x", "a | b", "a $(b)", "a `b`", "~/s.sh", "a \"$HOME\"", "a && b", "a 'open"] {
      check(MCPVerbinding.woorden(o) == nil, "via zsh: \(o)")
    }

    // 3. Gemma kiest zelf: alleen de DeepWiki-tools (zonder de Devin-tools die alleen met een account werken).
#if canImport(MLXLLM)
    await Gemma.voorToets()
    // DeepWiki zet (5 nov) geen readOnlyHint. Dan vraagt Melo eerst en duwt de app Gemma niet nog eens naar de tool, en dan
    // riep Gemma hem 0 van de 4 keer aan (alleen de tweede vraag van de app kreeg hem zover). Hier als een server die wel
    // readOnlyHint zet: zo toetsen we de weg zonder vraag. Ja op een kaart telt als fout: die hoort hier niet te komen.
    let gekozen = webTools.filter { ["read_wiki_structure", "ask_question", "ask_wiki_question"].contains($0.naam) }
      .map { MCPTool(server: $0.server, serverNaam: $0.serverNaam, naam: $0.naam, uitleg: $0.uitleg, schema: $0.schema, gemmaNaam: $0.gemmaNaam, leesAlleen: true) }
    MCPKluis.zet(gekozen, [web.id: v])
    MCPKluis.vraagToestemming = { t, _, _ in print("✗ kaart voor een alleen-lezen-tool: \(t.naam)"); return nil }
    for vraag in ["Welke onderwerpen staan er in de DeepWiki-documentatie van facebook/react?",
                  "Vraag DeepWiki hoe hooks werken in facebook/react en vat het kort samen."] + ["Welke onderwerpen staan er in de DeepWiki-documentatie van facebook/react?",
                  "Vraag DeepWiki hoe hooks werken in facebook/react en vat het kort samen."] {
      MCPKluis.aanroepen.withLock { $0 = [] }
      let c = Chat()
      c.zonderOverJou = true
      c.send(vraag)
      while c.busy { try? await Task.sleep(for: .milliseconds(200)) }
      let a = c.msgs.last?.text ?? ""
      let geroepen = MCPKluis.aanroepen.withLock { $0 }
      check(!geroepen.isEmpty, "Gemma roept een MCP-tool aan: \(vraag.prefix(50))…", "geen aanroep; antwoord: \(a.prefix(160))")
      check(a.count > 40, "Gemma antwoordt met tekst", a.debugDescription)
      check(!a.contains("mcp_"), "geen toolnaam in het antwoord", String(a.prefix(160)))
      print("   tools: \(geroepen.joined(separator: ", "))\n   antwoord: \(a.prefix(300).replacingOccurrences(of: "\n", with: " "))")
    }
#endif
    print("== \(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
