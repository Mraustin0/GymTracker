---
artifact_contract: ce-unified-plan/v1
product_contract_source: ce-plan-bootstrap
execution: code
created: 2026-11-05
---

# Share PR Image

## Goal Capsule

- **Objective:** A user can post their personal record to any social or messaging app in one tap, as a branded on-device image, so GymTracker becomes the natural artifact of a gym win.
- **Means:** Reuse `PersonalRecord` data already computed in `Data/Stats.swift`. Render a `SwiftUI` card via `ImageRenderer` into a `UIImage`. Present `UIActivityViewController` (iOS system share sheet) so every installed destination appears — Photos, Instagram, Messages, Mail, Files.
- **Authority:** Scope locked by this plan. UX detail and copy are implementer-owned within scope.
- **Stop conditions:** Tapping share on any PR row in Me tab renders a 1024×1024 PNG and surfaces the iOS share sheet containing it, on iPhone 18 Pro simulator (iOS 27.2).

## Product Contract

### Summary

Add a one-tap share action to the Me tab's "Personal records" rows. Tapping composes an on-device branded image card (exercise name, weight × reps, date, GymTracker wordmark) and opens the iOS share sheet so the user can post it to any installed app or save to Photos. Pure on-device; no backend, no in-app community.

### Problem Frame

Users have no way to share their wins today. During earlier scoping (ce-brainstorm-equivalent in-chat), community features were explicitly ruled out as too heavy for the current app shape — one-tap native share was chosen instead because it earns the social surface area without a backend or moderation surface. A screenshot works today but looks like a receipt, not a win. A branded card gives GymTracker a presence on the user's feed.

### Requirements

- **R1** — The Me tab's "Personal records" section displays a share affordance on every PR row.
- **R2** — Tapping the share affordance renders a 1024×1024 PNG image card containing exercise name, lifted weight, rep count, achieved date, and a GymTracker wordmark.
- **R3** — The iOS system share sheet (`UIActivityViewController`) opens with the rendered image as its only activity item.
- **R4** — Rendered weight and unit label follow the user's current `units` setting (kg or lb).
- **R5** — Entire flow runs offline — no network calls, no third-party dependencies.
- **R6** — Cancelling the share sheet returns the user to Me tab unchanged.

### Acceptance Examples

- **AE1 · Save to Photos** — User has a PR of 100 kg × 5 on Bench Press. Opens Me tab → scrolls to PR section → taps the share icon on Bench Press row → iOS share sheet appears with a thumbnail of the branded card → taps "Save Image" → the 1024×1024 PNG lands in Photos.
- **AE2 · Units respected** — User flips "Weight units" to Pounds in Settings → shares the same Bench Press PR → card reads "220 lb × 5", not "100 kg × 5".
- **AE3 · Cancel** — User taps share → iOS share sheet opens → user swipes down to dismiss → Me tab is unchanged; no leftover modal, no error.
- **AE4 · Multiple PRs** — User has PRs on Bench Press and Deadlift. Each row has its own share icon; tapping one shares that PR only, not the whole list.

### Scope Boundaries

- **In scope**
  - Share affordance on `Me` tab PR rows.
  - Single square (1024×1024) image layout, dark theme matching app.
  - Weight unit honoring `@AppStorage("units")`.
- **Out of scope**
  - Share buttons on `ExerciseHistoryView` or on `History` tab's compact PR section (deferrable once the Me-tab flow lands).
  - 9:16 "story" variant or layout picker.
  - Trend sparkline, streak badge, or display-name decoration inside the card.
  - Deep-link preview, OpenGraph tags, or user profile page.
  - Analytics on share usage.

## Planning Contract

### Preservation

Product Contract unchanged; this plan is the first and only artifact.

### Key Technical Decisions

**KTD1 · `SwiftUI.ImageRenderer` over `UIGraphicsImageRenderer`** _(Governs R2)_
- **Chose:** `ImageRenderer(content: PRShareCard(...))` — hands a SwiftUI view to Apple's native renderer, returns a `UIImage` at the requested scale.
- **Over:** Manual `UIGraphicsImageRenderer` drawing, or `UIHostingController(rootView:).view.render(in:)`.
- **Why:** The card is already a SwiftUI composition using the existing `AppColors` and `Font.mono` tokens. `ImageRenderer` means zero drawing code and the card can be previewed in-app without a parallel code path. Project targets iOS 26, so API availability is not a concern.
- **Trade-off:** Fine-pixel control (sub-point positioning, blend modes) is harder — acceptable because the card layout is forgiving.

**KTD2 · `UIActivityViewController` via `UIViewControllerRepresentable`, not `ShareLink`** _(Governs R3, R6)_
- **Chose:** A thin `ShareSheet: UIViewControllerRepresentable` wrapper around `UIActivityViewController`.
- **Over:** SwiftUI's `ShareLink(item:)`.
- **Why:** `ShareLink` renders its own chrome and triggers the sheet eagerly on tap. The MeView PR row already has its own styled button, and we want to delay the sheet until the image has rendered (an `ImageRenderer` call that happens off-main). The representable keeps rendering and presentation ordered: render → set `shareImage` → `.sheet(item:)` fires. ~25 lines.
- **Trade-off:** One extra file — worth it for ordering and reuse at future call sites.

**KTD3 · Card uses the live `AppColors` + mono tokens; no bespoke palette** _(Governs R2)_
- **Chose:** Dark bg, white text, `Font.mono` for numbers — identical to the rest of the app.
- **Over:** A bright, high-saturation card tuned for IG virality.
- **Why:** User asked for a minimal share; consistent branding reads as "an artifact of the app" rather than marketing slop. Also halves design work.

### Technical Design

Rendering pipeline per tap:

```
PRRow share tap
    ↓
build PRShareCard(record:, units:, displayName:)
    ↓
ImageRenderer(content:)      // SwiftUI → UIImage, scale: 2
    ↓
@State shareImage: UIImage?  // set on main actor
    ↓
.sheet(item: $wrapped)       // UIImage wrapped in Identifiable shim
    ↓
ShareSheet(items: [image])   // UIViewControllerRepresentable
    ↓
UIActivityViewController     // system sheet; cancel → sheet dismisses → wrapper nil
```

`UIImage` isn't `Identifiable`, so `.sheet(item:)` needs a tiny wrapper (`ShareImageItem: Identifiable`) that holds the image.

The card's `PRShareCard` view is pure and testable — can be rendered in a Preview and a test without any state. ImageRenderer call itself is also test-friendly: build a `PersonalRecord` fixture, call renderer, assert `UIImage` non-nil and size 1024×1024.

### Assumptions

- iPhone 18 Pro simulator on iOS 27.2 reproduces iPhone + iOS 26 phone behavior for ImageRenderer and `UIActivityViewController`.
- `PersonalRecord` struct in `GymTracker/Data/Stats.swift` already carries `exercise: Exercise`, `weightKg: Double`, `reps: Int`, `achievedAt: Date` (verified during scoping).
- Instagram's 1080×1080 recommendation is approximated by 1024×1024 at `displayScale 2` (effective ≈2048 px) — acceptable.
- No entitlement work needed; share sheet and `ImageRenderer` require no capability.

## Implementation Units

### U1 · `PRShareCard` SwiftUI view

- **New file:** `GymTracker/Features/Me/PRShareCard.swift`.
- **Shape:**
  - `struct PRShareCard: View` with `let record: PersonalRecord`, `let units: WeightUnit`, `let displayName: String`.
  - Fixed `.frame(width: 1024, height: 1024)` dark-bg card.
  - Layout top→bottom: wordmark row ("GymTracker" + dumbbell SF Symbol), spacer, exercise name (large semibold), weight (huge mono, e.g., `100`), unit label (`kg`) + "× 5" (medium mono), spacer, date achieved in uppercase mono small type, optional display name footer when non-default.
- **Dependencies:** `Theme.swift`, `Data/Stats.swift`, `Data/WeightUnit.swift`.
- **Test:** none standalone — covered by U3's integration test via the renderer.

### U2 · `ShareSheet` UIViewControllerRepresentable

- **New file:** `GymTracker/Features/Me/ShareSheet.swift`.
- **Shape:** `struct ShareSheet: UIViewControllerRepresentable` with `let items: [Any]` and optional `onComplete: () -> Void`. `makeUIViewController` returns `UIActivityViewController(activityItems: items, applicationActivities: nil)` and wires `completionWithItemsHandler` to call `onComplete`.
- **Why representable:** we present it via `.sheet(item:)`, so it needs to be a SwiftUI view.
- **Test:** none — thin system wrapper.

### U3 · Wire share affordance into `MeView.PRRow`

- **Edit:** `GymTracker/Features/Me/MeView.swift`.
- **Changes:**
  1. Add `@State private var sharePayload: ShareImageItem?` at `MeView` level (see U4 for the shim).
  2. Pass an `onShare: (PersonalRecord) -> Void` closure down to `PRRow`.
  3. `PRRow` renders a trailing `Button { onShare(record) } label: { Image(systemName: "square.and.arrow.up") }` sized consistently with its current numeric block.
  4. `MeView.share(_ record: PersonalRecord)` composes `PRShareCard(record:, units:, displayName:)`, feeds it to `ImageRenderer`, pulls `.uiImage`, wraps in `ShareImageItem`, assigns to `sharePayload`.
  5. Attach `.sheet(item: $sharePayload)` presenting `ShareSheet(items: [payload.image])`.
- **Preserve:** Existing PR row layout (name + delta + numeric) stays — share button is added, nothing removed.

### U4 · `ShareImageItem` Identifiable shim

- **Add to:** `GymTracker/Features/Me/ShareSheet.swift` (same file as U2 — same concern).
- **Shape:** `struct ShareImageItem: Identifiable { let id = UUID(); let image: UIImage }`.
- **Why:** `.sheet(item:)` requires `Identifiable`; `UIImage` isn't.

### U5 · `ShareImageTests`

- **New file:** `GymTrackerTests/ShareImageTests.swift`.
- **Scenarios** (Swift Testing, `@Test` + `#expect`):
  - `rendersSquareImage` — build a `PersonalRecord` fixture, call the exact code path `MeView.share(_:)` would (extracted to a testable helper), assert returned `UIImage` size equals 1024×1024 (within rounding).
  - `respectsKgSetting` — same fixture, inject `units: .kg`, assert the rendered image's pixel count is non-zero (we can't OCR; this guards against renderer collapse).
  - `respectsLbSetting` — same but `units: .lb`.
  - `handlesEmptyDisplayName` — fixture with `displayName = ""`, assert render still returns an image.

## Verification Contract

- **Full test run:**
  `xcodebuild -scheme GymTracker -destination 'platform=iOS Simulator,id=148716E1-8B5A-4C6C-8CAA-2F5B418D5E39' test`
- **Fast build check:**
  `xcodebuild -scheme GymTracker -destination 'platform=iOS Simulator,id=148716E1-8B5A-4C6C-8CAA-2F5B418D5E39' build`
- **Manual smoke (required before close):**
  1. `xcrun simctl uninstall booted com.example.GymTracker` → fresh install → sign in via guest.
  2. Switch to kg. In Settings (Me tab) tap Clear history → close → use debug seeder OR add a real workout with Bench Press 100 kg × 5 and finish.
  3. Open Me tab → tap share on Bench Press PR → confirm share sheet opens with 1024×1024 image preview → "Save Image" → verify in Photos.
  4. Flip units to lb → re-open Me tab → re-share → verify card now shows `220 lb × 5`.

## Definition of Done

- [ ] Share button visible and tappable on every row in Me tab's Personal records section.
- [ ] Tap renders a 1024×1024 PNG of `PRShareCard` with exercise name, weight, reps, date, wordmark.
- [ ] Rendered image uses the current `@AppStorage("units")` value.
- [ ] iOS system share sheet opens with the image; Save to Photos succeeds.
- [ ] Cancelling the share sheet restores Me tab untouched.
- [ ] `ShareImageTests` pass; existing tests still green.
- [ ] No warnings introduced; no new SPM dependencies.
