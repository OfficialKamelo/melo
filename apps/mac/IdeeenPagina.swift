// De pagina Ideeën (28 nov 2026, Muse-functies stap 3). Per onderwerp rijen; tik: "Wat zit erin" met Doe maar en "…"
// (Meer zoals dit, Niet voor mij). Doe maar maakt een echte taak in Taken (TakenLijst.voegToe), kijkt of hij er staat, en
// zet dan in een nieuw gesprek de zin "Klaar. De eerste komt morgen om 8:00." met de taak als kaart (Bekijk taak).
import SwiftUI

extension Idee {
  /// De echte taak voor Taken (Taken.swift).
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

struct IdeeenPagina: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject private var v = IdeeVoorkeuren.gedeeld
  @ObservedObject private var taken = TakenLijst.gedeeld
  @State private var open: Idee?
  var body: some View {
    MusePagina(titel: L("Ideeën", "Ideas"), regel: L("Taken die Melo voor je kan doen. Kies er een.", "Tasks Melo can do for you. Pick one.")) {
      VStack(alignment: .leading, spacing: Ruimte.sectie) {
        ForEach(v.zichtbaar(), id: \.0) { o, lijst in
          VStack(alignment: .leading, spacing: 0) {
            MuseKop(titel: o.naam)
            ForEach(lijst) { i in
              MuseRij(titel: i.titel, regel: i.regel, tik: { open = i }) {
                if let id = v.taak(i.id), taken.taak(id) != nil {
                  Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(MeloKleur.tekst)
                    .accessibilityLabel(L("Staat in Taken", "In Tasks"))
                } else {
                  Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(MeloKleur.grijs)
                }
              }
            }
          }
        }
      }
    }
    .sheet(item: $open) { i in IdeeBlad(idee: i) { open = nil } }
  }
}

struct IdeeBlad: View {
  @EnvironmentObject var melo: Melo
  let idee: Idee
  let sluit: () -> Void
  @State private var bezig = false
  @State private var mislukt = false
  var body: some View {
    MuseBlad(titel: idee.titel, sluit: sluit) {
      Text(L("Wat zit erin", "What's in it")).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.tekst).padding(.bottom, Ruimte.bij)
      ForEach(Array(idee.onderdelen.enumerated()), id: \.offset) { _, o in MuseRij(titel: o.titel, regel: o.regel) }
      if mislukt {
        Text(L("Dat lukte niet. De taak staat niet in Taken.", "That didn't work. The task isn't in Tasks.")).font(.system(size: 13)).foregroundStyle(MeloKleur.rood).padding(.top, Ruimte.groep)
      }
      HStack(spacing: Ruimte.bij) {
        MuseKnop(titel: bezig ? L("Even…", "One moment…") : L("Doe maar", "Do it"), hoofd: true) { Task { await doe() } }.disabled(bezig)
        Menu {
          Button(L("Meer zoals dit", "More like this")) { IdeeVoorkeuren.gedeeld.meer(idee.id) }
          Button(L("Niet voor mij", "Not for me")) { IdeeVoorkeuren.gedeeld.nietVoorMij(idee.id); sluit() }
        } label: { Image(systemName: "ellipsis").font(.system(size: 13, weight: .semibold)).frame(width: 28, height: 28) }
          .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
          .accessibilityLabel(L("Meer", "More"))
      }
      .padding(.top, 32)
    }
  }

  /// Taak maken, nakijken, dan pas "Klaar." in het gesprek.
  func doe() async {
    bezig = true; defer { bezig = false }
    let t = idee.echteTaak
    await TakenLijst.gedeeld.voegToe(t)
    let echt = TakenLijst.gedeeld.taak(t.id)
    guard let zin = Ideeen.klaarZin(bestaat: echt != nil, eerste: echt?.volgende, nu: Date()),
          IdeeVoorkeuren.gedeeld.gedaan(idee.id, taak: t.id, bestaat: echt != nil) else { mislukt = true; return }
    sluit()
    melo.nieuw()
    if let c = melo.huidig {
      c.eigenTitel = idee.titel
      var m = Msg(me: false, text: zin); m.taakKaart = t.id
      c.msgs.append(m)
    }
  }
}

/// De taak als kaart onder de zin (28 nov): titel, wanneer, Bekijk taak.
struct MuseTaakKaart: View {
  @EnvironmentObject var melo: Melo
  @ObservedObject private var lijst = TakenLijst.gedeeld
  @Environment(\.openKlus) private var openKlus
  @Environment(\.openKlusID) private var openID
  let id: UUID
  var body: some View {
    if let t = lijst.taak(id) {
      HStack(spacing: Ruimte.groep) {
        VStack(alignment: .leading, spacing: Ruimte.tegen) {
          Text(t.titel).font(.system(size: 15, weight: .semibold)).foregroundStyle(MeloKleur.tekst)
          Text(Taken.wanneer(t)).font(.system(size: 13)).foregroundStyle(MeloKleur.grijs)
        }
        Spacer(minLength: Ruimte.groep)
        MuseKnop(titel: L("Bekijk taak", "View task")) { open() }
      }
      .padding(Ruimte.groep)
      .frame(maxWidth: 560, alignment: .leading)
      .background(MeloKleur.vlak, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(MeloKleur.tekst, lineWidth: openID == id ? 1 : 0))
      .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
      .onTapGesture { open() }
      .animation(Beweging.uit(0.25), value: openID == id)
    }
  }
  private func open() { if let o = openKlus { o(id) } else { lijst.toon = id; melo.keuze = .taken } }
}

// Eén chat met draadregels (30 nov, canvas Melo strakker, bord Mac · Chat): boven een antwoord dat een klus startte staat een
// kleine regel. Een klik op de regel of op de kaart opent die klus rechts naast de chat; de kaart die open staat krijgt een
// donkere rand van 1 pt. Zonder ChatView (bijv. in een los venster) valt de kaart terug op de pagina Taken.
private struct OpenKlusSleutel: EnvironmentKey { static let defaultValue: ((UUID) -> Void)? = nil }
private struct OpenKlusIDSleutel: EnvironmentKey { static let defaultValue: UUID? = nil }
extension EnvironmentValues {
  var openKlus: ((UUID) -> Void)? { get { self[OpenKlusSleutel.self] } set { self[OpenKlusSleutel.self] = newValue } }
  var openKlusID: UUID? { get { self[OpenKlusIDSleutel.self] } set { self[OpenKlusIDSleutel.self] = newValue } }
}

struct KlusDraadRegel: View {
  @ObservedObject private var lijst = TakenLijst.gedeeld
  @Environment(\.openKlus) private var openKlus
  @Environment(\.openKlusID) private var openID
  @State private var boven = false
  let id: UUID
  var body: some View {
    if let t = lijst.taak(id), let open = openKlus {
      Button { open(id) } label: {
        HStack(spacing: 4) {
          Image(systemName: "arrow.turn.down.right").font(.system(size: 11, weight: .semibold))
          Text(L("Klus: ", "Task: ") + t.titel).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
          Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).opacity(boven || openID == id ? 1 : 0)
        }
        .foregroundStyle(openID == id || boven ? MeloKleur.tekst : MeloKleur.grijs)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .onHover { boven = $0 }
      .animation(Beweging.snel, value: boven)
      .accessibilityLabel(L("Open klus \(t.titel)", "Open task \(t.titel)"))
    }
  }
}

/// De klus rechts naast de chat. Wisselt met een crossfade van 0,25 s en 6 pt omhoog (zonder omhoog bij Minder beweging).
struct KlusPaneel: View {
  @ObservedObject private var lijst = TakenLijst.gedeeld
  let id: UUID
  let dicht: () -> Void
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Spacer()
        Button(action: dicht) {
          Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(MeloKleur.grijs)
            .frame(width: 32, height: 32).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(L("Sluit klus", "Close task"))
      }
      .padding(.horizontal, 8).padding(.top, 8)
      if lijst.taak(id) != nil {
        TaakDetail(lijst: lijst, id: id, terugKnop: false, terug: dicht)
          .padding(.horizontal, 24)
          .id(id)
          .transition(Beweging.komt(.asymmetric(insertion: .opacity.combined(with: .offset(y: Beweging.rustig ? 0 : 6)), removal: .opacity)))
      } else {
        Spacer()
      }
    }
    .frame(width: 400)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(MeloKleur.vlak.opacity(0.5))
    .overlay(alignment: .leading) { Rectangle().fill(Color.black.opacity(0.08)).frame(width: 1) }
    .animation(Beweging.uit(0.25), value: id)
  }
}
