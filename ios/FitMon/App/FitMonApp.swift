import SwiftUI

@main
struct FitMonApp: App {
    @StateObject private var catalog = ExerciseCatalog()
    @StateObject private var store = WorkoutStore()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(catalog)
                .environmentObject(store)
                .environmentObject(store.heartRate)
                .environmentObject(store.restTimer)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .task {
                    await store.heartRate.requestAuthorization()
                    await catalog.refresh(using: store.service)
                    await store.syncPending()
                }
        }
    }
}
