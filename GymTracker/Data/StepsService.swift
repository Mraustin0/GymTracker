import Foundation
import HealthKit

/// Thin wrapper over HealthKit for today's step count. Asks for read access
/// once, then exposes a cached value the views can observe.
///
/// Note: the simulator has no step data until you add it to the Health app by
/// hand, so expect 0 locally. On a real device it fills in from the sensor.
@Observable
@MainActor
final class StepsService {
    var todaySteps: Int?
    private(set) var status: Status = .pending

    enum Status: Sendable {
        case pending
        case ready
        case denied
        case unavailable
    }

    let isAvailable = HKHealthStore.isHealthDataAvailable()

    private let store = HKHealthStore()
    private let stepType = HKQuantityType(.stepCount)

    func requestAccessIfNeeded() async {
        guard isAvailable else {
            status = .unavailable
            return
        }
        do {
            try await store.requestAuthorization(toShare: [], read: [stepType])
            status = .ready
            await refreshToday()
        } catch {
            status = .denied
        }
    }

    func refreshToday() async {
        guard isAvailable else { return }
        let start = Calendar.current.startOfDay(for: .now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: .now)

        let total: Double = await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, _ in
                let count = result?.sumQuantity()?.doubleValue(for: .count()) ?? 0
                continuation.resume(returning: count)
            }
            store.execute(query)
        }
        todaySteps = Int(total)
    }
}
