let muscleGroups = ["Chest", "Back", "Legs", "Shoulders", "Arms", "Core"]

let equipmentTypes = ["Barbell", "Dumbbell", "EZ Bar", "Cable", "Machine", "Bodyweight"]

/// Starter exercise library: name, muscle, equipment.
let seedExercises: [(String, String, String)] = [
    // Chest
    ("Bench Press", "Chest", "Barbell"),
    ("Incline DB Press", "Chest", "Dumbbell"),
    ("Dumbbell Fly", "Chest", "Dumbbell"),
    ("Push-up", "Chest", "Bodyweight"),
    ("Chest Dip", "Chest", "Bodyweight"),

    // Back
    ("Pull-up", "Back", "Bodyweight"),
    ("Lat Pulldown", "Back", "Cable"),
    ("Barbell Row", "Back", "Barbell"),
    ("Seated Cable Row", "Back", "Cable"),

    // Legs
    ("Back Squat", "Legs", "Barbell"),
    ("Front Squat", "Legs", "Barbell"),
    ("Deadlift", "Legs", "Barbell"),
    ("Romanian Deadlift", "Legs", "Barbell"),
    ("Leg Press", "Legs", "Machine"),
    ("Walking Lunge", "Legs", "Dumbbell"),
    ("Leg Curl", "Legs", "Machine"),
    ("Calf Raise", "Legs", "Machine"),

    // Shoulders
    ("Overhead Press", "Shoulders", "Barbell"),
    ("DB Shoulder Press", "Shoulders", "Dumbbell"),
    ("Lateral Raise", "Shoulders", "Dumbbell"),
    ("Face Pull", "Shoulders", "Cable"),

    // Arms
    ("Bicep Curl", "Arms", "Dumbbell"),
    ("Hammer Curl", "Arms", "Dumbbell"),
    ("Triceps Pushdown", "Arms", "Cable"),
    ("Skull Crusher", "Arms", "EZ Bar"),

    // Core
    ("Plank", "Core", "Bodyweight"),
    ("Hanging Leg Raise", "Core", "Bodyweight"),
]
