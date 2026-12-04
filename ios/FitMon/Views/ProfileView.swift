import SwiftUI

/// Settings and connection status: Apple Health / Watch, Supabase sync, rest default.
struct ProfileView: View {
    @EnvironmentObject private var store: WorkoutStore
    @EnvironmentObject private var heartRate: HeartRateMonitor
    @EnvironmentObject private var catalog: ExerciseCatalog
    @State private var syncing = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Heart rate") {
                    LabeledContent("Source", value: heartRate.mode.rawValue)
                    LabeledContent("Apple Health access", value: authorizationText)
                    if heartRate.mode == .healthKit {
                        Button("Request Apple Health access") { Task { await heartRate.requestAuthorization() } }
                    } else {
                        Text("Running in the Simulator, so heart rate is a simulated feed that reacts to your sets.")
                            .font(.footnote).foregroundStyle(Theme.textSecondary)
                    }
                }
                Section("Supabase") {
                    LabeledContent("Status", value: store.service.isConfigured ? "Configured" : "Not configured")
                    LabeledContent("Waiting to sync", value: "\(store.pendingCount)")
                    if let error = store.lastSyncError {
                        Text(error).font(.footnote).foregroundStyle(Theme.failure)
                    }
                    Button {
                        syncing = true
                        Task {
                            await store.syncPending()
                            await catalog.refresh(using: store.service)
                            syncing = false
                        }
                    } label: {
                        HStack { Text("Sync now"); if syncing { Spacer(); ProgressView() } }
                    }
                    .disabled(syncing || !store.service.isConfigured)
                }
                Section("Workout") {
                    Picker("Default rest timer", selection: $store.defaultRestSeconds) {
                        ForEach([30, 60, 90, 120, 150, 180, 240], id: \.self) { Text(TimeInterval($0).clockString).tag($0) }
                    }
                    LabeledContent("Exercises in catalogue", value: "\(catalog.exercises.count)")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Profile")
        }
    }

    private var authorizationText: String {
        switch heartRate.authorization {
        case .unknown: return "Not requested"
        case .authorized: return "Requested"
        case .denied: return "Denied"
        case .unavailable: return "Unavailable"
        }
    }
}
