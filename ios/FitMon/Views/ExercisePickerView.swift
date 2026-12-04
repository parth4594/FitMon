import SwiftUI

/// Search + muscle/equipment filters + multi-select, then "Add N exercises".
struct ExercisePickerView: View {
    let onAdd: ([Exercise]) -> Void
    @EnvironmentObject private var catalog: ExerciseCatalog
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var muscle: String?
    @State private var equipment: String?
    @State private var selected: [Exercise] = []

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filters
                List {
                    ForEach(catalog.filtered(search: search, muscle: muscle, equipment: equipment)) { exercise in
                        row(exercise)
                            .listRowBackground(selected.contains(exercise) ? Theme.accent.opacity(0.12) : Theme.background)
                            .listRowSeparatorTint(Theme.separator)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
            .background(Theme.background)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search exercise")
            .navigationTitle("Add Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                if !selected.isEmpty {
                    Button {
                        onAdd(selected)
                        dismiss()
                    } label: {
                        Text("Add \(selected.count) exercise\(selected.count == 1 ? "" : "s")")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.borderedProminent)
                    .foregroundStyle(.black)
                    .padding(.horizontal).padding(.bottom, 8)
                }
            }
        }
    }

    private var filters: some View {
        HStack(spacing: 10) {
            filterMenu(title: muscle ?? "All Muscles", options: catalog.muscleGroups, selection: $muscle)
            filterMenu(title: equipment ?? "All Equipment", options: catalog.equipment, selection: $equipment)
        }
        .padding(.horizontal).padding(.vertical, 8)
    }

    private func filterMenu(title: String, options: [String], selection: Binding<String?>) -> some View {
        Menu {
            Button("All") { selection.wrappedValue = nil }
            ForEach(options, id: \.self) { option in Button(option) { selection.wrappedValue = option } }
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(selection.wrappedValue == nil ? Theme.elevated : Theme.accent.opacity(0.2),
                            in: RoundedRectangle(cornerRadius: 9))
                .foregroundStyle(selection.wrappedValue == nil ? Theme.textPrimary : Theme.accent)
        }
    }

    private func row(_ exercise: Exercise) -> some View {
        Button {
            if let i = selected.firstIndex(of: exercise) { selected.remove(at: i) } else { selected.append(exercise) }
        } label: {
            HStack(spacing: 12) {
                ZStack(alignment: .leading) {
                    if selected.contains(exercise) {
                        Capsule().fill(Theme.accent).frame(width: 4, height: 40).offset(x: -10)
                    }
                    ExerciseAvatar(exercise: exercise)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name).font(.body.weight(.medium))
                    Text("\(exercise.muscleGroup) · \(exercise.equipment)").font(.caption).foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                if let last = catalog.previous[exercise.name]?.first {
                    Text(last.label).font(.caption).foregroundStyle(Theme.textTertiary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
