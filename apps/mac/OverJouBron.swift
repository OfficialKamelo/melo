// Over jou die je kunt nakijken (22 okt 2026, top 5 uit "Wat Melo nog mist"): per feit waar het vandaan komt en of het
// gevoelig is, en een gesprek zonder Over jou. Melo leert nog steeds vanzelf (besluit 16 okt), maar alleen van de woorden die
// jij typte: tekst uit een afbeelding, document, geselecteerde tekst of zoekresultaat komt nooit in Over jou (Chat.leerbaar).
// Zelfde velden als op de iPhone (App/OverJou.swift): `bron` = gesprek / zelf / overnemen, `gevoelig` = waar of niet.
import Foundation

/// Waar een onthouden feit vandaan komt.
enum Bron: String, Codable, Sendable, CaseIterable {
  /// Melo haalde het vanzelf uit iets wat je typte.
  case gesprek
  /// Je vroeg het zelf ("Onthoud dat ik…").
  case zelf
  /// Overgenomen uit ChatGPT, Claude of Gemini (Overnemen.swift).
  case overnemen

  var naam: String {
    switch self {
    case .gesprek: return L("Uit een gesprek", "From a chat")
    case .zelf: return L("Jij vroeg het", "You asked")
    case .overnemen: return L("Overgenomen", "Brought over")
    }
  }
}

extension Geheugen {
  /// Gevoelige onderwerpen, met woorden die in een feit staan. "*" = alles wat zo begint ("depressi*" vangt depressie en
  /// depressief). Bewust smal: "Mijn vriend heet Daan" is niet gevoelig, "Ik ben gescheiden van Mark" wel.
  nonisolated static let gevoeligeWoorden: [(soort: String, woorden: [String])] = [
    ("gezondheid", ["diabetes", "kanker", "tumor", "depressi*", "angststoornis", "paniekaanval*", "burn-out", "burnout", "adhd", "autisme", "autistisch",
                    "therapie", "therapeut", "psycholoog", "psychiater", "medicijn*", "medicatie", "antidepressiva", "chronisch", "zwanger*", "miskraam",
                    "ivf", "hiv", "soa", "astma", "epilepsie", "migraine", "eetstoornis", "anorexia", "boulimia", "verslaafd", "verslaving", "operatie",
                    "diagnose", "ziekenhuis", "bloeddruk", "cholesterol", "schildklier", "menopauze", "bipolair", "ptss", "trauma",
                    "chemo", "dementie", "alzheimer", "parkinson", "reuma", "allergie", "allergisch", "coeliakie", "endometriose", "pcos",
                    "cancer", "depress*", "anxiety", "panic", "therapy", "therapist", "psychologist", "psychiatrist", "medication", "antidepressant*",
                    "chronic", "pregnan*", "miscarriage", "asthma", "epilepsy", "addict*", "surgery", "diagnos*", "hospital", "blood", "thyroid",
                    "menopause", "bipolar", "ptsd", "dementia", "allerg*", "autism", "autistic"]),
    ("relatie", ["gescheiden", "scheiding", "scheiden", "relatie", "vreemdgegaan", "vreemdgaan", "verliefd", "affaire", "huwelijk", "weduwe", "weduwnaar",
                 "divorce*", "breakup", "cheated", "cheating", "affair", "marriage", "widow*"]),
    ("geld", ["schuld", "schulden", "lening", "hypotheek", "salaris", "inkomen", "bijstand", "uitkering", "failliet", "faillissement", "werkloos", "ontslagen",
              "debt*", "loan", "mortgage", "salary", "income", "bankrupt*", "unemployed"]),
    // Geen "geloof": "ik geloof dat het gaat regenen" is "ik denk" (naloop 22 okt). Wel de woorden die alleen over religie gaan.
    ("identiteit", ["homo", "lesbisch", "biseksueel", "transgender", "queer", "gay", "lesbian", "bisexual", "trans", "nonbinair", "nonbinary",
                    "gelovig", "geloofsovertuiging", "moslim", "christen", "christelijk", "joods", "hindoe", "boeddhist", "religie", "religieus",
                    "muslim", "christian", "jewish", "religion", "religious"]),
  ]
  /// Woorden waaraan je ziet dat een vraag over zo'n onderwerp gaat, ook zonder het woord uit het feit. Geen alledaagse woorden
  /// met een tweede betekenis (naloop 22 okt): niet "love" (I'd love…), "ex" (ex-collega), "pay" (pay attention) of
  /// "rekening" (rekening houden met).
  nonisolated static let onderwerpWoorden: [String: [String]] = [
    "gezondheid": ["dokter", "arts", "huisarts", "gezond", "gezondheid", "klacht*", "symptoom", "symptomen", "medisch*", "pijn", "ziek", "ziekte", "uitslag*",
                   "bloed*", "doctor", "health*", "symptom*", "medical", "sick", "illness", "pain", "insuline", "insulin", "suiker", "sugar"],
    "relatie": ["relatie", "relaties", "relatieproblemen", "liefde", "daten", "partner", "ex-partner", "ex-man", "ex-vrouw", "exman", "exvrouw",
                "trouwen", "relationship", "relationships", "dating", "husband", "wife", "boyfriend", "girlfriend"],
    "geld": ["geld", "kosten", "betalen", "budget", "sparen", "bankrekening", "belasting", "belastingaangifte", "money", "afford", "savings", "bills", "taxes"],
    "identiteit": ["seks", "seksueel", "seksualiteit", "geaardheid", "kerk", "moskee", "synagoge", "tempel", "bidden", "sex", "sexual", "sexuality",
                   "orientation", "church", "mosque", "synagogue", "pray", "praying"],
  ]

  nonisolated static func komtVoor(_ lijst: [String], in w: Set<String>) -> Bool {
    lijst.contains { s in s.hasSuffix("*") ? w.contains { $0.hasPrefix(s.dropLast()) } : w.contains(s) }
  }
  /// Welke gevoelige onderwerpen in een feit staan.
  nonisolated static func gevoeligeSoorten(_ t: String) -> Set<String> {
    let w = woorden(t).union(t.lowercased().split { !$0.isLetter && $0 != "-" }.map(String.init))
    return Set(gevoeligeWoorden.filter { komtVoor($0.woorden, in: w) }.map(\.soort))
  }
  nonisolated static func gevoelig(_ t: String) -> Bool { !gevoeligeSoorten(t).isEmpty }
  /// Over welke gevoelige onderwerpen een bericht gaat.
  nonisolated static func onderwerpen(_ bericht: String) -> Set<String> {
    let w = woorden(bericht).union(bericht.lowercased().split { !$0.isLetter && $0 != "-" }.map(String.init))
    return gevoeligeSoorten(bericht).union(onderwerpWoorden.filter { komtVoor($0.value, in: w) }.map(\.key))
  }
  /// Een gevoelig stukje gaat alleen mee als het bericht over hetzelfde onderwerp gaat, of in een vaste groep valt (eten ↔
  /// diabetes), zoals op de iPhone. Gedeelde woorden tellen niet, ook een naam niet: "Ik ben gescheiden van Mark" hoort niet
  /// bij "Wat geef ik Mark voor zijn verjaardag?" (naloop 22 okt), en "vorig jaar" niet bij een vakantie "dit jaar".
  nonisolated static func pastGevoelig(_ stuk: String, bij bericht: String) -> Bool {
    if !gevoeligeSoorten(stuk).isDisjoint(with: onderwerpen(bericht)) { return true }
    return groepen.contains { g in !g.isDisjoint(with: woorden(stuk)) && !g.isDisjoint(with: woorden(bericht)) }
  }
}
