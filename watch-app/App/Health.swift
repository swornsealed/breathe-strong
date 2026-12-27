import Foundation
import HealthKit

/// Heart rate while a session runs, and how long the session took. Nothing is saved to Apple Health.
/// A workout session is what lets the watch keep the app running and read the heart rate; the workout itself
/// is thrown away at the end, so nothing is added to his exercise rings.
final class Health: NSObject, ObservableObject, HKLiveWorkoutBuilderDelegate, HKWorkoutSessionDelegate {
  @Published var heart: Int?
  var average: Int?
  var minutes = 0

  private let store = HKHealthStore()
  private var session: HKWorkoutSession?
  private var builder: HKLiveWorkoutBuilder?
  private var began: Date?

  func begin() {
    heart = nil
    average = nil
    minutes = 0
    began = Date()
    guard HKHealthStore.isHealthDataAvailable(),
          let rate = HKObjectType.quantityType(forIdentifier: .heartRate) else { return }
    store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [rate]) { ok, _ in
      guard ok else { return }
      DispatchQueue.main.async { self.startWorkout() }
    }
  }

  private func startWorkout() {
    guard began != nil, session == nil else { return }
    let config = HKWorkoutConfiguration()
    config.activityType = .mindAndBody
    config.locationType = .indoor
    guard let s = try? HKWorkoutSession(healthStore: store, configuration: config) else { return }
    let b = s.associatedWorkoutBuilder()
    b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: config)
    b.delegate = self
    s.delegate = self
    session = s
    builder = b
    let now = Date()
    s.startActivity(with: now)
    b.beginCollection(withStart: now) { _, _ in }
  }

  /// Ends the session and works out how long it took. The workout is discarded, so nothing reaches Apple Health.
  func end() {
    let start = began
    began = nil
    let finish = Date()
    if let start { minutes = max(1, Int((finish.timeIntervalSince(start) / 60).rounded())) }
    if let b = builder, let s = session {
      s.end()
      b.endCollection(withEnd: finish) { _, _ in b.discardWorkout() }
    }
    session = nil
    builder = nil
  }

  // MARK: Delegates

  func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
    guard let rate = HKObjectType.quantityType(forIdentifier: .heartRate), collectedTypes.contains(rate),
          let stats = workoutBuilder.statistics(for: rate) else { return }
    let unit = HKUnit.count().unitDivided(by: .minute())
    let now = stats.mostRecentQuantity()?.doubleValue(for: unit)
    let avg = stats.averageQuantity()?.doubleValue(for: unit)
    DispatchQueue.main.async {
      if let now { self.heart = Int(now.rounded()) }
      if let avg { self.average = Int(avg.rounded()) }
    }
  }

  func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
  func workoutSession(_ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState, from fromState: HKWorkoutSessionState, date: Date) {}
  func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {}
}
