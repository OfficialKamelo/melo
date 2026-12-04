// In Over jou: overnemen wat ChatGPT, Claude of Gemini al over je weet (Overnemen.swift doet het lezen). Sinds 3 nov een
// eigen pagina achter één rij in Over jou. Je gaat tussendoor naar je andere AI, dan gaat Over jou op slot (OverJou.swift);
// na Face ID kom je hier terug.
// Wat je al deed (vraag gekopieerd, antwoord geplakt) staat in `Overname.gedeeld`, alleen in het geheugen van de app, zodat
// het er na Face ID nog staat.
import SwiftUI
import UIKit

@MainActor final class Overname: ObservableObject {
  static let gedeeld = Overname()
  @Published var gekopieerd = false
  @Published var antwoord = ""
  /// Wat er gebeurde na "Zet in Over jou" (of wat er mis was).
  @Published var uitslag: String?
}

struct OvernemenScherm: View {
  @ObservedObject var staat = Overname.gedeeld
  @ObservedObject var geheugen = Geheugen.gedeeld
  @FocusState private var plakt: Bool

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        OverJouKop(titel: L("Van je andere AI", "From your other AI", "Von deiner anderen KI"), regel: "ChatGPT, Claude, Gemini")

        stap(1, L("Kopieer de vraag en plak hem in je andere AI", "Copy the question and paste it into your other AI", "Kopiere die Frage und füge sie in deine andere KI ein"))
          .padding(.top, 28)
        Button {
          UIPasteboard.general.string = Overnemen.vraag(taal: MeloTaal.nu.rawValue)
          withAnimation(Beweging.snel) { staat.gekopieerd = true }
        } label: {
          Label(staat.gekopieerd ? L("Gekopieerd", "Copied", "Kopiert") : L("Kopieer de vraag", "Copy the question", "Frage kopieren"),
                systemImage: staat.gekopieerd ? "checkmark" : "doc.on.doc")
        }
        .buttonStyle(RandKnop()).padding(.top, 12).padding(.leading, 26)
        .accessibilityIdentifier("kopieerVraag")

        stap(2, L("Kopieer het antwoord en plak het hier", "Copy the answer and paste it here", "Kopiere die Antwort und füge sie hier ein"))
          .padding(.top, 28)
        TextField("", text: $staat.antwoord, prompt: Text(L("Plak hier het antwoord", "Paste the answer here", "Antwort hier einfügen")), axis: .vertical)
          .lineLimit(5...12).focused($plakt)
          .modifier(GrijsVeld()).padding(.top, 12)
          .accessibilityIdentifier("antwoord")

        Button { neemOver() } label: { Text(L("Zet in Over jou", "Add to About you", "Zu Über dich hinzufügen")).modifier(ZwarteKnop(breed: true, aan: !leeg)) }
          .buttonStyle(.plain).padding(.top, 16)
          .disabled(leeg)
          .accessibilityIdentifier("zetInOverJou")

        if let u = staat.uitslag {
          Text(u).font(.system(size: meeschalend(15), weight: .medium)).padding(.top, 14).fixedSize(horizontal: false, vertical: true)
        }
        Text(L("Jij kopieert en plakt; Melo praat met niemand. Wat je andere AI over je weet, blijft daar ook staan: wis het daar zelf als je dat wilt.",
               "You copy and paste; Melo talks to no one. What your other AI knows about you stays there too: erase it there yourself if you want.",
               "Du kopierst und fügst ein; Melo spricht mit niemandem. Was deine andere KI über dich weiß, bleibt dort auch: Lösche es dort selbst, wenn du willst."))
          .font(.system(size: meeschalend(15))).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          .padding(.top, 24)
      }
      .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 40)
    }
    .scrollIndicators(.never)
    .scrollDismissesKeyboard(.interactively)
    .navigationBarTitleDisplayMode(.inline)
  }

  private var leeg: Bool { staat.antwoord.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

  /// "1  Kopieer de vraag…": het nummer grijs, de zin zwart. Geen rondjes.
  private func stap(_ n: Int, _ tekst: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text("\(n)").font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.secondary).frame(width: 14, alignment: .leading)
      Text(tekst).font(.system(size: meeschalend(16))).fixedSize(horizontal: false, vertical: true)
    }
  }

  private func neemOver() {
    plakt = false
    let tekst = staat.antwoord
    if Overnemen.isVraag(tekst) {
      staat.uitslag = L("Dit is de vraag zelf. Plak hem in je andere AI en kopieer wat die antwoordt.",
                        "This is the question itself. Paste it into your other AI and copy what it answers.",
                        "Das ist die Frage selbst. Füge sie in deine andere KI ein und kopiere, was sie antwortet.")
      return
    }
    let r = Overnemen.lees(tekst, maxFeit: Geheugen.maxFeit)
    guard !r.feiten.isEmpty || r.naam != nil else {
      staat.uitslag = L("Melo vond hier geen feiten in. Plak het hele antwoord van je andere AI.",
                        "Melo found no facts in this. Paste the whole answer from your other AI.",
                        "Melo hat darin keine Fakten gefunden. Füge die ganze Antwort deiner anderen KI ein.")
      return
    }
    let n = geheugen.neemOver(naam: r.naam, feiten: r.feiten)
    staat.uitslag = n == 0
      ? L("Dit wist Melo al.", "Melo already knew this.", "Das wusste Melo schon.")
      : n == 1 ? L("1 ding over je erbij. Je ziet het bij Wat Melo onthoudt.", "1 thing about you added. You’ll find it under What Melo remembers.", "1 Sache über dich hinzugefügt. Du findest sie unter Was Melo sich merkt.")
      : L("\(n) dingen over je erbij. Je ziet ze bij Wat Melo onthoudt.", "\(n) things about you added. You’ll find them under What Melo remembers.", "\(n) Dinge über dich hinzugefügt. Du findest sie unter Was Melo sich merkt.")
    staat.antwoord = ""; staat.gekopieerd = false
  }
}
