import Foundation

/// What each session holds. Times are seconds. The same sessions as the Garmin and Wear OS apps:
/// the numbers are the program's Foundation routine, replaced by the man's own when the phone has sent them.
struct Move {
  let name: String
  let word: String
  let reps: Int
  let hold: Int
  let rest: Int
  let cue: String
  var sides = false
}

enum Kind: Int, CaseIterable, Identifiable {
  case breathing, airway, humming
  var id: Int { rawValue }
  /// The name the program knows the session by.
  var note: String { ["imt", "routine", "sing"][rawValue] }
  var title: String { ["Breathing", "Airway", "Humming"][rawValue] }
  var time: String { ["8 min", "15 min", "13 min"][rawValue] }
  static func from(note: String) -> Kind? { allCases.first { $0.note == note } }
}

enum Sessions {
  // Breathing trainer: 5 sets of 6 breaths in, 30 seconds' rest between.
  static let breathsPerSet = 6
  static let sets = 5
  static let setRest = 30
  // The pause halfway through a one-sided move, to change sides.
  static let swapRest = 6

  static let airway: [Move] = [
    Move(name: "Tongue press", word: "PRESS", reps: 20, hold: 5, rest: 2, cue: "Roof of mouth"),
    Move(name: "Tongue slide", word: "SLIDE", reps: 20, hold: 2, rest: 1, cue: "Tip slides back"),
    Move(name: "Tongue push-down", word: "PUSH", reps: 20, hold: 3, rest: 2, cue: "Back of tongue down"),
    Move(name: "Spoon push", word: "PUSH", reps: 10, hold: 5, rest: 2, cue: "Tongue into spoon"),
    Move(name: "Tongue reach", word: "REACH", reps: 10, hold: 5, rest: 2, cue: "Straight out"),
    Move(name: "Soft-palate Ahh", word: "AHH", reps: 10, hold: 5, rest: 3, cue: "Gentle Ahh"),
    Move(name: "Cheek press", word: "PRESS", reps: 20, hold: 2, rest: 0, cue: "Swap sides halfway", sides: true),
    Move(name: "Head lift", word: "LIFT", reps: 3, hold: 30, rest: 30, cue: "Lie flat, look at toes"),
    Move(name: "Chin tuck press", word: "PRESS", reps: 10, hold: 5, rest: 2, cue: "Chin into fist"),
    Move(name: "Slow breath out", word: "BREATHE", reps: 1, hold: 120, rest: 0, cue: "4 in, 6 out"),
  ]

  /// The airway routine with this man's own numbers, as the phone sent them: "reps,hold,rest" for each move in
  /// order, joined by ";". Anything that does not read as ten sensible moves is ignored.
  static func airway(numbers: String?) -> [Move] {
    guard let numbers else { return airway }
    let rows = numbers.split(separator: ";", omittingEmptySubsequences: false)
    guard rows.count == airway.count else { return airway }
    var mine: [Move] = []
    for (i, row) in rows.enumerated() {
      let n = row.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
      guard n.count == 3, (1...200).contains(n[0]), (1...600).contains(n[1]), (0...300).contains(n[2]) else { return airway }
      let b = airway[i]
      mine.append(Move(name: b.name, word: b.word, reps: n[0], hold: n[1], rest: n[2], cue: b.cue, sides: b.sides))
    }
    return mine
  }

  static let humming: [Move] = [
    Move(name: "Humming slides", word: "HUM", reps: 1, hold: 60, rest: 0, cue: "Low to high and back"),
    Move(name: "Ng-AH", word: "NG-AH", reps: 1, hold: 120, rest: 0, cue: "Ng, then a big AH"),
    Move(name: "Kah-Gah", word: "KAH-GAH", reps: 1, hold: 90, rest: 0, cue: "Loud, crisp, fast"),
    Move(name: "Sirens on ee", word: "SIREN", reps: 1, hold: 120, rest: 0, cue: "Lowest to highest"),
    Move(name: "Yawn and sigh", word: "YAWN", reps: 1, hold: 60, rest: 0, cue: "Big yawn, long haaa"),
    Move(name: "Lip trill", word: "TRILL", reps: 1, hold: 60, rest: 0, cue: "Flutter lips, slide voice"),
    Move(name: "Sing out loud", word: "SING", reps: 1, hold: 300, rest: 0, cue: "Any song, big mouth"),
  ]
}
