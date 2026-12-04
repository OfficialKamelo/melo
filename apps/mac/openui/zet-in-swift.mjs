// Zet de prompt van `openui generate` om in App/MeloUIPrompt.swift (maak-openui-prompt.sh). Zonder markdown-opmaak: koppen worden
// gewone regels, ** en `-tekens gaan eruit (de vorm van de prompt kleurt het antwoord, zie Antwoordvorm.swift). De voorbeeldfence
// (```openui-lang) blijft: die vorm moet het model juist schrijven.
import { readFileSync } from "node:fs";

const ruw = readFileSync(process.argv[2], "utf8").replace(/\r\n/g, "\n").trim();
const regels = ruw.split("\n").map((r) => {
  if (/^```/.test(r)) return r;
  let t = r.replace(/^#{1,6}\s+(.*)$/, "$1:").replace(/\*\*/g, "").replace(/`/g, "");
  return t;
});
const tekst = regels.join("\n").replace(/\n{3,}/g, "\n\n");
if (/\*\*|^#|markdown table/m.test(tekst)) { console.error("markdown in de prompt"); process.exit(1); }
const swift = tekst.replace(/\\/g, "\\\\");

process.stdout.write(`// GEMAAKT door maak-openui-prompt.sh uit openui/melo-catalogus.mjs, met de CLI van OpenUI (@openuidev/cli 0.6.3,
// @openuidev/lang-core 1.2.0, MIT, thesysdev/openui commit 2d9a646f0018). Niet met de hand aanpassen: pas de catalogus aan en
// draai het script opnieuw. Alleen voor de chat-route (Melo Cloud en je eigen AI); klussen met JSON krijgen dit niet.
// Zelfde bestand op de iPhone (App/) en de Mac. Toets: sh toets-openui.sh.
import Foundation

enum MeloUIPrompt {
  /// Het deel van OpenUI: de taal en de catalogus (MeloUICatalogus.onderdelen), zonder markdown-opmaak.
  static let openui = """
${swift.split("\n").map((r) => (r ? "  " + r : "")).join("\n")}
  """

  /// De vormregels van e5 (Antwoordvorm.instructies) met de structuur (stappen, tabel, lijst) vervangen door kaarten, en daarna
  /// \`openui\`. De rest van e5 blijft: eerlijk, je en jij, de taal van de gebruiker, oefenen alleen op verzoek.
  static var vormregels: String {
    var uit: [String] = []
    for regel in Antwoordvorm.instructies.components(separatedBy: "\\n") {
      let t = regel.trimmingCharacters(in: .whitespaces)
      if t.hasPrefix("VORM: kort") { uit.append("VORM: kort, gesprek, uitleg, leerkaart, oefenen, kaarten, code or kaart"); continue }
      if t.hasPrefix("stappen:") {
        uit.append("kaarten: the answer has real structure: steps where order matters, a comparison of options, numbers or a budget, a plan or schedule, choices, or a table. One or two short sentences, then one openui-lang block as described under Cards below.")
        continue
      }
      if t.hasPrefix("tabel:") || t.hasPrefix("lijst:") { continue }
      if t.hasPrefix("Always reply in the user's language") {
        uit.append(regel.replacingOccurrences(of: "No headers in answers under about 150 words, and bold only for a word the reader must not miss.",
                                              with: "No markdown in text: no headers, no bold, no bullet lists, no tables; structure goes in a card."))
        continue
      }
      uit.append(regel)
    }
    return uit.joined(separator: "\\n") + "\\n" + openui + "\\n"
  }
}
`);
