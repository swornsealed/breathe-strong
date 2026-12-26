import Foundation
import WatchKit

/// The running session: which screen is showing and what happens next. The same steps as the other watch apps.
final class Engine: ObservableObject {
  enum Stage { case menu, intro, work, rest, swap, count, setRest, done }

  @Published var stage: Stage = .menu
  @Published var paused = false
  @Published var kind: Kind = .breathing
  @Published var moves: [Move] = []
  @Published var mi = 0
  @Published var rep = 0
  @Published var breaths = 0
  @Published var endAt = Date()
  @Published var total: TimeInterval = 1
  @Published var skipped = false

  let health = Health()
  private var remain: TimeInterval = 0
  private var timer: Timer?
  /// Off when the app is only being photographed, so no Health question covers the screen.
  var live = true
  /// For screenshots: a hold stopped at this many seconds left.
  var frozen: TimeInterval?

  var move: Move { moves[min(mi, max(0, moves.count - 1))] }
  var timed: Bool { [.work, .rest, .swap, .setRest].contains(stage) }
  var left: TimeInterval { frozen ?? max(0, paused ? remain : endAt.timeIntervalSinceNow) }
  var seconds: Int { Int(left.rounded(.up)) }
  var clock: String { seconds >= 60 ? "\(seconds / 60):" + String(format: "%02d", seconds % 60) : "\(seconds)" }

  func begin(_ k: Kind) {
    kind = k
    skipped = false
    paused = false
    mi = 0
    rep = 0
    breaths = 0
    if live { health.begin() }
    if k == .breathing {
      moves = []
      stage = .count
      buzz(.start)
    } else {
      moves = k == .airway ? Sessions.airway(numbers: PhoneLink.shared.numbers) : Sessions.humming
      stage = .intro
    }
    tick()
  }

  private func tick() {
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.step() }
  }

  private func run(_ s: Stage, _ secs: Int) {
    total = TimeInterval(secs)
    endAt = Date().addingTimeInterval(total)
    stage = s
  }

  func breath() {
    guard stage == .count, !paused else { return }
    breaths += 1
    if breaths >= Sessions.breathsPerSet * Sessions.sets {
      finish()
    } else if breaths % Sessions.breathsPerSet == 0 {
      run(.setRest, Sessions.setRest)
      buzz(.stop)
    } else {
      buzz(.click)
    }
  }

  func startRep() {
    run(.work, move.hold)
    buzz(.start)
  }

  func skip() {
    skipped = true
    if stage == .setRest {
      stage = .count
      buzz(.start)
    } else {
      nextMove()
    }
  }

  private func nextMove() {
    mi += 1
    rep = 0
    paused = false
    if mi >= moves.count {
      finish()
    } else {
      stage = .intro
      buzz(.stop)
    }
  }

  private func finish() {
    timer?.invalidate()
    health.end(keep: !skipped)
    if !skipped { PhoneLink.shared.finished(kind) }
    stage = .done
    buzz(.success)
  }

  func pause() {
    remain = left
    paused = true
  }

  func resume() {
    endAt = Date().addingTimeInterval(remain)
    paused = false
  }

  func close() {
    timer?.invalidate()
    if stage != .done && stage != .menu { health.end(keep: false) }
    paused = false
    stage = .menu
  }

  /// Moves the session on when a hold or rest has run out.
  private func step() {
    guard frozen == nil, !paused, timed, endAt.timeIntervalSinceNow <= 0 else { return }
    if stage == .setRest {
      stage = .count
      buzz(.start)
      return
    }
    let m = move
    if stage == .work, m.sides, m.reps > 1, rep + 1 == m.reps / 2 {
      // halfway through a move done one side at a time
      run(.swap, Sessions.swapRest)
      buzz(.notification)
    } else if stage == .work, m.rest > 0, rep + 1 < m.reps {
      run(.rest, m.rest)
      buzz(.stop)
    } else {
      // end of a rest, or a move with no rest between reps
      rep += 1
      if rep >= m.reps { nextMove() } else { startRep() }
    }
  }

  /// A firm tap to work, a double tap to rest, a flourish when it is all done.
  private func buzz(_ kind: WKHapticType) {
    WKInterfaceDevice.current().play(kind)
  }
}
