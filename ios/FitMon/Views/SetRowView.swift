import SwiftUI

/// One row of the set table: SET | PREVIOUS | KG | REPS | RPE | ✓
struct SetRowView: View {
    let number: String
    @Binding var set: WorkoutSet
    let previous: PreviousSet?
    let showWeight: Bool
    let onToggle: () -> Void
    let onDelete: () -> Void
    @State private var showRPE = false

    var body: some View {
        HStack(spacing: 6) {
            setTypeMenu
            Button {
                // Tap PREVIOUS to copy it into the row.
                set.weightKg = previous?.weightKg ?? set.weightKg
                set.reps = previous?.reps ?? set.reps
            } label: {
                Text(previous?.label ?? "—")
                    .font(.footnote).foregroundStyle(Theme.textTertiary)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            if showWeight {
                numberField(value: $set.weightKg, placeholder: previous?.weightKg.map(\.cleanString), decimal: true)
                    .frame(width: 58)
            }
            numberField(value: repsBinding, placeholder: previous?.reps.map { Double($0).cleanString }, decimal: false)
                .frame(width: 50)
            Button { showRPE = true } label: {
                Text(set.rpe.map(\.cleanString) ?? "RPE")
                    .font(.footnote.weight(set.rpe == nil ? .regular : .semibold))
                    .foregroundStyle(set.rpe == nil ? Theme.textTertiary : Theme.textPrimary)
                    .frame(width: 42, height: 32)
                    .background(fieldBackground, in: RoundedRectangle(cornerRadius: 7))
            }
            .buttonStyle(.plain)
            Button(action: onToggle) {
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(set.isCompleted ? .black : Theme.textSecondary)
                    .frame(width: 34, height: 32)
                    .background(set.isCompleted ? Theme.accent : Theme.elevated, in: RoundedRectangle(cornerRadius: 7))
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.success, trigger: set.isCompleted)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 4)
        .background(set.isCompleted ? Theme.accent.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 8))
        .contextMenu {
            Button("Delete Set", systemImage: "trash", role: .destructive, action: onDelete)
        }
        .sheet(isPresented: $showRPE) {
            RPEPickerSheet(rpe: $set.rpe, summary: "\(set.weightKg.map { "\($0.cleanString) kg × " } ?? "")\(set.reps.map(String.init) ?? "–") reps")
                .presentationDetents([.medium, .large])
        }
    }

    private var fieldBackground: Color { set.isCompleted ? .clear : Theme.elevated }

    private var setTypeMenu: some View {
        Menu {
            ForEach(SetType.allCases, id: \.self) { type in
                Button { set.type = type } label: {
                    if set.type == type {
                        Label(type.title, systemImage: "checkmark")
                    } else {
                        Text(type.title)
                    }
                }
            }
        } label: {
            Text(number)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Theme.color(for: set.type))
                .frame(width: 34, height: 32)
                .background(fieldBackground, in: RoundedRectangle(cornerRadius: 7))
        }
    }

    private var repsBinding: Binding<Double?> {
        Binding(get: { set.reps.map(Double.init) }, set: { set.reps = $0.map { Int($0) } })
    }

    private func numberField(value: Binding<Double?>, placeholder: String?, decimal: Bool) -> some View {
        TextField(
            "",
            value: value,
            format: .number.precision(.fractionLength(0...2)),
            prompt: Text(placeholder ?? "–").foregroundStyle(Theme.textTertiary)
        )
        .keyboardType(decimal ? .decimalPad : .numberPad)
        .multilineTextAlignment(.center)
        .font(.subheadline.weight(.semibold))
        .monospacedDigit()
        .frame(height: 32)
        .background(fieldBackground, in: RoundedRectangle(cornerRadius: 7))
    }
}
