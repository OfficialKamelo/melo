// De Melo-catalogus voor OpenUI Lang (2 dec 2026): dezelfde componenten als MeloUICatalogus.swift, in de vorm die de CLI van
// OpenUI leest (createLibrary/defineComponent uit @openuidev/lang-core, schema's met zod). Alleen om de prompt te maken:
// sh maak-openui-prompt.sh. De app draait geen JavaScript; de uitkomst staat als vaste tekst in App/MeloUIPrompt.swift.
// Positionele volgorde = volgorde van de velden. Verplicht eerst. Alleen velden achteraan toevoegen (spec prompt.md 3.2).
import { createLibrary, defineComponent } from "@openuidev/lang-core";
import { z } from "zod";

const c = (name, description, props) => defineComponent({ name, description, props: z.object(props), component: null });

const Lijst = c("Lijst", "Separate items, max 8, each a few words", { items: z.array(z.string()) });
const Stappen = c("Stappen", "Numbered steps where order matters, max 8, one action each", { stappen: z.array(z.string()) });
const Tabel = c("Tabel", "A table that fits a phone: max 6 columns and 8 rows, short cells", {
  kolommen: z.array(z.string()), rijen: z.array(z.array(z.string())),
});
const Feit = c("Feit", "One row of Feiten", { label: z.string(), waarde: z.string() });
const Feiten = c("Feiten", "Label and value rows, such as price, size or date, max 8", { rijen: z.array(Feit.ref) });
const Grafiek = c("Grafiek", 'Bar (staaf) or line (lijn) chart, 2 to 12 points, labels and waarden of equal length; eenheid like "€" or "km"', {
  soort: z.enum(["staaf", "lijn"]), labels: z.array(z.string()), waarden: z.array(z.number()), eenheid: z.string().optional(),
});
const Optie = c("Optie", "One option: its name, max 4 short points, and kern, the one line that matters most (a price or verdict)", {
  naam: z.string(), punten: z.array(z.string()), kern: z.string().optional(),
});
const Vergelijking = c("Vergelijking", "Two or three options side by side", { opties: z.array(Optie.ref) });
const Kaart = c("Kaart", "A card with a short title (max 6 words) and its content; a string in inhoud is one short paragraph", {
  titel: z.string(),
  inhoud: z.array(z.union([z.string(), Lijst.ref, Stappen.ref, Tabel.ref, Feiten.ref, Grafiek.ref, Vergelijking.ref])),
  ondertitel: z.string().optional(),
});
const Keuzes = c("Keuzes", "Max 3 follow-up questions the user can tap; each is sent as the user's next message", { vragen: z.array(z.string()) });
const Actie = c("Actie", 'A proposal the user confirms with one tap: an event, a reminder or a mail draft; wanneer in words, like "vrijdag 20:00"; never a link', {
  soort: z.enum(["agenda", "herinnering", "mail"]), titel: z.string(),
  wanneer: z.string().optional(), aan: z.string().optional(), tekst: z.string().optional(),
});
const Kaarten = c("Kaarten", "The answer's cards: one or two Kaart or Actie, optional follow-up Keuzes below them", {
  kaarten: z.array(z.union([Kaart.ref, Actie.ref])), keuzes: Keuzes.ref.optional(),
});

export const library = createLibrary({
  id: "melo",
  root: "Kaarten",
  components: [Kaarten, Kaart, Lijst, Stappen, Tabel, Feiten, Feit, Grafiek, Vergelijking, Optie, Keuzes, Actie],
});

// Melo zet zelf de inleiding en de regels erbij (zie MeloUIPrompt.swift); de CLI maakt het deel over de taal en de catalogus.
export const promptOptions = {
  preamble: "Cards. When the answer has structure, you may add one openui-lang block after one or two short sentences. openui-lang is a small declarative language; the app turns it into calm native cards. Everything outside the block is shown as plain text.",
  inlineMode: false,
  examples: [
    "A reply with a block (the sentence first, then the block):",
    "Zo maak je ze in vier stappen.",
    "```openui-lang",
    "root = Kaarten([recept])",
    "recept = Kaart(\"Pannenkoeken\", [stappen], \"Voor 4 personen\")",
    "stappen = Stappen([\"Klop 250 g bloem, 2 eieren en 500 ml melk glad\", \"Laat het beslag 10 minuten rusten\", \"Bak elke pannenkoek 1 minuut per kant\", \"Houd ze warm onder een deksel\"])",
    "```",
  ],
  toolCalls: false,
  bindings: false,
  additionalRules: [
    "Use a block only when the answer has structure: a comparison, steps, numbers, a plan or schedule, choices, or a table. Otherwise answer in short plain text without a block.",
    "One or two cards per answer, never a wall. Short titles and short cells; the cards sit in a chat on a phone.",
    "No markdown anywhere: no headers, no bold, no bullet lists, no tables drawn with | characters, no emoji. Inside strings only plain words.",
    "Never use a dash (— or –) between parts of a sentence, also not inside strings. Use a full stop, a comma or a colon.",
    "Write the block as a fenced code block with the label openui-lang, and write root = Kaarten(...) first.",
    "Never put a link or URL in a card, a Keuzes question or an Actie. Actie is only a proposal: the user confirms it, the app does nothing by itself.",
  ],
};
