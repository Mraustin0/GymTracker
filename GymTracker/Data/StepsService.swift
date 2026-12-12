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
    var todayCalories: Int?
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
    private let energyType = HKQuantityType(.activeEnergyBurned)

    func requestAccessIfNeeded() async {
        guard isAvailable else {
            status = .unavailable
            return
        }
        do {
            try await store.requestAuthorization(toShare: [], read: [stepType, energyType])
            status = .ready
            await refreshToday()
        } catch {
            status = .denied
        }
    }

    func refreshToday() async {
        guard isAvailable else { return }
        async let steps = sum(quantity: stepType, unit: .count())
        async let calories = sum(quantity: energyType, unit: .kilocalorie())
        let stepsCount = await steps
        let calorieCount = await calories
        todaySteps = Int(stepsCount)
        todayCalories = Int(calorieCount)
    }

    private func sum(quantity: HKQuantityType, unit: HKUnit) async -> Double {
        let start = Calendar.current.startOfDay(for: .now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: .now)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: quantity,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, _ in
                let count = result?.sumQuantity()?.doubleValue(for: unit) ?? 0
                continuation.resume(returning: count)
            }
            store.execute(query)
        }
    }
}
