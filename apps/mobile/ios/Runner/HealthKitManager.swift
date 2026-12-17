import Foundation
import HealthKit

/// Phase 4: iOS HealthKit bridge (read-only).
/// Requires: HealthKit capability/entitlement
/// (com.apple.developer.healthkit) + NSHealthShareUsageDescription
/// in Info.plist. See ios/README.md. Samsung watch compatibility
/// with iPhone is NOT assumed; data comes from Apple Health sources.
/// Wearable data is contextual evidence only, never a diagnosis.
final class HealthKitManager {
    private let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = [
            HKQuantityType(.heartRate),
            HKQuantityType(.stepCount),
            HKQuantityType(.oxygenSaturation),
            HKCategoryType(.sleepAnalysis),
        ]
        if #available(iOS 16.0, *) {
            types.insert(HKQuantityType(.appleSleepingWristTemperature))
        }
        return types
    }

    /// Requests read-only authorization. HealthKit intentionally hides
    /// read denial: completion means the sheet finished, not that every
    /// type was granted. Denied types simply return no samples.
    func requestAuthorization() async -> String {
        guard Self.isAvailable else { return "denied" }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            return "granted"
        } catch {
            return "denied"
        }
    }

    /// Latest reading per type within [hours]. Missing/denied/unsupported
    /// types are absent — values are never fabricated.
    func readLatest(hours: Int = 24) async -> [[String: Any]] {
        guard Self.isAvailable else { return [] }
        let start = Date().addingTimeInterval(-Double(hours) * 3600)
        var out: [[String: Any]] = []

        if let s = await latestQuantity(.heartRate, start: start) {
            out.append(reading("heart_rate",
                s.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute())),
                "bpm", s))
        }
        if let s = await latestQuantity(.stepCount, start: start) {
            out.append(reading("steps",
                s.quantity.doubleValue(for: .count()), "count", s))
        }
        if let s = await latestQuantity(.oxygenSaturation, start: start) {
            out.append(reading("spo2",
                s.quantity.doubleValue(for: .percent()) * 100, "%", s))
        }
        if #available(iOS 16.0, *),
           let s = await latestQuantity(.appleSleepingWristTemperature, start: start) {
            out.append(reading("skin_temperature",
                s.quantity.doubleValue(for: .degreeCelsius()), "°C", s))
        }
        if let minutes = await latestSleepMinutes(start: start) {
            out.append(minutes)
        }
        return out
    }

    private func reading(_ type: String, _ value: Double, _ unit: String,
                         _ sample: HKSample) -> [String: Any] {
        [
            "type": type, "value": value, "unit": unit,
            "timestampMs": Int(sample.endDate.timeIntervalSince1970 * 1000),
            "source": "healthkit",
            "origin": sample.sourceRevision.source.name,
        ]
    }

    private func latestQuantity(_ id: HKQuantityTypeIdentifier,
                                start: Date) async -> HKQuantitySample? {
        let type = HKQuantityType(id)
        let predicate = HKQuery.predicateForSamples(
            withStart: start, end: Date(), options: .strictEndDate)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: type, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1)
        return try? await descriptor.result(for: store).first
    }

    /// Total asleep minutes from the most recent sleep samples.
    private func latestSleepMinutes(start: Date) async -> [String: Any]? {
        let type = HKCategoryType(.sleepAnalysis)
        let predicate = HKQuery.predicateForSamples(
            withStart: start, end: Date(), options: .strictEndDate)
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: type, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 100)
        guard let samples = try? await descriptor.result(for: store),
              let latest = samples.first else { return nil }
        let asleepValues: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue,
        ]
        let minutes = samples
            .filter { asleepValues.contains($0.value) }
            .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } / 60
        guard minutes > 0 else { return nil }
        return [
            "type": "sleep_minutes", "value": minutes, "unit": "min",
            "timestampMs": Int(latest.endDate.timeIntervalSince1970 * 1000),
            "source": "healthkit",
            "origin": latest.sourceRevision.source.name,
        ]
    }
}
