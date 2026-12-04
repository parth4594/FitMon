# FitMon iOS — workout tracker (prototype)

SwiftUI app for logging strength workouts straight into FitMon's Supabase, with live
heart rate from Apple Watch via Apple Health. Layout ideas borrowed from Hevy (set table,
auto rest timer, per-set RPE) but its own look: dark UI, mint accent.

## Run it in the Simulator

Requires Xcode 16+ (the project uses folder-synced groups, so new `.swift` files under
`ios/FitMon/` are picked up automatically — no project edits needed).

```bash
open ios/FitMon.xcodeproj           # then pick an iPhone simulator and press ⌘R
# or headless:
xcodebuild -project ios/FitMon.xcodeproj -scheme FitMon \
  -destination 'platform=iOS Simulator,name=iPhone 16' build
```

In the Simulator, heart rate is a **simulated feed** (rises when you tick a set, recovers
while you rest). On a real iPhone it reads Apple Watch heart-rate samples from Apple Health.
For second-by-second readings, start a *Traditional Strength Training* workout on the Watch;
a companion watchOS app is the planned next step.

## Connect Supabase (optional — app works offline without it)

1. Apply the SQL: `uv run python -m src.cli setup-db` (adds `utils/create_app_api.sql`:
   `raw.workout_heart_rate`, two columns, and the `fitmon_*` RPC functions).
2. In Supabase → Authentication → Users, add a user for the app.
3. `cp ios/FitMon/Config/Secrets.example.xcconfig ios/FitMon/Config/Secrets.xcconfig`
   and fill in host, anon key, and that user's email/password. The file is gitignored.

Writes go through `public.fitmon_log_workout(payload jsonb)`, which upserts into
`raw.workout_sessions` / `raw.sets` / `raw.workout_heart_rate` keyed on client-generated
UUIDs (`ON CONFLICT … DO UPDATE`), so a retried sync never duplicates anything. Only the
`authenticated` role can execute the functions. Workouts are saved on the phone first and
retried until Supabase confirms them.

## Exercise catalogue

`FitMon/Resources/exercises.json` holds every exercise in your Hevy + Strong history
(75 today) with muscle group, equipment and logging type. Regenerate after new exercises:

```bash
uv run python ios/scripts/build_exercise_catalog.py \
  --hevy .data/hevy_workouts.csv --strong .data/strong_workouts.csv
```

New names that reach `raw.exercises` through Hevy sync also show up in the app at launch
(`fitmon_exercise_catalog()`), and the PREVIOUS column comes from `fitmon_previous_sets()`.

## Layout

```
ios/FitMon/
  App/         FitMonApp (entry), Previews (Xcode canvas sample data)
  Models/      Exercise, Workout / LoggedExercise / WorkoutSet / HeartRateSample
  Services/    WorkoutStore, RestTimer, HeartRateMonitor (HealthKit + simulated),
               SupabaseService (PostgREST/GoTrue over URLSession), ExerciseCatalog, AppConfig
  Views/       Tabs: Home, Workout, Exercises, Profile; ActiveWorkout, ExerciseCard,
               SetRow, RPEPicker, RestTimerBar, ExercisePicker, FinishWorkout
  Theme/       Colours and shared components
  Config/      Base.xcconfig (+ your gitignored Secrets.xcconfig)
```
