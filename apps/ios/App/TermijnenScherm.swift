// Termijnen (18 nov 2026, dagfuncties): tot wanneer je iets terug kunt sturen en tot wanneer de garantie loopt, uit je mail
// (Gedeeld/TermijnVondsten.swift, via MailVondsten). Bovenaan één grote kaart voor wat binnen 7 dagen afloopt, daaronder
// "Later" met datum-tegels. Plus = zet in je agenda (MailVondstenKaart, met Zet terug). Alles alleen op deze iPhone.
// Ook de bouwstenen voor de rustige rijen van Je ochtend: DatumTegel, OchtendKnop en DagRij (mockups 18 nov: groepskop 13 pt
// grijs, vlak hoek 16, rijen minstens 60 pt, titel 16 semibold met één grijze regel, tegel 40×44, één rond knopje van 44 pt).
import SwiftUI

/// Maand en dag op een tegeltje van 40×44, zoals een kalenderblaadje. Zonder dag: een herhaal-icoon (een abonnement).
struct DatumTegel: View {
  let dag: Date?
  var body: some View {
    VStack(spacing: 0) {
      if let dag {
        Text(dag.formatted(.dateTime.month(.abbreviated)).uppercased())
          .font(.system(size: meeschalend(11, tot: 1.2), weight: .semibold)).foregroundStyle(.secondary)
        Text(dag.formatted(.dateTime.day()))
          .font(.system(size: meeschalend(17, tot: 1.2), weight: .semibold)).monospacedDigit()
      } else {
        Image(systemName: "repeat").font(.system(size: 15, weight: .semibold)).foregroundStyle(.secondary)
      }
    }
    .frame(width: 40, height: 44)
    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(.systemBackground)))
    .accessibilityHidden(true)
  }
}

/// Eén rond knopje van 44 pt: plus (zet in agenda), rondje (klaar).
struct OchtendKnop: View {
  let icoon: String
  let label: String
  let actie: () -> Void
  var body: some View {
    Button(action: actie) {
      Image(systemName: icoon).font(.system(size: 17, weight: .semibold)).foregroundStyle(.primary)
        .frame(width: 44, height: 44).background(Circle().fill(Color(.systemBackground)))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
  }
}

/// Een rij: tegel (als er een dag is), titel met één grijze regel, en rechts één knopje.
struct DagRij<Knop: View>: View {
  let dag: Date?
  var tegel = true
  let titel: String
  let regel: String
  @ViewBuilder let knop: () -> Knop
  var body: some View {
    HStack(spacing: Ruimte.groep) {
      if tegel { DatumTegel(dag: dag) }
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(titel).font(.system(size: meeschalend(16), weight: .semibold)).lineLimit(2)
        if !regel.isEmpty { Text(regel).font(.system(size: meeschalend(14))).foregroundStyle(.secondary).lineLimit(1) }
      }
      Spacer(minLength: 0)
      knop()
    }
    .frame(minHeight: 60)
    .accessibilityElement(children: .combine)
  }
}

/// Retour en garantie uit je mail, wat nog openstaat (VondstenBewaar).
struct TermijnenScherm: View {
  @State private var lijst: [MailVondst] = []
  @State private var kaart: [MailVondst]?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Ruimte.sectie) {
        let nu = Date()
        let binnenkort = lijst.first { ($0.dag ?? .distantFuture) < nu.addingTimeInterval(8 * 86400) }
        if let b = binnenkort { groot(b, nu: nu) }
        let later = lijst.filter { $0.sleutel != binnenkort?.sleutel }
        if !later.isEmpty {
          VStack(alignment: .leading, spacing: Ruimte.bij) {
            Text(L("Later", "Later", "Später")).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
              .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: Ruimte.bij) {
              ForEach(later, id: \.sleutel) { v in
                DagRij(dag: v.dag, titel: v.titel, regel: v.regel) {
                  OchtendKnop(icoon: "plus", label: L("Zet in agenda", "Add to calendar", "In Kalender eintragen")) { kaart = [v] }
                }
              }
            }
            .padding(Ruimte.groep)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemBackground)))
          }
        }
        if lijst.isEmpty {
          Text(L("Geen termijnen. Melo zet hier tot wanneer je iets kunt terugsturen en tot wanneer de garantie loopt, uit je mail.",
                 "No deadlines. Melo shows here until when you can return something and until when the warranty runs, from your mail.",
                 "Keine Fristen. Melo zeigt hier, bis wann du etwas zurückschicken kannst und bis wann die Garantie läuft, aus deiner Mail."))
            .font(.body).foregroundStyle(.secondary)
        }
      }
      .padding(Ruimte.groep)
    }
    .navigationTitle(L("Termijnen", "Deadlines", "Fristen"))
    .onAppear { laad() }
    .sheet(isPresented: Binding(get: { kaart != nil }, set: { if !$0 { kaart = nil } })) {
      if let k = kaart {
        ScrollView {
          MailVondstenKaart(vondsten: k, afgehandeld: { VondstenBewaar.gedeeld.haalWeg($0); laad() }, klaar: { kaart = nil })
            .padding(Ruimte.groep)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
      }
    }
    .accessibilityIdentifier("termijnen")
  }

  private func laad() {
    let nu = Date()
    lijst = VondstenBewaar.gedeeld.lees()
      .filter { v in
        switch v { case .retour, .garantie: return v.openstaand(nu: nu); default: return false }
      }
      .sorted { ($0.dag ?? .distantFuture) < ($1.dag ?? .distantFuture) }
  }

  /// De grote kaart: wat het eerst afloopt, met hoeveel dagen nog.
  private func groot(_ v: MailVondst, nu: Date) -> some View {
    let dagen = v.dag.map { max(0, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: nu), to: $0).day ?? 0) } ?? 0
    return VStack(alignment: .leading, spacing: Ruimte.groep) {
      VStack(alignment: .leading, spacing: Ruimte.tegen) {
        Text(v.titel).font(.system(size: meeschalend(16), weight: .semibold))
        Text(dagen == 0 ? L("Vandaag de laatste dag", "Last day today", "Heute letzter Tag")
                        : dagen == 1 ? L("Nog 1 dag", "1 day left", "Noch 1 Tag") : L("Nog \(dagen) dagen", "\(dagen) days left", "Noch \(dagen) Tage"))
          .font(.system(size: meeschalend(28), weight: .bold))
        if !v.regel.isEmpty { Text(v.regel).font(.system(size: meeschalend(14))).foregroundStyle(.secondary) }
      }
      Button { kaart = [v] } label: {
        Text(L("Zet in agenda", "Add to calendar", "In Kalender eintragen")).fontWeight(.semibold)
          .foregroundStyle(Color(.systemBackground)).frame(maxWidth: .infinity, minHeight: 44).background(Capsule().fill(Color.primary))
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("termijnZetErin")
    }
    .padding(Ruimte.groep)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemBackground)))
  }
}
