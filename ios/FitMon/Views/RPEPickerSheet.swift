import SwiftUI

/// RPE 6–10 in half steps, each with its reps-in-reserve meaning.
struct RPEPickerSheet: View {
    @Binding var rpe: Double?
    let summary: String
    @Environment(\.dismiss) private var dismiss
    @State private var selection: Double = 8

    static let options: [(Double, String)] = [
        (10, "Max effort — no reps left"),
        (9.5, "Maybe 1 more rep, maybe not"),
        (9, "1 rep left in the tank"),
        (8.5, "1–2 reps left"),
        (8, "2 reps left"),
        (7.5, "2–3 reps left"),
        (7, "3 reps left"),
        (6.5, "3–4 reps left"),
        (6, "4+ reps left — moderate"),
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text(summary).font(.subheadline).foregroundStyle(Theme.textSecondary)
                Text(selection.cleanString)
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.accent)
                    .contentTransition(.numericText())
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(Self.options, id: \.0) { value, meaning in
                            Button { withAnimation { selection = value } } label: {
                                HStack {
                                    Text(value.cleanString).font(.headline).monospacedDigit().frame(width: 44, alignment: .leading)
                                    Text(meaning).font(.subheadline)
                                    Spacer()
                                    if selection == value { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
                                }
                                .padding(.horizontal, 14).padding(.vertical, 10)
                                .background(selection == value ? Theme.accent.opacity(0.15) : Theme.elevated,
                                            in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding()
            .background(Theme.card)
            .navigationTitle("Log Set RPE")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Clear") { rpe = nil; dismiss() }.tint(Theme.textSecondary)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { rpe = selection; dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .onAppear { selection = rpe ?? 8 }
    }
}
