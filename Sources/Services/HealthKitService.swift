import Foundation
import HealthKit

@MainActor
final class HealthKitService {
    static let shared = HealthKitService()

    private let store = HKHealthStore()
    private var hasRequestedAuthorization = false

    private init() {}

    var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    @discardableResult
    func requestAuthorizationIfNeeded() async -> Bool {
        guard isAvailable else { return false }
        guard !hasRequestedAuthorization else { return true }

        guard
            let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater),
            let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis)
        else {
            return false
        }

        let shareTypes: Set<HKSampleType> = [waterType, sleepType]
        let readTypes: Set<HKObjectType> = [waterType, sleepType]

        do {
            try await store.requestAuthorization(toShare: shareTypes, read: readTypes)
            hasRequestedAuthorization = true
            return true
        } catch {
            // Permission denied or unavailable — fail gracefully without blocking local logging.
            return false
        }
    }

    func saveWater(volumeML: Double, timestamp: Date) async -> Bool {
        guard volumeML > 0, isAvailable else { return false }
        guard await requestAuthorizationIfNeeded() else { return false }
        guard let waterType = HKQuantityType.quantityType(forIdentifier: .dietaryWater) else {
            return false
        }

        let quantity = HKQuantity(unit: .literUnit(with: .milli), doubleValue: volumeML)
        let sample = HKQuantitySample(
            type: waterType,
            quantity: quantity,
            start: timestamp,
            end: timestamp
        )

        do {
            try await store.save(sample)
            return true
        } catch {
            return false
        }
    }

    func saveSleepInBed(start: Date, end: Date) async -> Bool {
        guard end.timeIntervalSince(start) >= 60, isAvailable else { return false }
        guard await requestAuthorizationIfNeeded() else { return false }
        guard let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else {
            return false
        }

        let sample = HKCategorySample(
            type: sleepType,
            value: HKCategoryValueSleepAnalysis.inBed.rawValue,
            start: start,
            end: end
        )

        do {
            try await store.save(sample)
            return true
        } catch {
            return false
        }
    }
}
