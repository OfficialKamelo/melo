// Wat je van zoeken ziet (Zoeken.swift): de kaart met de zoekterm, de bronnen onder het antwoord, de schakelaar.
import SwiftUI

/// De kaart boven het invoerveld: wat Melo wil zoeken, aan te passen, en pas weg na "Zoek".
struct ZoekKaart: View {
  @ObservedObject var zoeker: Zoeker
  @State private var term = ""

  var body: some View {
    if let v = zoeker.voorstel {
      VStack(alignment: .leading, spacing: 10) {
        Label(L("Melo wil zoeken", "Melo wants to search"), systemImage: "globe").font(.system(size: 13, weight: .semibold))
        TextField("", text: $term).textFieldStyle(.roundedBorder).font(.system(size: 14))
          .onSubmit { if !Zoeken.kort(term).isEmpty { zoeker.antwoord(term) } }
        let nogErin = v.overJou.filter { w in term.lowercased().contains(w.lowercased()) }
        if !nogErin.isEmpty {
          HStack(spacing: 6) {
            Image(systemName: "person.crop.circle.badge.exclamationmark").foregroundStyle(.orange)
            Text(L("Uit Over jou: ", "From About you: ") + nogErin.joined(separator: ", ")).font(.system(size: 12))
            Spacer(minLength: 4)
            Button(L("Haal weg", "Remove")) { for w in nogErin { term = Zoeken.zonder(w, in: term) } }.font(.system(size: 12, weight: .semibold))
          }
        }
        HStack {
          Text(L("Alleen deze zoekterm gaat naar \(Zoeken.motorKort). Je gesprek en Over jou niet.", "Only this query goes to \(Zoeken.motorKort). Not your chat or About you."))
            .font(.system(size: 11)).foregroundStyle(.secondary)
          Spacer(minLength: 8)
          Button(L("Niet zoeken", "Don’t search")) { zoeker.antwoord(nil) }.keyboardShortcut(.cancelAction)
          Button(L("Zoek", "Search")) { zoeker.antwoord(term) }.keyboardShortcut(.defaultAction).disabled(Zoeken.kort(term).isEmpty)
        }
        .controlSize(.regular)
      }
      .padding(14)
      .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
      .frame(maxWidth: 720).padding(.horizontal, 20).padding(.bottom, 8)
      .transition(Beweging.kaart)
      .onAppear { term = v.term }
      .onChange(of: v.term) { _, t in term = t }
    } else if zoeker.zoekt {
      Label(L("Melo zoekt…", "Melo is searching…"), systemImage: "globe")
        .font(.system(size: 12)).foregroundStyle(.secondary).padding(.bottom, 8)
    }
  }
}

/// Onder een antwoord waarvoor gezocht is: de zoekterm en de bronnen (klikken opent de browser).
struct GezochtRegel: View {
  let g: Gezocht
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Label(L("Gezocht: ", "Searched: ") + g.term, systemImage: "globe").font(.system(size: 12)).foregroundStyle(.secondary)
      ForEach(g.resultaten, id: \.self) { r in
        if let u = URL(string: r.adres) {
          Link(r.titel, destination: u).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.meloBlauw)
        }
      }
    }
  }
}

/// De schakelaar in Instellingen, met één keer uitleg voordat hij aan gaat.
struct ZoekSchakelaar: View {
  @AppStorage(Zoeken.instelling) private var aan = false
  @State private var vraag = false
  var body: some View {
    Toggle(isOn: Binding(get: { aan }, set: { nieuw in if nieuw { vraag = true } else { aan = false } })) {
      Text(L("Zoeken op het web", "Search the web"))
      Text(L("Melo vraagt het elke keer eerst. Alleen de zoekterm gaat naar \(Zoeken.motorKort).", "Melo asks you first every time. Only the query goes to \(Zoeken.motorKort).")).font(.system(size: 13)).foregroundStyle(.secondary)
    }
    .help(L("Melo vraagt het elke keer eerst. Alleen de zoekterm gaat naar \(Zoeken.motorKort).", "Melo asks you first every time. Only the query goes to \(Zoeken.motorKort)."))
    .toggleStyle(RijSchakel())
    .zoekToestemming($vraag) { aan = true }
  }
}

extension View {
  /// Eén keer uitleg voordat zoeken aan gaat (ZoekSchakelaar, en de knop Zoeken in de invoer, Startscherm.swift).
  func zoekToestemming(_ vraag: Binding<Bool>, aan: @escaping () -> Void) -> some View {
    alert(L("Zoeken op het web aanzetten?", "Turn on web search?"), isPresented: vraag) {
      Button(L("Niet nu", "Not now"), role: .cancel) {}
      Button(L("Zet aan", "Turn on"), action: aan)
    } message: {
      Text(L("Melo vraagt het elke keer eerst, met de zoekterm erbij. Alleen die zoekterm gaat naar \(Zoeken.motor); je gesprek en Over jou nooit. ",
             "Melo asks you first every time, showing the query. Only that query goes to \(Zoeken.motor); never your chat or About you. ")
           + Zoeken.ipZin + L(" Uitzetten kan altijd.", " You can turn this off anytime."))
    }
  }
}
