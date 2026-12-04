// Toets voor Gedeeld/Opname.swift: sh toets-opname.sh <opname> [taal]. Schrijft uit op deze Mac, zoals de app op de iPhone.
import Foundation
import FoundationModels

@main struct Toets {
  static func main() async {
    let a = CommandLine.arguments
    guard a.count > 1 else { print("Gebruik: toets-opname <bestand> [nl_NL]"); exit(2) }
    let begin = Date()
    do {
      let o = try await Opname.schrijfUit(URL(fileURLWithPath: a[1]), taal: Locale(identifier: a.count > 2 ? a[2] : "nl_NL"))
      print(String(format: "%@ (%@) in %.1f s\n", o.naam, Opname.tijd(o.duur), Date().timeIntervalSince(begin)))
      print(o.metTijden)
      // -samenvat: dezelfde vraag als de app, met de AI van Apple op deze Mac (de iPhone-simulator kan dat niet).
      if a.contains("-samenvat") {
        let s = LanguageModelSession(instructions: "Je bent Melo. Antwoord in het Nederlands, kort en concreet, met de kern eerst.")
        let antwoord = try await s.respond(to: Opname.standaardVraag + "\n\n" + Opname.voorModel(o, tekst: o.tekst, samengevat: false)).content
        print("\n--- Melo ---\n" + antwoord)
      }
    } catch {
      print("Fout: \(error) → \(Opname.melding(error))"); exit(1)
    }
  }
}
