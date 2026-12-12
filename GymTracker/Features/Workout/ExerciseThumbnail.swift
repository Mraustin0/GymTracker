import SwiftUI

/// Square SF Symbol tile for an exercise — picked from equipment / muscle.
/// Reliable, no network, same style everywhere. Opt into a `play.circle`
/// badge when the tile sits in a row that drills in.
struct ExerciseThumbnail: View {
    let exercise: Exercise
    let size: CGFloat
    var showsPlayOverlay: Bool = false

    var body: some View {
        Image(systemName: Self.icon(for: exercise))
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(AppColors.text)
            .frame(width: size, height: size)
            .background(AppColors.surfaceHigh)
            .clipShape(.rect(cornerRadius: size / 6))
            .overlay(alignment: .bottomTrailing) {
                if showsPlayOverlay {
                    Image(systemName: "chevron.forward.circle.fill")
                        .font(.system(size: size * 0.28))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(AppColors.bg, AppColors.muted)
                        .offset(x: size * 0.1, y: size * 0.1)
                }
            }
    }

    /// Equipment wins; muscle is the fallback. Returns an SF Symbol that
    /// hints at how the exercise is performed.
    static func icon(for exercise: Exercise) -> String {
        switch exercise.equipment {
        case "Barbell", "EZ Bar": return "dumbbell.fill"
        case "Dumbbell": return "dumbbell.fill"
        case "Machine": return "gearshape.fill"
        case "Cable": return "cable.connector"
        case "Bodyweight":
            switch exercise.muscle {
            case "Core": return "figure.core.training"
            case "Legs": return "figure.run"
            default: return "figure.strengthtraining.functional"
            }
        default: return "figure.strengthtraining.traditional"
        }
    }
}
