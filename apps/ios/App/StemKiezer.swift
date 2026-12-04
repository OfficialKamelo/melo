// Instellingen › Stem (9 nov 2026; "ik zie die stem niet in settings hoor.."). De stemmen die op deze iPhone staan voor
// de taal van Melo, de beste eerst, met Premium of Verbeterd erbij en een knop om ze te horen. Bovenaan "Automatisch": dan
// kiest Melo zelf de beste (Stem.kies). Je keuze geldt voor voorlezen en het gesprek. Melo kan geen stem ophalen; dat doet
// iOS, dus onder de lijst staat waar dat kan als er nog geen goede stem is.
// Sinds 10 nov ook de natuurlijke stem (Supertonic, Gedeeld/Supertonic.swift), na een vraag of je het model wilt ophalen.
// 11 nov ("gebruik die beter stemmen als standaard"): Automatisch bovenaan met de stem die het nu is, dan de stemmen
// van Apple in Premium of Verbeterd, dan Supertonic, dan de compacte stemmen; de volgorde staat in Stem.bron. Het ophalen
// van Supertonic staat eronder, niet meer als grote knop.
import SwiftUI
import AVFoundation

struct StemKiezer: View {
  @State private var stemmen: [AVSpeechSynthesisVoice] = []
  @State private var keuze: String?
  @State private var speelt: String?
  @State private var proef = StemProef()
  @State private var natuurlijk: String? = Spreekstem.keuze
  @State private var vraagDownload = false
  @State private var vraagWis = false
  @ObservedObject private var download = SupertonicDownload.gedeeld
  private let taal = Spraak.taal.identifier
  private var automatisch: Bool { (natuurlijk == nil || natuurlijk == "uit") && keuze == nil }
  private var goede: [AVSpeechSynthesisVoice] { stemmen.filter { $0.quality != .default } }
  private var compacte: [AVSpeechSynthesisVoice] { stemmen.filter { $0.quality == .default } }
  /// Wat Automatisch nu kiest: Supertonic of de beste stem van Apple.
  private var automatischSupertonic: Bool {
    Stem.bron(keuze: nil, besteApple: stemmen.first?.quality.rawValue, model: download.stand == .klaar,
              taalKan: SupertonicModel.talen.contains(String(taal.prefix(2)))) != .apple
  }
  private var automatischNaam: String? {
    if automatischSupertonic { return Spreekstem.naam("M5") }
    guard let v = stemmen.first else { return nil }
    return v.name + (Stem.soortNaam(v).map { " (\($0.lowercased()))" } ?? "")
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        InstGroep(kop: L("Stem van Melo", "Melo’s voice", "Melos Stimme")) {
          VStack(spacing: 0) {
            automatischRij
            ForEach(goede, id: \.identifier) { v in
              rij(id: v.identifier, naam: v.name, onder: Stem.land(v), label: Stem.soortNaam(v), stem: v)
            }
            if download.stand == .klaar {
              ForEach(SupertonicModel.stemmen, id: \.self) { s in natuurlijkRij(s) }
            }
            ForEach(compacte, id: \.identifier) { v in
              rij(id: v.identifier, naam: v.name, onder: Stem.land(v), label: Stem.soortNaam(v), stem: v)
            }
          }
        }
        if Stem.geenGoede(taal) {
          Text(Stem.tip).font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel))
            .fixedSize(horizontal: false, vertical: true).padding(.top, Ruimte.bij)
            .accessibilityIdentifier("stemTip")
        }
        // Geen extra ruimte erboven: InstGroep zet zelf 32 boven zijn kopje (spacing, 15 nov).
        InstGroep(kop: L("Natuurlijke stem", "Natural voice", "Natürliche Stimme")) { natuurlijkeStem }
      }
      .padding(.horizontal, Ruimte.groep).padding(.top, Ruimte.bij).padding(.bottom, Ruimte.los)
    }
    .scrollIndicators(.never)
    .navigationTitle(L("Stem", "Voice", "Stimme"))
    .navigationBarTitleDisplayMode(.inline)
    .confirmationDialog(L("Natuurlijke stem ophalen?", "Download the natural voice?", "Natürliche Stimme laden?"), isPresented: $vraagDownload, titleVisibility: .visible) {
      Button(L("Ophalen", "Download", "Laden")) { download.begin() }
      Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
    } message: {
      Text(L("Er gaat niets van jou mee. Daarna leest Melo voor met deze stem, ook zonder internet. Gebruik liever wifi.",
             "Nothing of yours is sent. After that, Melo reads aloud with this voice, also without internet. Wi-Fi is best.",
             "Nichts von dir wird gesendet. Danach liest Melo mit dieser Stimme vor, auch ohne Internet. Am besten mit WLAN."))
    }
    .confirmationDialog(L("Natuurlijke stem verwijderen?", "Remove the natural voice?", "Natürliche Stimme entfernen?"), isPresented: $vraagWis, titleVisibility: .visible) {
      Button(L("Verwijder", "Remove", "Entfernen"), role: .destructive) { proef.stop(); download.verwijder() }
      Button(L("Annuleer", "Cancel", "Abbrechen"), role: .cancel) {}
    } message: {
      Text(L("Dan leest Melo weer voor met de stem van Apple. Je kunt hem later opnieuw ophalen.", "Melo then reads aloud with the Apple voice again. You can download it again later.", "Dann liest Melo wieder mit der Stimme von Apple vor. Du kannst sie später erneut laden."))
    }
    .onAppear {
      download.ververs()
      natuurlijk = Spreekstem.keuze
      Stem.vergeet()
      stemmen = Stem.lijst(taal)
      keuze = Stem.keuze(taal).flatMap { id in stemmen.contains { $0.identifier == id } ? id : nil }
      // Een stem van Apple die je koos maar die weg is: dan weer Automatisch.
      if natuurlijk == "uit", keuze == nil { natuurlijk = nil; Spreekstem.kies(nil) }
    }
    .onDisappear { proef.stop() }
    .accessibilityIdentifier("stemKiezer")
  }

  @ViewBuilder private func rij(id: String?, naam: String, onder: String?, label: String?, stem: AVSpeechSynthesisVoice?) -> some View {
    let gekozen = natuurlijk != "M5" && natuurlijk != "F3" && keuze == id
    HStack(spacing: Ruimte.groep) {
      Button {
        keuze = id
        Stem.kies(id, taal: taal)
        Spreekstem.kies("uit"); natuurlijk = "uit"
        if let stem { speel(stem, sleutel: id ?? "auto") }
      } label: {
        HStack(spacing: Ruimte.groep) {
          Image(systemName: "checkmark").font(.system(size: meeschalend(15), weight: .semibold))
            .foregroundStyle(InstKleur.blauw).opacity(gekozen ? 1 : 0).frame(width: 18)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            HStack(spacing: Ruimte.bij) {
              Text(naam).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.primary)
              if let label {
                Text(label).font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(InstKleur.blauw)
                  .padding(.horizontal, 7).padding(.vertical, 2)
                  .background(Capsule().fill(InstKleur.blauw.opacity(0.12)))
              }
            }
            if let onder { Text(onder).font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel)) }
          }
          Spacer(minLength: Ruimte.bij)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(gekozen ? .isSelected : [])
      if let stem {
        let sleutel = id ?? "auto"
        Button { speelt == sleutel ? proef.stop() : speel(stem, sleutel: sleutel) } label: {
          Image(systemName: speelt == sleutel ? "stop.fill" : "play.fill")
            .font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.primary)
            .frame(width: 34, height: 34).background(Circle().fill(Color(.secondarySystemFill)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(speelt == sleutel ? L("Stop", "Stop", "Stopp") : L("Luister naar \(naam)", "Listen to \(naam)", "\(naam) anhören"))
      }
    }
    .padding(.vertical, 8).frame(minHeight: 54)
  }

  /// Automatisch: Melo kiest (Stem.bron). Eronder welke stem dat nu is; de knop speelt die stem.
  @ViewBuilder private var automatischRij: some View {
    HStack(spacing: Ruimte.groep) {
      Button {
        keuze = nil; natuurlijk = nil
        Stem.kies(nil, taal: taal); Spreekstem.kies(nil)
        speelAutomatisch()
      } label: {
        HStack(spacing: Ruimte.groep) {
          Image(systemName: "checkmark").font(.system(size: meeschalend(15), weight: .semibold))
            .foregroundStyle(InstKleur.blauw).opacity(automatisch ? 1 : 0).frame(width: 18)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(L("Automatisch", "Automatic", "Automatisch")).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.primary)
            if let n = automatischNaam { Text(L("Nu: ", "Now: ", "Jetzt: ") + n).font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel)) }
          }
          Spacer(minLength: Ruimte.bij)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(automatisch ? .isSelected : [])
      .accessibilityIdentifier("stemAutomatisch")
      Button { speelt == "auto" ? proef.stop() : speelAutomatisch() } label: {
        Image(systemName: speelt == "auto" ? "stop.fill" : "play.fill")
          .font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.primary)
          .frame(width: 34, height: 34).background(Circle().fill(Color(.secondarySystemFill)))
      }
      .buttonStyle(.plain)
      .accessibilityLabel(speelt == "auto" ? L("Stop", "Stop", "Stopp") : L("Luister naar Automatisch", "Listen to Automatic", "Automatisch anhören"))
    }
    .padding(.vertical, 8).frame(minHeight: 54)
  }

  private func speelAutomatisch() {
    if automatischSupertonic { proef.speel(natuurlijk: "M5") { speelt = nil } }
    else if let v = stemmen.first { proef.speel(v) { speelt = nil } }
    speelt = "auto"
  }

  /// Het blok van Supertonic: vragen, ophalen, of verwijderen. De stemmen zelf staan in de lijst erboven.
  @ViewBuilder private var natuurlijkeStem: some View {
    VStack(alignment: .leading, spacing: 0) {
      switch download.stand {
      case .klaar:
        Button { vraagWis = true } label: {
          Text(L("Verwijder (\(SupertonicModel.grootteTekst))", "Remove (\(SupertonicModel.grootteTekst))", "Entfernen (\(SupertonicModel.grootteTekst))"))
            .font(.system(size: meeschalend(14))).foregroundStyle(Color(.secondaryLabel))
        }
        .buttonStyle(.plain).padding(.vertical, Ruimte.groep)
        .accessibilityIdentifier("natuurlijkWis")
      case .bezig(let deel):
        VStack(alignment: .leading, spacing: Ruimte.bij) {
          Text(L("Ophalen…", "Downloading…", "Wird geladen…")).font(.system(size: meeschalend(16), weight: .medium))
          ProgressView(value: deel)
          Button(L("Stop", "Stop", "Stopp")) { download.stop() }.font(.system(size: meeschalend(14)))
        }
        .padding(.vertical, Ruimte.groep)
      case .geen, .fout:
        VStack(alignment: .leading, spacing: Ruimte.bij) {
          Text(L("Een stem die klinkt als een mens. Werkt op je iPhone, zonder internet.", "A voice that sounds like a person. Works on your iPhone, without internet.",
                 "Eine Stimme, die wie ein Mensch klingt. Funktioniert auf deinem iPhone, ohne Internet."))
            .font(.system(size: meeschalend(15))).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
          if case .fout(let f) = download.stand {
            Text(f).font(.system(size: meeschalend(15))).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
          }
          Button { vraagDownload = true } label: {
            Text(L("Natuurlijke stem downloaden (\(SupertonicModel.grootteTekst))", "Download natural voice (\(SupertonicModel.grootteTekst))", "Natürliche Stimme laden (\(SupertonicModel.grootteTekst))"))
              .font(.system(size: meeschalend(15), weight: .medium)).foregroundStyle(.primary)
              .padding(.horizontal, 14).padding(.vertical, 8)
              .background(Capsule().fill(Color(.secondarySystemFill)))
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("natuurlijkDownload")
        }
        .padding(.vertical, Ruimte.groep)
      }
    }
  }

  @ViewBuilder private func natuurlijkRij(_ s: String) -> some View {
    let gekozen = natuurlijk == s
    HStack(spacing: Ruimte.groep) {
      Button {
        natuurlijk = s
        Spreekstem.kies(s)
        speelNatuurlijk(s)
      } label: {
        HStack(spacing: Ruimte.groep) {
          Image(systemName: "checkmark").font(.system(size: meeschalend(15), weight: .semibold))
            .foregroundStyle(InstKleur.blauw).opacity(gekozen ? 1 : 0).frame(width: 18)
          VStack(alignment: .leading, spacing: Ruimte.tegen) {
            Text(Spreekstem.naam(s)).font(.system(size: meeschalend(16), weight: .medium)).foregroundStyle(.primary)
            Text("Supertonic").font(.system(size: meeschalend(15))).foregroundStyle(Color(.secondaryLabel))
          }
          Spacer(minLength: Ruimte.bij)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(gekozen ? .isSelected : [])
      .accessibilityIdentifier("natuurlijk\(s)")
      Button { speelt == s ? proef.stop() : speelNatuurlijk(s) } label: {
        Image(systemName: speelt == s ? "stop.fill" : "play.fill")
          .font(.system(size: meeschalend(15), weight: .semibold)).foregroundStyle(.primary)
          .frame(width: 34, height: 34).background(Circle().fill(Color(.secondarySystemFill)))
      }
      .buttonStyle(.plain)
      .accessibilityLabel(speelt == s ? L("Stop", "Stop", "Stopp") : L("Luister naar \(Spreekstem.naam(s))", "Listen to \(Spreekstem.naam(s))", "\(Spreekstem.naam(s)) anhören"))
    }
    .padding(.vertical, 8).frame(minHeight: 54)
  }

  private func speelNatuurlijk(_ s: String) {
    proef.speel(natuurlijk: s) { speelt = nil }
    speelt = s
  }

  private func speel(_ v: AVSpeechSynthesisVoice, sleutel: String) {
    proef.speel(v) { speelt = nil }  // eerst: speel() stopt de vorige, en die zet `speelt` op nil
    speelt = sleutel
  }
}

/// Speelt de proefzin met één bepaalde stem (los van Spraak, zodat je stemmen kunt vergelijken zonder iets te kiezen).
@MainActor final class StemProef: NSObject, AVSpeechSynthesizerDelegate {
  private let synth = AVSpeechSynthesizer()
  private var klaar: (() -> Void)?
  override init() { super.init(); synth.delegate = self }
  func speel(_ v: AVSpeechSynthesisVoice, klaar: @escaping () -> Void) {
    stop()
    self.klaar = klaar
    #if os(iOS)
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    try? AVAudioSession.sharedInstance().setActive(true)
    #endif
    let u = AVSpeechUtterance(string: Stem.proefZin)
    u.voice = v
    synth.speak(u)
  }
  /// De proefzin met een stem van Supertonic ("M5", "F3").
  func speel(natuurlijk stem: String, klaar: @escaping () -> Void) {
    stop()
    self.klaar = klaar
    #if os(iOS)
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
    try? AVAudioSession.sharedInstance().setActive(true)
    #endif
    Voorlezer.gedeeld.speel([Voorlezen.Stuk(tekst: Stem.proefZin, pauze: 0)], taal: Spraak.taal.identifier, stem: stem) { [weak self] in
      let k = self?.klaar; self?.klaar = nil; k?()
    }
  }
  func stop() {
    let k = klaar; klaar = nil
    synth.stopSpeaking(at: .immediate)
    Voorlezer.gedeeld.stop()
    k?()
  }
  nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
    Task { @MainActor in let k = self.klaar; self.klaar = nil; k?() }
  }
}
