// Toets voor Gedeeld/AgendaKiezer.swift: in welke agenda een nieuwe afspraak komt (sh toets-agendakiezer.sh).
// De agenda's van de maker (5 nov): Gmail voorbeeldagenda@gmail.com, iCloud Privé, Werk, School, Sport, Sociaal (standaard).
import Foundation


let gmail = AgendaKiezer.Agenda(id: "g", naam: "voorbeeldagenda@gmail.com", bron: "Gmail")
let prive = AgendaKiezer.Agenda(id: "p", naam: "Privé", bron: "iCloud")
let werk = AgendaKiezer.Agenda(id: "w", naam: "Werk", bron: "iCloud")
let school = AgendaKiezer.Agenda(id: "s", naam: "School", bron: "iCloud")
let sport = AgendaKiezer.Agenda(id: "sp", naam: "Sport", bron: "iCloud")
let sociaal = AgendaKiezer.Agenda(id: "so", naam: "Sociaal", bron: "iCloud", standaard: true)
let robin = [gmail, prive, werk, school, sport, sociaal]

var goed = 0, fout = 0
func check(_ titel: String, _ verwacht: String?, plek: String = "", agendas: [AgendaKiezer.Agenda] = robin,
           eerder: [AgendaKiezer.Eerder] = [], gekozen: [String: String] = [:], _ naam: String = "") {
  let k = AgendaKiezer.kies(titel: titel, plek: plek, agendas: agendas, eerder: eerder, gekozen: gekozen)
  let uit = k?.agenda.naam
  if uit == verwacht { goed += 1; print("✓ \(naam.isEmpty ? titel : naam) → \(uit ?? "standaard")\(k.map { " (\($0.reden.rawValue))" } ?? "")") }
  else { fout += 1; print("✗ \(naam.isEmpty ? titel : naam) → \(uit ?? "standaard"), verwacht \(verwacht ?? "standaard")") }
}

print("Soort uit de woordenlijst")
check("Kapper", "Privé")
check("Tandarts", "Privé")
check("Tandartsafspraak", "Privé")
check("Huisarts", "Privé")
check("Fysio", "Privé")
check("Friseur", "Privé")
check("Haircut", "Privé")
check("Etentje met Sanne", "Sociaal")
check("Borrel", "Sociaal")
check("Verjaardag Tim", "Sociaal")
check("Bioscoop", "Sociaal")
check("Uit eten", "Sociaal")
check("Dinner with Priya", "Sociaal")
check("Vergadering", "Werk")
check("Teamoverleg", "Werk")
check("Meeting met klant", "Werk")
check("Lunch met klant", "Werk", "gelijkspel: werk gaat voor")
check("Call with investor", "Werk")
check("Besprechung", "Werk")
check("Sollicitatiegesprek", "Werk")
check("Training", "Sport")
check("Voetbaltraining", "Sport")
check("Padel", "Sport")
check("Hardlopen", "Sport")
check("Sportschool", "Sport")
check("Yoga", "Sport")
check("Tentamen statistiek", "School")
check("Hoorcollege", "School")
check("Huiswerk wiskunde", "School")
check("Werkgroep", "School")
check("Garage APK", "Privé")
check("Boodschappen", "Privé")
check("Oma bezoeken", "Sociaal", "familie zonder Familie-agenda: Sociaal")
check("Dierenarts", "Privé")

print("Onzeker: de standaard")
check("Bel Anna", nil)
check("Tim", nil)
check("Zxqv", nil)
check("", nil)

print("Een agenda met dezelfde naam")
let metGezin = robin + [AgendaKiezer.Agenda(id: "f", naam: "Gezin", bron: "iCloud")]
check("Oma bezoeken", "Gezin", agendas: metGezin, "familie met Gezin-agenda")
let metPadel = robin + [AgendaKiezer.Agenda(id: "pd", naam: "Padel", bron: "iCloud")]
check("Padel met Joost", "Padel", agendas: metPadel, "eigen agenda Padel gaat voor Sport")
check("Werk", "Werk")

print("Andere namen en talen")
let engels = [AgendaKiezer.Agenda(id: "h", naam: "Home", bron: "iCloud", standaard: true), AgendaKiezer.Agenda(id: "wk", naam: "Work", bron: "iCloud"),
              AgendaKiezer.Agenda(id: "fa", naam: "Family", bron: "iCloud")]
check("Dentist", "Home", agendas: engels)
check("Team meeting", "Work", agendas: engels)
check("Dinner with mum", "Family", agendas: engels)
check("Football", "Home", agendas: engels, "sport zonder Sport-agenda: Home")
check("Exam", nil, agendas: engels, "school zonder School-agenda: standaard")
check("Kapper", nil, agendas: [prive], "één agenda: niets te kiezen")
let tweeWerk = [AgendaKiezer.Agenda(id: "w1", naam: "Werk", bron: "Google"), AgendaKiezer.Agenda(id: "w2", naam: "Werk", bron: "iCloud", standaard: true), prive]
check("Vergadering", "Werk", agendas: tweeWerk, "twee keer Werk: de standaard")

print("Wat je eerder deed")
let eerderPadel = [AgendaKiezer.Eerder(titel: "Padel", agenda: "so"), AgendaKiezer.Eerder(titel: "Padel met Joost", agenda: "so"), AgendaKiezer.Eerder(titel: "Padel", agenda: "so")]
check("Padel", "Sociaal", eerder: eerderPadel, "padel staat altijd in Sociaal")
check("Kapper", "Privé", eerder: [AgendaKiezer.Eerder(titel: "Kapper", agenda: "so")], "één Kapper in Sociaal is toeval")
check("Kapper", "Werk", eerder: [AgendaKiezer.Eerder(titel: "Kapper", agenda: "w"), AgendaKiezer.Eerder(titel: "Kapper Jan", agenda: "w")], "twee keer Kapper in Werk")
check("Kapper", "Privé", eerder: [AgendaKiezer.Eerder(titel: "Kapper", agenda: "w"), AgendaKiezer.Eerder(titel: "Kapper", agenda: "w"),
                                  AgendaKiezer.Eerder(titel: "Kapper", agenda: "so"), AgendaKiezer.Eerder(titel: "Kapper", agenda: "so")], "verdeeld: de woordenlijst")
check("Bel Anna", "Werk", eerder: [AgendaKiezer.Eerder(titel: "Bel Anna", agenda: "w"), AgendaKiezer.Eerder(titel: "Anna 1:1", agenda: "w")], "Anna staat in Werk")
check("Kapper", "Privé", eerder: [AgendaKiezer.Eerder(titel: "Kapper", agenda: "x"), AgendaKiezer.Eerder(titel: "Kapper", agenda: "x")], "agenda die weg is telt niet")

print("Jouw keuze op de kaart")
check("Kapper", "Sociaal", gekozen: ["kapper": "so"], "Kapper bewust naar Sociaal")
check("Kapper Jan", "Sociaal", gekozen: ["kapper": "so"])
check("Kapper", "Privé", gekozen: ["kapper": "weg"], "keuze voor een agenda die weg is")

print("Plek")
check("Afspraak", "Sport", plek: "Sportschool", "alleen de plek zegt iets")

print("\n\(goed) goed, \(fout) fout")
exit(fout == 0 ? 0 : 1)
