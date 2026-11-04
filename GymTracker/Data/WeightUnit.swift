import Foundation

/// Display unit for weights. The database always stores kilograms; this enum
/// just handles what the user sees and types.
enum WeightUnit: String, CaseIterable, Identifiable, Sendable {
    case kg
    case lb

    var id: Self { self }

    var symbol: String {
        switch self {
        case .kg: "kg"
        case .lb: "lb"
        }
    }

    var displayName: String {
        switch self {
        case .kg: "Kilograms (kg)"
        case .lb: "Pounds (lb)"
        }
    }

    private static let kgToLb = 2.20462

    /// Converts a stored kg weight to this unit.
    func display(fromKg kg: Double) -> Double {
        switch self {
        case .kg: kg
        case .lb: kg * Self.kgToLb
        }
    }

    /// Converts a user-entered value in this unit back to kg for storage.
    func toKg(_ value: Double) -> Double {
        switch self {
        case .kg: value
        case .lb: value / Self.kgToLb
        }
    }

    /// Formats a kg-stored weight as a string in this unit.
    func format(fromKg kg: Double, precision: Int = 0) -> String {
        String(format: "%.\(precision)f", display(fromKg: kg))
    }
}
