// Deel C van de borden: het startscherm, luisteren en het antwoord. Hoort bij toets-borden.swift.
import SwiftUI

/// App/MeloToegang.swift vraagt echte rechten; hier alleen de namen.
enum Toegang: String { case agenda, taken, meldingen, camera }

@MainActor extension ToetsBorden {
  static func dag(_ iso: String) -> Date { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "Europe/Amsterdam"); f.dateFormat = "yyyy-MM-dd HH:mm"; return f.date(from: iso)! }

  static func meer() {
    let nl = MeloTaal.nu == .nl
    let nu = dag("2026-11-23 08:30")   // maandag
    var d = StartDag(nu: nu, agendaMag: true, afspraken: [.init(titel: L("Tandarts", "Dentist", "Zahnarzt"), begin: dag("2026-11-23 10:30")), .init(titel: L("Overleg Kamelo", "Kamelo meeting", "Besprechung Kamelo"), begin: dag("2026-11-23 15:00"))],
                     brief: .init(naam: "CJIB", bedrag: "€ 104", uiterlijk: dag("2026-11-27 00:00")))
    if nl {
      check(d.titel == "Je ochtend" && d.zin == "Twee afspraken. Eén brief moet uiterlijk vrijdag betaald.", "start: titel en zin", d.zin)
      check(d.regels.map(\.tekst) == ["Tandarts", "Overleg Kamelo", "CJIB · € 104"] && d.regels[2].links == .tijd("vr") && d.regels[2].dringend, "start: drie regels, de brief met de dag in oranje", "\(d.regels)")
    }
    var druk = d; druk.afspraken += [.init(titel: "Drie", begin: dag("2026-11-23 16:00")), .init(titel: "Vier", begin: dag("2026-11-23 17:00"))]
    check(druk.regels.count == 3 && druk.regels.last?.dringend == true, "start: nooit meer dan drie regels, de brief houdt zijn plek")
    druk.reis = .init(tekst: "KL1234 · " + L("Op tijd", "On time", "Pünktlich"), tijd: dag("2026-11-23 18:00"))
    check(druk.regels.count == 3 && druk.regels[0].tekst.hasPrefix("KL1234") && druk.zin.contains("18:00"), "start: een vlucht gaat voor", druk.zin)
    var leeg = StartDag(nu: nu)
    check(leeg.leeg && leeg.zin.isEmpty && !leeg.kaartZin.isEmpty, "start: niets te zien, dan zeggen wat je kunt doen")
    leeg.mails = 3
    if nl { check(leeg.zin == "Drie mails wachten op je." && leeg.regels.isEmpty, "start: mail staat niet twee keer", "\(leeg.zin) \(leeg.regels)") }
    var rust = StartDag(nu: nu, agendaMag: true); rust.weer = ("cloud.sun", "12° · " + L("Bewolkt", "Cloudy", "Bewölkt")); rust.slaap = L("7 u 15 min", "7 h 15 min", "7 Std. 15 Min.")
    if nl { check(rust.zin == "Geen afspraken." && rust.regels.map(\.isWeer) == [true, false], "start: rustige dag met weer en slaap") }
    var geen = StartDag(nu: nu); geen.agendaMag = false
    check(geen.zin.isEmpty, "start: zonder agenda zegt Melo niets over afspraken")
    var morgen = StartDag(nu: dag("2026-11-23 20:00"), avond: true, agendaMag: true)
    if nl { check(morgen.titel == "Morgen", "start: 's avonds gaat het over morgen") }
    morgen.brief = nil
    if nl { check(StartDag.dag(dag("2026-11-24 00:00"), nu: nu) == "morgen" && StartDag.dag(dag("2026-12-03 00:00"), nu: nu) == "3 december" && StartDag.kortDag(dag("2026-12-03 00:00"), nu: nu) == "3 dec", "start: dagen in woorden") }
    d.mails = 0

    // De knoppen doen wat ze zeggen, in elke taal.
    for l in MeloTaal.allCases {
      let t = MeloTaal.$vraag.withValue(l) { MailActies.ruimOpTitel }
      if MailActies.herken(t) != MailActies.Opdracht(actie: .archiveer, keuze: .nietBelangrijk) { check(false, "knop mail in \(l)", t) }
    }
    check(true, "knop Ruim mijn mail op: herkend in 15 talen")
    for t in ["ruim mijn mail op", "Clean up my inbox", "Räum meine Mails auf."] { check(MailActies.herken(t)?.actie == .archiveer, "getypt: \(t)") }
    for t in ["Hoe ruim ik mijn mail op?", "ruim mijn kamer op", "Kun je me helpen mijn mail op te ruimen"] { check(MailActies.herken(t)?.keuze != .nietBelangrijk || MailActies.herken(t) == nil, "geen knop: \(t)") }

    teken("4-start") {
      VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: 32) { StartGroet(datum: L("Maandag 23 november", "Monday, November 23", "Montag, 23. November"), groet: L("Goedemorgen, Robin.", "Good morning, Robin.", "Guten Morgen, Robin.")); StartDagKaart(dag: d) }
        Spacer()
        VStack(spacing: 8) {
          StartKnop(icoon: "envelope", titel: MailActies.ruimOpTitel) {}
          StartKnop(icoon: "calendar", titel: L("Plan mijn week", "Plan my week", "Plane meine Woche")) {}
          StartKnop(icoon: "doc.text", titel: L("Lees een brief", "Read a letter", "Lies einen Brief")) {}
        }
      }
      .padding(.horizontal, 16).padding(.top, 96).padding(.bottom, 128)
      .overlay(alignment: .bottom) {
        VStack(spacing: 8) {
          HStack { Text(L("Vraag Melo iets", "Ask Melo anything", "Frag Melo etwas")).font(.system(size: 17)).foregroundStyle(MeloKleur.grijs); Spacer(); MeloOrb(stand: .rust, grootte: 44, zuinig: true).frame(width: 48, height: 48) }
            .padding(.leading, 16).padding(.trailing, 4).frame(height: 56).background(MeloKleur.vlak, in: .capsule).padding(.horizontal, 16)
          BlijftHier()
        }.padding(.bottom, 32)
      }
    }
    teken("5-luisteren") {
      LuisterScherm(kop: L("Ik luister", "I’m listening", "Ich höre zu"), tekst: L("Zet de mails van Bol.com in het archief", "Archive the emails from Bol.com", "Archiviere die Mails von Bol.com"),
                    los: L("in het archief", "from Bol.com", "von Bol.com"), typ: {}, stop: {}).padding(.top, 48)
    }
    // Deel D: de eerste start
    check(KiesRij.alle.count == 4 && KiesRij.alle.allSatisfy { !$0.reden.isEmpty && !$0.naam.isEmpty }, "Jij kiest: vier rijen, elk met een reden")
    teken("1-hoi") {
      VStack(spacing: 32) {
        Spacer()
        VStack(spacing: 16) { Wolkje(tekst: L("Tik op mij en praat", "Tap me and talk", "Tippe mich an und sprich")); MeloOrb(stand: .rust, grootte: 220).modifier(TikRing()) }
        Text(L("Hoi! Ik ben Melo.", "Hi! I’m Melo.", "Hallo! Ich bin Melo.")).font(.system(size: 40, weight: .bold)).foregroundStyle(.white)
        Spacer(); Spacer()
      }.frame(width: 390).background(Color(red: 0.102, green: 0.549, blue: 1))
    }
    teken("2-laden") {
      VStack(spacing: 48) {
        Spacer()
        MeloOrb(stand: .laden(0.6), grootte: 200).hueRotation(.degrees(0.6 * 260))
        VStack(spacing: 16) {
          Text(L("Op weg naar offline.", "On the way to offline.", "Auf dem Weg nach offline.")).font(.system(size: 34, weight: .bold)).foregroundStyle(MeloKleur.tekst)
          Text(L("Wat ik zie, blijft op je telefoon.", "What I see stays on your phone.", "Was ich sehe, bleibt auf deinem Handy.")).font(.system(size: 19)).foregroundStyle(MeloKleur.grijs)
        }.multilineTextAlignment(.center)
        Spacer()
        Text(L("Je mag de app sluiten.\nIk meld me als ik klaar ben.", "You can close the app.\nI’ll let you know when I’m ready.", "Du kannst die App schließen.\nIch melde mich, wenn ich fertig bin.")).font(.system(size: 15)).foregroundStyle(MeloKleur.grijs).multilineTextAlignment(.center).padding(.bottom, 48)
      }.padding(.horizontal, 32)
    }
    for (naam, aan) in [("3-kiezen", Set<Toegang>()), ("3-kiezen-agenda", [.agenda])] {
      teken(naam) {
        VStack(spacing: 0) {
          KiesLijst(aan: { aan.contains($0) }) { _, _ in }.padding(.top, 108)
          Spacer()
          Text(aan.isEmpty ? L("Later", "Later", "Später") : L("Verder", "Continue", "Weiter")).font(.system(size: 17, weight: .semibold)).foregroundStyle(MeloKleur.opHoofd).frame(maxWidth: .infinity, minHeight: 56).background(MeloKleur.hoofd, in: .capsule).padding(.horizontal, 16).padding(.bottom, 48)
        }.padding(.horizontal, 16)
      }
    }
    teken("6-antwoord", hoog: 520) {
      VStack(alignment: .leading, spacing: 16) {
        Text(L("Kan ik vrijdag om drie uur sporten?", "Can I work out on Friday at three?", "Kann ich Freitag um drei Sport machen?")).font(.system(size: 17)).padding(16).background(MeloKleur.vlak, in: RoundedRectangle(cornerRadius: 16, style: .continuous)).frame(maxWidth: .infinity, alignment: .trailing)
        StappenChip(verslag: StappenVerslag(stappen: [Stap(tool: "agenda")], duur: 2)).padding(.top, 16)
        Text(L("Ja. Je bent vrij van 14:00 tot 17:30. Een uur sporten om 15:00 past.", "Yes. You’re free from 14:00 to 17:30. An hour of exercise at 15:00 fits.", "Ja. Du bist von 14:00 bis 17:30 frei. Eine Stunde Sport um 15:00 passt.")).font(.system(size: 17)).lineSpacing(3).foregroundStyle(MeloKleur.tekst).fixedSize(horizontal: false, vertical: true)
        StappenChip(verslag: StappenVerslag(stappen: [Stap(tool: "agenda"), Stap(tool: "zoek", detail: "Padel")], duur: 4))
        Spacer()
      }.padding(16)
    }
  }
}
