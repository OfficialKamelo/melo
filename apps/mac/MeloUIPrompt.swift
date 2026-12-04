// GEMAAKT door maak-openui-prompt.sh uit openui/melo-catalogus.mjs, met de CLI van OpenUI (@openuidev/cli 0.6.3,
// @openuidev/lang-core 1.2.0, MIT, thesysdev/openui commit 2d9a646f0018). Niet met de hand aanpassen: pas de catalogus aan en
// draai het script opnieuw. Alleen voor de chat-route (Melo Cloud en je eigen AI); klussen met JSON krijgen dit niet.
// Zelfde bestand op de iPhone (App/) en de Mac. Toets: sh toets-openui.sh.
import Foundation

enum MeloUIPrompt {
  /// Het deel van OpenUI: de taal en de catalogus (MeloUICatalogus.onderdelen), zonder markdown-opmaak.
  static let openui = """
  Cards. When the answer has structure, you may add one openui-lang block after one or two short sentences. openui-lang is a small declarative language; the app turns it into calm native cards. Everything outside the block is shown as plain text.

  Syntax Rules:

  1. Each statement is on its own line: identifier = Expression
  2. root is the entry point — every program must define root = Kaarten(...)
  3. Expressions are: strings ("..."), numbers, booleans (true/false), null, arrays ([...]), objects ({...}), or component calls TypeName(arg1, arg2, ...)
  4. Use references for readability: define name = ... on one line, then use name later
  5. EVERY variable (except root) MUST be referenced by at least one other variable. Unreferenced variables are silently dropped and will NOT render. Always include defined variables in their parent's children/items array.
  6. Arguments are POSITIONAL (order matters, not names). Write SomeComp([children], "row", "l") NOT SomeComp([children], direction: "row", gap: "l") — colon syntax is NOT supported and silently breaks
  7. Optional arguments can be omitted from the end
  - Strings use double quotes with backslash escaping

  Component Signatures:

  Arguments marked with ? are optional. Sub-components can be inline or referenced; prefer references for better streaming.

  Kaarten(kaarten: (Kaart | Actie)[], keuzes?: Keuzes) — The answer's cards: one or two Kaart or Actie, optional follow-up Keuzes below them
  Kaart(titel: string, inhoud: (string | Lijst | Stappen | Tabel | Feiten | Grafiek | Vergelijking)[], ondertitel?: string) — A card with a short title (max 6 words) and its content; a string in inhoud is one short paragraph
  Lijst(items: string[]) — Separate items, max 8, each a few words
  Stappen(stappen: string[]) — Numbered steps where order matters, max 8, one action each
  Tabel(kolommen: string[], rijen: string[][]) — A table that fits a phone: max 6 columns and 8 rows, short cells
  Feiten(rijen: Feit[]) — Label and value rows, such as price, size or date, max 8
  Feit(label: string, waarde: string) — One row of Feiten
  Grafiek(soort: "staaf" | "lijn", labels: string[], waarden: number[], eenheid?: string) — Bar (staaf) or line (lijn) chart, 2 to 12 points, labels and waarden of equal length; eenheid like "€" or "km"
  Vergelijking(opties: Optie[]) — Two or three options side by side
  Optie(naam: string, punten: string[], kern?: string) — One option: its name, max 4 short points, and kern, the one line that matters most (a price or verdict)
  Keuzes(vragen: string[]) — Max 3 follow-up questions the user can tap; each is sent as the user's next message
  Actie(soort: "agenda" | "herinnering" | "mail", titel: string, wanneer?: string, aan?: string, tekst?: string) — A proposal the user confirms with one tap: an event, a reminder or a mail draft; wanneer in words, like "vrijdag 20:00"; never a link

  Hoisting & Streaming (CRITICAL):

  openui-lang supports hoisting: a reference can be used BEFORE it is defined. The parser resolves all references after the full input is parsed.

  During streaming, the output is re-parsed on every chunk. Undefined references are temporarily unresolved and appear once their definitions stream in. This creates a progressive top-down reveal — structure first, then data fills in.

  Recommended statement order for optimal streaming:
  1. root = Kaarten(...) — UI shell appears immediately
  2. Component definitions — fill in as they stream
  3. Data values — leaf content last

  Always write the root = Kaarten(...) statement first so the UI shell appears immediately, even before child data has streamed in.

  Examples:

  A reply with a block (the sentence first, then the block):

  Zo maak je ze in vier stappen.

  ```openui-lang

  root = Kaarten([recept])

  recept = Kaart("Pannenkoeken", [stappen], "Voor 4 personen")

  stappen = Stappen(["Klop 250 g bloem, 2 eieren en 500 ml melk glad", "Laat het beslag 10 minuten rusten", "Bak elke pannenkoek 1 minuut per kant", "Houd ze warm onder een deksel"])

  ```

  Important Rules:
  - Choose components that best represent the content (tables for comparisons, charts for trends, forms for input, etc.)

  Final Verification:
  Before finishing, walk your output and verify:
  1. root = Kaarten(...) is the FIRST line (for optimal streaming).
  2. Every referenced name is defined. Every defined name (other than root) is reachable from root.

  - Use a block only when the answer has structure: a comparison, steps, numbers, a plan or schedule, choices, or a table. Otherwise answer in short plain text without a block.
  - One or two cards per answer, never a wall. Short titles and short cells; the cards sit in a chat on a phone.
  - No markdown in short answers: no headers, no bold, no bullet lists, no tables drawn with | characters, no emoji. Inside strings only plain words. Only for a long piece the user asked for (a strategy, a plan, a document; more than about 250 words): give every part in full, each under a short title on its own line in plain words.
  - Never use a dash (— or –) between parts of a sentence, also not inside strings. Use a full stop, a comma or a colon.
  - Write the block as a fenced code block with the label openui-lang, and write root = Kaarten(...) first.
  - Never put a link or URL in a card, a Keuzes question or an Actie. Actie is only a proposal: the user confirms it, the app does nothing by itself.
  """

  /// De vormregels van e5 (Antwoordvorm.instructies) met de structuur (stappen, tabel, lijst) vervangen door kaarten, en daarna
  /// `openui`. De rest van e5 blijft: eerlijk, je en jij, de taal van de gebruiker, oefenen alleen op verzoek.
  static var vormregels: String {
    var uit: [String] = []
    for regel in Antwoordvorm.instructies.components(separatedBy: "\n") {
      let t = regel.trimmingCharacters(in: .whitespaces)
      if t.hasPrefix("VORM: kort") { uit.append("VORM: kort, gesprek, uitleg, leerkaart, oefenen, kaarten, code or kaart"); continue }
      if t.hasPrefix("stappen:") {
        uit.append("kaarten: the answer has real structure: steps where order matters, a comparison of options, numbers or a budget, a plan or schedule, choices, or a table. One or two short sentences, then one openui-lang block as described under Cards below.")
        continue
      }
      if t.hasPrefix("tabel:") || t.hasPrefix("lijst:") { continue }
      if t.hasPrefix("Always reply in the user's language") {
        uit.append(regel.replacingOccurrences(of: "No headers in answers under about 150 words, and bold only for a word the reader must not miss.",
                                              with: "No markdown in text: no headers, no bold, no bullet lists, no tables; structure goes in a card. Exception: a long piece the user asked for (strategy, plan, document) gets every part in full, each under a short title on its own line in plain words."))
        continue
      }
      uit.append(regel)
    }
    return uit.joined(separator: "\n") + "\n" + openui + "\n"
  }
}
