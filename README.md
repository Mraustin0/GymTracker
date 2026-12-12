# GymTracker — iOS

A minimal black & white gym logging app built natively with **SwiftUI + SwiftData**.  
Companion to [`gym_tracker`](https://github.com/Mraustin0/gym_tracker) — the same app rebuilt in Flutter.

---

## Screenshots

| Home | Workout | Exercise Picker | History |
|------|---------|-----------------|---------|
| ![Home](docs/screenshots/home.png) | ![Workout](docs/screenshots/workout.png) | ![Exercise Picker](docs/screenshots/exercise_picker.png) | ![History](docs/screenshots/history.png) |

## Features

- **Workout logging** — track sets (weight × reps) with a rest timer
- **Exercise library** — 100+ seeded exercises, filterable by muscle group and equipment; add your own
- **Activity heatmap** — GitHub-style calendar showing training frequency
- **HealthKit integration** — today's step count on the Home screen
- **History & Stats** — per-session detail view and personal records
- **Routines** — save and reuse exercise lineups

## Tech Stack

| Layer | Technology |
|---|---|
| UI | SwiftUI |
| Persistence | SwiftData |
| Health data | HealthKit |
| Notifications | UNUserNotificationCenter |
| Minimum target | iOS 17 |

## Project Structure

```
GymTracker/
├── GymTrackerApp.swift          Entry point + ModelContainer setup
├── ContentView.swift            Tab shell (Home / Workout / History / Me)
├── Theme.swift                  Color + typography tokens
├── Data/
│   ├── Models.swift             Exercise, WorkoutSession, SetEntry (SwiftData)
│   ├── WorkoutStore.swift       Active-session state
│   ├── Stats.swift              Streak, volume, PR calculations
│   ├── SeedExercises.swift      Seed data for first launch
│   ├── StepsService.swift       HealthKit step query
│   └── NotificationService.swift  Rest-timer notifications
└── Features/
    ├── Home/                    Dashboard + activity heatmap
    ├── Workout/                 Active workout sheet + exercise picker
    ├── History/                 Session list + detail
    └── Me/                      Settings, weight unit, rest timer prefs
```

## Running Locally

Requires Xcode 15+ and an iOS 17 simulator or device.

```bash
git clone https://github.com/Mraustin0/GymTracker.git
open GymTracker/GymTracker.xcodeproj
```

Hit **Run** — no extra dependencies or package fetching needed.

> HealthKit features require a physical device. Steps will show 0 on simulator.

## Flutter Version

Same product, different stack →  
**[Mraustin0/gym_tracker](https://github.com/Mraustin0/gym_tracker)** (Flutter + Drift + Riverpod)
