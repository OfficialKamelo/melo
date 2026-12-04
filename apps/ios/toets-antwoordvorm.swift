// Toets Antwoordvorm (2 dec 2026): de tag van regel 1 eraf, de instructies zoals onderzocht, en de vaste set van 40 vragen.
// sh toets-antwoordvorm.sh
import Foundation

var goed = 0, fout = 0
func check(_ ok: Bool, _ naam: String) { if ok { goed += 1 } else { fout += 1; print("  ✗ \(naam)") } }

@main struct Toets {
  static func main() {
    let gevallen: [(String, Antwoordvorm?, String)] = [
      ("VORM: tabel\n\n| a | b |", .tabel, "| a | b |"),
      ("**VORM:** Uitleg\nDe lucht is blauw.", .uitleg, "De lucht is blauw."),
      ("\n  VORM - kort\nParijs.", .kort, "Parijs."),
      ("Vorm: gesprek\n\nWat naar.", .gesprek, "Wat naar."),
      ("SHAPE: lijst\n- a", .lijst, "- a"),
      ("VORM: onbekend\nTekst", nil, "Tekst"),
      ("Gewoon een antwoord zonder tag.", nil, "Gewoon een antwoord zonder tag."),
      ("De vorm van de aarde is rond.", nil, "De vorm van de aarde is rond."),
      ("VORM: leerkaart\nKERN: x\nSTAP: y", .leerkaart, "KERN: x\nSTAP: y"),
    ]
    for (in_, v, uit) in gevallen {
      let r = Antwoordvorm.scheid(in_)
      check(r.vorm == v && r.tekst == uit, "scheid(\(in_.prefix(20))) gaf \(String(describing: r.vorm)) / \(r.tekst.prefix(20))")
    }
    let i = Antwoordvorm.instructies
    for v in Antwoordvorm.allCases { check(i.contains(v.rawValue), "instructies noemen \(v.rawValue)") }
    check(i.contains("only when the user explicitly asks to practise"), "oefenen alleen op verzoek")
    check(i.contains("without ZELF and ANTWOORD"), "leerkaart zonder oefenvraag")
    check(!i.contains("**") && !i.contains("#"), "instructies zonder markdown (de prompt kleurt het antwoord)")
    check(i.contains("that wins over everything above"), "een gevraagde vorm wint")
    let url = URL(fileURLWithPath: "antwoordvorm-set.json")
    if let d = try? Data(contentsOf: url), let set = try? JSONSerialization.jsonObject(with: d) as? [[String]] {
      check(set.count == 40, "vaste set heeft 40 vragen (\(set.count))")
      for r in set { check(r.count == 2 && r[1].split(separator: "|").allSatisfy { Antwoordvorm(rawValue: String($0)) != nil }, "set: vorm bestaat voor \(r.first ?? "")") }
    } else { check(false, "antwoordvorm-set.json gelezen") }
    print("\(goed) goed, \(fout) fout")
    exit(fout == 0 ? 0 : 1)
  }
}
