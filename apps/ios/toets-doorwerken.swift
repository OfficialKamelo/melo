// Toetst Gedeeld/DoorwerkenRegels.swift: wanneer Melo op de achtergrond doorwerkt, met welke middelen, en de voortgang.
// Draai: sh toets-doorwerken.sh
import Foundation

@main struct ToetsDoorwerken {
  static func main() {
    var goed = 0, fout = 0
    func zie(_ naam: String, _ ok: Bool) { if ok { goed += 1; print("✓ \(naam)") } else { fout += 1; print("✗ \(naam)") } }
    typealias R = DoorwerkenRegels
    let id = UUID(uuidString: "12345678-ABCD-4000-8000-000000000000")!
    zie("identifier onder het voorvoegsel", R.identifier(.document, id: id) == "eu.kamelo.melo.doorwerken.document12345678ABCD")
    zie("identifier: één deel na het voorvoegsel", R.past(R.identifier(.document, id: UUID())) && R.past(R.identifier(.antwoord, id: UUID())))
    zie("wildcard zelf is geen klusnaam", !R.past(R.voorvoegsel + ".*") && !R.past(R.voorvoegsel + ".a.b") && !R.past(R.voorvoegsel + "."))
    zie("nooit uit zichzelf", !R.magDoorwerken(soort: .document, doorGebruiker: false))
    zie("document: ja", R.magDoorwerken(soort: .document, doorGebruiker: true))
    zie("gewone vraag: nee", !R.magDoorwerken(soort: .antwoord, doorGebruiker: true))
    zie("moeilijke vraag: ja", R.magDoorwerken(soort: .antwoord, doorGebruiker: true, moeilijk: true))
    zie("het model ophalen na jouw tik: ja, nooit uit zichzelf", R.magDoorwerken(soort: .ophalen, doorGebruiker: true) && !R.magDoorwerken(soort: .ophalen, doorGebruiker: false))
    zie("ophalen: promille, nooit 100 % voor klaar", R.voortgang(tekens: 400, verwacht: R.verwacht(.ophalen), klaar: false).gedaan == 400 && R.voortgang(tekens: 1000, verwacht: R.verwacht(.ophalen), klaar: false).gedaan == 950)
    zie("ophalen: geen GPU nodig", R.middelen(gebruiktGPU: false, gpuOpToestel: true, gpuRecht: true) == .gewoon && R.past(R.identifier(.ophalen, id: UUID())))
    zie("Apple-model: gewoon", R.middelen(gebruiktGPU: false, gpuOpToestel: false, gpuRecht: false) == .gewoon)
    zie("eigen model met GPU en recht: gpu", R.middelen(gebruiktGPU: true, gpuOpToestel: true, gpuRecht: true) == .gpu)
    zie("eigen model zonder recht: niet", R.middelen(gebruiktGPU: true, gpuOpToestel: true, gpuRecht: false) == .niet)
    zie("eigen model, toestel zonder achtergrond-GPU: niet", R.middelen(gebruiktGPU: true, gpuOpToestel: false, gpuRecht: true) == .niet)
    zie("voortgang nooit 100 % voor klaar", R.voortgang(tekens: 5000, verwacht: 1000, klaar: false).gedaan < 1000)
    zie("klaar = 100 %", R.voortgang(tekens: 10, verwacht: 1000, klaar: true) == (1000, 1000))
    zie("halverwege ~50 %", R.voortgang(tekens: 500, verwacht: 1000, klaar: false).gedaan == 500)
    zie("geen verwachting: 0", R.voortgang(tekens: 10, verwacht: 0, klaar: false).gedaan == 0)
    print("\n\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
