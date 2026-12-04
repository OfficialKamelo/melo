// ZuinigGeheugen.swift: E4B lichter op de iPhone (18 nov, tips van een betatester).
// Achter een schakelaar en standaard UIT tot het gemeten is op de iPhone (-droog), na de training van 18 nov.
//
// - KV-cache in 8 bit (kvBits 8): de cache van de lagen met volle aandacht wordt affine 8-bit. De lagen met een
//   schuivend venster (Gemma 4: 512 tokens) zijn al begrensd en blijven zoals ze zijn.
// - Contextgrens (maxKVSize 4096): ook de lagen met volle aandacht houden hooguit 4.096 tokens (plus de eerste 4).
//   Let op: in mlx-swift-lm (38d1493) kan een begrensde (roterende) cache NIET in 8 bit; zet je beide aan, dan wint de
//   grens en blijft de cache op volle precisie (KVCache.swift: RotatingKVCache.toQuantized gooit altijd een fout).
//   Daarom zijn het twee aparte schakelaars, om ze los te meten.
// - Startargumenten (alleen voor de meting): -kv8 en -kvGrens4096. Of UserDefaults melo.kv8 / melo.kvGrens.
import Foundation
import MLXLMCommon

enum ZuinigGeheugen {
  static var kv8: Bool { ProcessInfo.processInfo.arguments.contains("-kv8") || UserDefaults.standard.bool(forKey: "melo.kv8") }
  static var grens: Bool { ProcessInfo.processInfo.arguments.contains("-kvGrens4096") || UserDefaults.standard.bool(forKey: "melo.kvGrens") }
  static let grootte = 4096

  /// Dezelfde instellingen als voorheen, plus de zuinige cache als die aan staat. Zonder schakelaar precies als vroeger.
  static func parameters(maxTokens: Int?, temperature: Float, topP: Float = 1.0, prefillStepSize: Int?) -> GenerateParameters {
    GenerateParameters(maxTokens: maxTokens, maxKVSize: grens ? grootte : nil, kvBits: kv8 && !grens ? 8 : nil, kvGroupSize: 64,
                       quantizedKVStart: 0, temperature: temperature, topP: topP, prefillStepSize: prefillStepSize)
  }
}
