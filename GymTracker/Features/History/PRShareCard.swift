import SwiftUI
import UIKit

/// Square branded card for a single PR, rendered off-screen into a `UIImage`
/// via `SwiftUI.ImageRenderer`. The same view powers the preview, so what
/// you see is what you share.
struct PRShareCard: View {
    let record: PersonalRecord
    let units: WeightUnit
    let displayName: String

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "dd MMM yyyy"
        return formatter
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 36, weight: .bold))
                Text("GYMTRACKER")
                    .font(.system(size: 22, weight: .bold, design: .monospaced))
                    .tracking(4)
                Spacer()
            }

            Spacer()

            VStack(alignment: .leading, spacing: 20) {
                Text("PERSONAL RECORD")
                    .font(.system(size: 20, weight: .semibold, design: .monospaced))
                    .tracking(3)
                    .foregroundStyle(.orange)

                Text(record.exercise.name)
                    .font(.system(size: 72, weight: .bold))
                    .tracking(-1)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)

                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(units.format(fromKg: record.weightKg))
                        .font(.system(size: 220, weight: .heavy, design: .monospaced))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(units.symbol)
                            .font(.system(size: 48, weight: .bold, design: .monospaced))
                        Text("× \(record.reps)")
                            .font(.system(size: 36, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            HStack {
                Text(Self.dateFormatter.string(from: record.achievedAt).uppercased())
                    .font(.system(size: 20, weight: .medium, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(.secondary)
                Spacer()
                if !displayName.isEmpty && displayName != "Lifter" {
                    Text("@\(displayName)")
                        .font(.system(size: 20, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(64)
        .frame(width: 1024, height: 1024)
        .background(AppColors.bg)
        .foregroundStyle(AppColors.text)
    }
}

/// Renders a `PRShareCard` to a `UIImage` at 1024×1024 logical, 2x scale.
/// `@MainActor` because `ImageRenderer` is main-actor isolated.
@MainActor
func renderPRShareImage(
    record: PersonalRecord,
    units: WeightUnit,
    displayName: String
) -> UIImage? {
    let renderer = ImageRenderer(content: PRShareCard(
        record: record,
        units: units,
        displayName: displayName
    ))
    renderer.scale = 2
    return renderer.uiImage
}
