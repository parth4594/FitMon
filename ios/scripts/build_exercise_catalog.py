"""Build ios/FitMon/Resources/exercises.json from the local Hevy + Strong CSV exports.

The catalogue is the set of distinct exercise names the user has ever logged
(the same names that ingestion wrote to raw.exercises), annotated with muscle
group / equipment / logging type. No workout history is written to the file
(.data/ is gitignored for a reason): the app reads previous sets from Supabase
via public.fitmon_previous_sets().

Usage (from the repo root):
    uv run python ios/scripts/build_exercise_catalog.py \
        --hevy .data/hevy_workouts.csv --strong .data/strong_workouts.csv
"""

import argparse
import csv
import json
from pathlib import Path

# name -> (primary muscle group, equipment, type)
# type: weight_reps | bodyweight_reps | duration | cardio
META = {
    "Abs Extension": ("Abs", "Machine", "weight_reps"),
    "Ankle Touch": ("Abs", "None", "bodyweight_reps"),
    "Back Extension (Machine)": ("Lower Back", "Machine", "weight_reps"),
    "Bench Press (Dumbbell)": ("Chest", "Dumbbell", "weight_reps"),
    "Bench Press (Smith Machine)": ("Chest", "Smith Machine", "weight_reps"),
    "Bent Over Row (Barbell)": ("Upper Back", "Barbell", "weight_reps"),
    "Bent Over Row - Underhand (Barbell)": ("Upper Back", "Barbell", "weight_reps"),
    "Bicep Curl (Cable)": ("Biceps", "Cable", "weight_reps"),
    "Bicep Curl (Dumbbell)": ("Biceps", "Dumbbell", "weight_reps"),
    "Calf Press on Leg Press": ("Calves", "Machine", "weight_reps"),
    "Chest Fly": ("Chest", "Machine", "weight_reps"),
    "Chest Fly (Band)": ("Chest", "Band", "weight_reps"),
    "Chest Fly (Machine)": ("Chest", "Machine", "weight_reps"),
    "Chest Press (Machine)": ("Chest", "Machine", "weight_reps"),
    "Close Grip Push-up": ("Triceps", "None", "bodyweight_reps"),
    "Crunch (Machine)": ("Abs", "Machine", "weight_reps"),
    "Crunch (Stability Ball)": ("Abs", "Other", "bodyweight_reps"),
    "Cycling": ("Cardio", "Machine", "cardio"),
    "Deadlift (Barbell)": ("Hamstrings", "Barbell", "weight_reps"),
    "Dumbbell Seated Fly": ("Chest", "Dumbbell", "weight_reps"),
    "Dumbbell Z Press": ("Shoulders", "Dumbbell", "weight_reps"),
    "Face Pull": ("Shoulders", "Cable", "weight_reps"),
    "Face Pull (Cable)": ("Shoulders", "Cable", "weight_reps"),
    "Face Pull TRX": ("Shoulders", "Suspension", "bodyweight_reps"),
    "Flat Leg Raise": ("Abs", "None", "bodyweight_reps"),
    "Front Raise (Cable)": ("Shoulders", "Cable", "weight_reps"),
    "Front Raise (Dumbbell)": ("Shoulders", "Dumbbell", "weight_reps"),
    "Front Raise (Plate)": ("Shoulders", "Plate", "weight_reps"),
    "Hammer Curl (Band)": ("Biceps", "Band", "weight_reps"),
    "Hammer Curl (Dumbbell)": ("Biceps", "Dumbbell", "weight_reps"),
    "Hanging Knee Raise": ("Abs", "None", "bodyweight_reps"),
    "Hip Thrust (Machine)": ("Glutes", "Machine", "weight_reps"),
    "Hip thrust": ("Glutes", "Machine", "weight_reps"),
    "Incline Bench Press (Smith Machine)": ("Chest", "Smith Machine", "weight_reps"),
    "Incline Push-up": ("Chest", "None", "bodyweight_reps"),
    "Lat Pulldown (Cable)": ("Lats", "Cable", "weight_reps"),
    "Lat Pulldown (Machine)": ("Lats", "Machine", "weight_reps"),
    "Lateral Raise (Cable)": ("Shoulders", "Cable", "weight_reps"),
    "Lateral Raise (Dumbbell)": ("Shoulders", "Dumbbell", "weight_reps"),
    "Leg Extension (Machine)": ("Quadriceps", "Machine", "weight_reps"),
    "Leg Press Horizontal (Machine)": ("Quadriceps", "Machine", "weight_reps"),
    "Overhead Triceps Extension (Cable)": ("Triceps", "Cable", "weight_reps"),
    "Pendlay Row (Barbell)": ("Upper Back", "Barbell", "weight_reps"),
    "Plank": ("Abs", "None", "duration"),
    "Pull Up": ("Lats", "None", "bodyweight_reps"),
    "Pull Up (Band)": ("Lats", "Band", "bodyweight_reps"),
    "Push Up": ("Chest", "None", "bodyweight_reps"),
    "Reverse Bicep Curl": ("Forearms", "Cable", "weight_reps"),
    "Reverse Crunch": ("Abs", "None", "bodyweight_reps"),
    "Reverse Curl (Barbell)": ("Forearms", "Barbell", "weight_reps"),
    "Reverse Fly (Machine)": ("Shoulders", "Machine", "weight_reps"),
    "Rotator": ("Shoulders", "Machine", "weight_reps"),
    "Running (Treadmill)": ("Cardio", "Machine", "cardio"),
    "Russian Twist": ("Abs", "None", "bodyweight_reps"),
    "Seated Leg Curl (Machine)": ("Hamstrings", "Machine", "weight_reps"),
    "Seated Leg Press (Machine)": ("Quadriceps", "Machine", "weight_reps"),
    "Seated Row (Cable)": ("Upper Back", "Cable", "weight_reps"),
    "Seated Row (Machine)": ("Upper Back", "Machine", "weight_reps"),
    "Shoulder Press (Plate Loaded)": ("Shoulders", "Machine", "weight_reps"),
    "Single Arm Lateral Raise (Cable)": ("Shoulders", "Cable", "weight_reps"),
    "Skullcrusher (Dumbbell)": ("Triceps", "Dumbbell", "weight_reps"),
    "Squat (Bodyweight)": ("Quadriceps", "None", "bodyweight_reps"),
    "Squat (Dumbbell)": ("Quadriceps", "Dumbbell", "weight_reps"),
    "Squat (Smith Machine)": ("Quadriceps", "Smith Machine", "weight_reps"),
    "Superman": ("Lower Back", "None", "bodyweight_reps"),
    "TRX Narrow Row": ("Upper Back", "Suspension", "bodyweight_reps"),
    "Torso Rotation": ("Abs", "Machine", "weight_reps"),
    "Tricep Dips Bench": ("Triceps", "None", "bodyweight_reps"),
    "Triceps Extension": ("Triceps", "Machine", "weight_reps"),
    "Triceps Extension (Cable)": ("Triceps", "Cable", "weight_reps"),
    "Triceps Extension (Dumbbell)": ("Triceps", "Dumbbell", "weight_reps"),
    "Triceps Pushdown": ("Triceps", "Cable", "weight_reps"),
    "Triceps Pushdown (Cable - Straight Bar)": ("Triceps", "Cable", "weight_reps"),
    "Wide Grip Pull Up": ("Lats", "None", "bodyweight_reps"),
    "Wide Pull Up": ("Lats", "None", "bodyweight_reps"),
}


def load_exercise_names(hevy: Path, strong: Path) -> set[str]:
    names: set[str] = set()
    with hevy.open(encoding="utf-8-sig") as fh:
        names.update(row["exercise_title"].strip() for row in csv.DictReader(fh))
    with strong.open(encoding="utf-8-sig") as fh:
        names.update(row["Name der Übung"].strip() for row in csv.DictReader(fh))
    names.discard("")
    return names


def build(hevy: Path, strong: Path) -> list[dict]:
    catalog = []
    for name in sorted(load_exercise_names(hevy, strong), key=str.lower):
        muscle, equipment, kind = META.get(name, ("Other", "Other", "weight_reps"))
        catalog.append({"name": name, "muscleGroup": muscle, "equipment": equipment, "type": kind})
    return catalog


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--hevy", type=Path, required=True)
    parser.add_argument("--strong", type=Path, required=True)
    parser.add_argument(
        "--out",
        type=Path,
        default=Path(__file__).resolve().parent.parent / "FitMon" / "Resources" / "exercises.json",
    )
    args = parser.parse_args()
    catalog = build(args.hevy, args.strong)
    args.out.write_text(json.dumps(catalog, indent=1, ensure_ascii=False) + "\n")
    print(f"wrote {len(catalog)} exercises to {args.out}")


if __name__ == "__main__":
    main()
