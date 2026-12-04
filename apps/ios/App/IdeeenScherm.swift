// Ideeën op de iPhone (28 nov 2026, Muse-functies stap 3, regels in Gedeeld/Ideeen.swift, gelijk aan de Mac). Per onderwerp
// een rij; tik: Wat zit erin, Doe maar en ··· (Meer zoals dit, Niet voor mij). Doe maar maakt de taak in Taken, kijkt of hij er
// echt staat en zegt pas dan "Klaar. De eerste komt morgen om 8:00." met Bekijk taak. (Op de Mac komt die zin in een gesprek.)
import SwiftUI

extension Idee {
  var echteTaak: Taak {
    let i = taak
    var t = Taak(doel: "", titel: i.titel, soort: TaakSoort(rawValue: i.soort.rawValue) ?? .vraag,
                 herhaling: Herhaling(rawValue: i.herhaal.rawValue) ?? .dagelijks, uur: i.uur, minuut: i.minuut, weekdag: i.weekdag)
    t.vraag = i.vraag; t.vanaf = i.vanaf; t.dagen = i.dagen; t.aantal = i.aantal; t.minuten = i.minuten; t.activiteit = i.activiteit
    t.doel = i.vraag.isEmpty ? i.titel + " · " + Taken.wanneer(t) : i.vraag
    t.keuze = "idee:" + id
    t.volgende = Taken.volgende(t, na: Date())
    return t
  }
}

struct IdeeenScherm: View {
  @ObservedObject private var v = IdeeVoorkeuren.gedeeld
  @ObservedObject private var taken = TakenLijst.gedeeld
  @State private var open: Idee?
  var body: some View {
    List {
      ForEach(v.zichtbaar(), id: \.0) { o, lijst in
        Section(o.naam) {
          ForEach(lijst) { i in
            Button { open = i } label: {
              HStack {
                VStack(alignment: .leading, spacing: 4) {
                  Text(i.titel).font(.system(size: meeschalend(15))).foregroundStyle(MeloKleur.tekst)
                  Text(i.regel).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
                }
                Spacer()
                if let id = v.taak(i.id), taken.taak(id) != nil {
                  Image(systemName: "checkmark").foregroundStyle(MeloKleur.tekst).accessibilityLabel(L("Staat in Taken", "In Tasks", "In Aufgaben"))
                }
              }
            }
          }
        }
      }
    }
    .listStyle(.insetGrouped)
    .sheet(item: $open) { i in MuseIdeeBlad(idee: i) { open = nil } }
  }
}

struct MuseIdeeBlad: View {   // niet IdeeBlad: die naam heeft MeloStelt.swift al
  let idee: Idee
  let sluit: () -> Void
  @State private var bezig = false
  @State private var klaar: (zin: String, taak: UUID)?
  @State private var mislukt = false
  var body: some View {
    NavigationStack {
      List {
        Section(L("Wat zit erin", "What's in it", "Was drin ist")) {
          ForEach(Array(idee.onderdelen.enumerated()), id: \.offset) { _, o in
            VStack(alignment: .leading, spacing: 4) {
              Text(o.titel).font(.system(size: meeschalend(15)))
              Text(o.regel).font(.system(size: meeschalend(13))).foregroundStyle(MeloKleur.grijs)
            }
          }
        }
        Section {
          if let k = klaar {
            Text(k.zin).font(.system(size: meeschalend(15), weight: .semibold))
            Button(L("Bekijk taak", "View task", "Aufgabe ansehen")) { TakenLijst.gedeeld.toon = k.taak; sluit() }
          } else {
            Button(bezig ? L("Even…", "One moment…", "Moment…") : L("Doe maar", "Do it", "Mach das")) { Task { await doe() } }
              .fontWeight(.semibold).disabled(bezig)
            if mislukt { Text(L("Dat lukte niet. De taak staat niet in Taken.", "That didn't work.", "Das hat nicht geklappt.")).foregroundStyle(MeloKleur.rood) }
          }
        }
      }
      .navigationTitle(idee.titel).navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button(L("Klaar", "Done", "Fertig"), action: sluit) }
        ToolbarItem(placement: .primaryAction) {
          Menu {
            Button(L("Meer zoals dit", "More like this", "Mehr davon")) { IdeeVoorkeuren.gedeeld.meer(idee.id) }
            Button(L("Niet voor mij", "Not for me", "Nichts für mich")) { IdeeVoorkeuren.gedeeld.nietVoorMij(idee.id); sluit() }
          } label: { Image(systemName: "ellipsis.circle") }
          .accessibilityLabel(L("Meer", "More", "Mehr"))
        }
      }
    }
  }
  func doe() async {
    bezig = true; defer { bezig = false }
    let t = idee.echteTaak
    await TakenLijst.gedeeld.voegToe(t)
    let echt = TakenLijst.gedeeld.taak(t.id)
    guard let zin = Ideeen.klaarZin(bestaat: echt != nil, eerste: echt?.volgende, nu: Date()),
          IdeeVoorkeuren.gedeeld.gedaan(idee.id, taak: t.id, bestaat: echt != nil) else { mislukt = true; return }
    withAnimation(Beweging.groei) { klaar = (zin, t.id) }
  }
}
