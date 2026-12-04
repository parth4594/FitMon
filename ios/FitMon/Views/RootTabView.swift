import SwiftUI

struct RootTabView: View {
    @EnvironmentObject private var store: WorkoutStore
    @EnvironmentObject private var heartRate: HeartRateMonitor
    @State private var tab = 1
    @State private var showActive = false

    var body: some View {
        TabView(selection: $tab) {
            HomeView()
                .tabItem { Label("Home", systemImage: "house.fill") }.tag(0)
            WorkoutStartView(showActive: $showActive)
                .tabItem { Label("Workout", systemImage: "dumbbell.fill") }.tag(1)
            ExercisesLibraryView()
                .tabItem { Label("Exercises", systemImage: "list.bullet.rectangle") }.tag(2)
            ProfileView()
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }.tag(3)
        }
        .overlay(alignment: .bottom) {
            if store.active != nil && !showActive {
                activeWorkoutBanner
                    .padding(.horizontal, 12)
                    .padding(.bottom, 58) // sit just above the tab bar
            }
        }
        .fullScreenCover(isPresented: $showActive) {
            ActiveWorkoutView(isPresented: $showActive)
        }
        .onChange(of: store.active == nil) { _, finished in
            if finished { showActive = false }
        }
    }

    /// Minimised workout, Hevy-style: tap to jump back in.
    private var activeWorkoutBanner: some View {
        Button { showActive = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "figure.strengthtraining.traditional")
                    .foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.active?.title ?? "Workout").font(.subheadline.weight(.semibold))
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(store.active?.duration.clockString ?? "")
                            .font(.caption).monospacedDigit().foregroundStyle(Theme.textSecondary)
                    }
                }
                Spacer()
                if let bpm = heartRate.currentBPM {
                    Label("\(Int(bpm))", systemImage: "heart.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.heart)
                }
                Image(systemName: "chevron.up").foregroundStyle(Theme.textSecondary)
            }
            .padding(14)
            .background(Theme.elevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
