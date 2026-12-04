import SwiftUI

/// FitMon's look: dark, high-contrast gym UI with a mint accent (deliberately not Hevy's blue).
enum Theme {
    static let background = Color(red: 0.055, green: 0.059, blue: 0.071)   // #0E0F12
    static let card = Color(red: 0.090, green: 0.098, blue: 0.118)         // #17191E
    static let elevated = Color(red: 0.122, green: 0.133, blue: 0.157)     // #1F2228
    static let separator = Color.white.opacity(0.08)
    static let accent = Color(red: 0.239, green: 0.863, blue: 0.592)       // #3DDC97
    static let heart = Color(red: 1.0, green: 0.302, blue: 0.369)          // #FF4D5E
    static let warmup = Color(red: 1.0, green: 0.741, blue: 0.267)         // #FFBD44
    static let failure = Color(red: 1.0, green: 0.42, blue: 0.42)
    static let dropset = Color(red: 0.62, green: 0.55, blue: 1.0)
    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.55)
    static let textTertiary = Color.white.opacity(0.32)

    static func color(for type: SetType) -> Color {
        switch type {
        case .normal: return textPrimary
        case .warmup: return warmup
        case .dropset: return dropset
        case .failure: return failure
        }
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

extension View {
    func fitmonCard() -> some View { modifier(CardBackground()) }
}

/// Round avatar with exercise initials, tinted by muscle group.
struct ExerciseAvatar: View {
    let exercise: Exercise
    var size: CGFloat = 40

    var body: some View {
        Text(exercise.initials)
            .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
            .foregroundStyle(Theme.accent)
            .frame(width: size, height: size)
            .background(Theme.accent.opacity(0.14), in: Circle())
    }
}

/// Small label/value block used in stat strips.
struct StatBlock: View {
    let label: String
    let value: String
    var tint: Color = Theme.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(Theme.textSecondary)
            Text(value).font(.system(.body, design: .rounded).weight(.semibold)).foregroundStyle(tint)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
