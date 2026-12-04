.
├── CLAUDE.md
├── Makefile
├── README.md
├── docs
│   ├── architecture.md
│   └── structure.md
├── ios
│   ├── FitMon
│   │   ├── App
│   │   │   ├── FitMonApp.swift
│   │   │   └── Previews.swift
│   │   ├── Config
│   │   │   ├── Base.xcconfig
│   │   │   └── Secrets.example.xcconfig
│   │   ├── FitMon.entitlements
│   │   ├── Info.plist
│   │   ├── Models
│   │   │   ├── Exercise.swift
│   │   │   └── Workout.swift
│   │   ├── Resources
│   │   │   ├── Assets.xcassets
│   │   │   │   ├── AccentColor.colorset
│   │   │   │   │   └── Contents.json
│   │   │   │   ├── AppIcon.appiconset
│   │   │   │   │   └── Contents.json
│   │   │   │   ├── Contents.json
│   │   │   │   └── LaunchBackground.colorset
│   │   │   │       └── Contents.json
│   │   │   └── exercises.json
│   │   ├── Services
│   │   │   ├── AppConfig.swift
│   │   │   ├── ExerciseCatalog.swift
│   │   │   ├── HeartRateMonitor.swift
│   │   │   ├── RestTimer.swift
│   │   │   ├── SupabaseService.swift
│   │   │   └── WorkoutStore.swift
│   │   ├── Theme
│   │   │   └── Theme.swift
│   │   └── Views
│   │       ├── ActiveWorkoutView.swift
│   │       ├── ExerciseCardView.swift
│   │       ├── ExercisePickerView.swift
│   │       ├── ExercisesLibraryView.swift
│   │       ├── FinishWorkoutView.swift
│   │       ├── HomeView.swift
│   │       ├── ProfileView.swift
│   │       ├── RPEPickerSheet.swift
│   │       ├── RestTimerBar.swift
│   │       ├── RootTabView.swift
│   │       ├── SetRowView.swift
│   │       └── WorkoutStartView.swift
│   ├── FitMon.xcodeproj
│   │   ├── project.pbxproj
│   │   └── xcshareddata
│   │       └── xcschemes
│   │           └── FitMon.xcscheme
│   ├── README.md
│   └── scripts
│       └── build_exercise_catalog.py
├── launchd
│   ├── com.fitmon.pipeline-health-check.plist
│   └── com.fitmon.sync-hevy.plist
├── pyproject.toml
├── scripts
│   ├── run_pipeline_health_check.sh
│   └── run_sync_hevy_cron.sh
├── src
│   ├── cli.py
│   ├── config
│   │   ├── __init__.py
│   │   ├── logging_config.py
│   │   └── settings.py
│   ├── db
│   │   ├── __init__.py
│   │   └── postgres.py
│   ├── ingestion
│   │   ├── column_maps
│   │   │   ├── hevy
│   │   │   │   └── en.yaml
│   │   │   └── strong
│   │   │       ├── de.yaml
│   │   │       └── en.yaml
│   │   ├── hevy_api_client.py
│   │   ├── ingest_apple_health_data.py
│   │   ├── ingest_hevy_api.py
│   │   ├── ingest_workout_csv.py
│   │   └── sources
│   │       ├── __init__.py
│   │       ├── base.py
│   │       ├── hevy.py
│   │       └── strong.py
│   ├── models.py
│   ├── notifications
│   │   └── email_sender.py
│   ├── pipeline.py
│   └── services
│       └── notification_formatting.py
├── tests
│   └── unit
│       ├── test_backfill_hevy_workout_ids.py
│       ├── test_ingest_hevy_api.py
│       ├── test_ingest_workout_csv.py
│       ├── test_notification_formatting.py
│       └── test_pipeline.py
├── utils
│   ├── backfill_hevy_workout_ids.py
│   ├── create_app_api.sql
│   ├── create_meta_tables.sql
│   └── create_raw_tables.sql
└── uv.lock
