# Subtrack 1.2 release plan

Spec: `docs/superpowers/specs/2026-12-05-redesign-design.md`

**Goal:** turn the `claude/redesign-spike` branch into a releasable 1.2 and merge it into `main`.

**Architecture:** the spike already lives in the real app. This plan is cleanup, release
safety and App Store material, done on the spike branch, then merged after the user approves.

Build: `xcodebuild -scheme subtrack -destination 'id=C2668A03-342C-4F34-B550-0AE868C56DE3' build`
Tests: the same destination with `test`.

## Task 1: Remove dead code
- [x] Delete `FormSegments`, `SubscriptionOptionsCard` and `FormMetrics` from
      `SubscriptionForm.swift` if nothing references them (`grep` first).
- [ ] Delete unused strings in `AppLanguageOption.swift` only if nothing references them.
- [ ] Build and commit.

## Task 2: Accessibility
- [ ] Turn the card row in `ContentView` into a `Button` (it is an `onTapGesture` now),
      so VoiceOver announces it as a button.
- [ ] Add labels to the ✕ / ‹ buttons (`SheetTopBar`) and the pencil buttons (`editHint`).
- [ ] Let the chips row wrap or scroll at accessibility text sizes.
- [ ] Build and commit.

## Task 3: Unsaved changes on edit
- [ ] In `SubscriptionDetailView`, compare the edited values with the stored ones.
- [ ] If anything differs, ✕ asks "Discard changes?" and swipe-to-dismiss is disabled.
- [ ] Build and commit.

## Task 4: Release safety
- [x] ~~Add `SubtrackSchemaV1` and `SubtrackMigrationPlan`.~~ **Skipped on purpose:** the
      schema shipped in 1.1 is not in git history, so a V1 written now might not match the
      store on users' devices and could stop it from opening. 1.2 keeps every column, so
      SwiftData's automatic lightweight migration is enough. Add versioning with the first
      real schema change, starting from the 1.2 model.
- [x] Bump `MARKETING_VERSION` to 1.2 and `CURRENT_PROJECT_VERSION` to 8 (app target).
- [x] Check that `PrivacyInfo.xcprivacy` is still accurate (UserDefaults CA92.1, nothing collected).
- [x] Run all tests (35 passed). Commit.

## Task 5: Visual checks (simulator)
- [x] Light mode: home, add (both steps), edit.
- [x] iPhone SE size: half height hid the chips and delete button, so add/edit sheets now
      open at a `FormSheetDetent` (half height, at least 480 pt on small screens).
- [x] Largest Dynamic Type sizes: chips row, home cards.
- [x] Fix what breaks. Commit.

## Task 6: App Store material
- [x] Static privacy and support page (`AppStore/legal-site/`) ready for Vercel.
      **Needs the user's OK before going live.**
- [x] New screenshots (6.9", 1320×2868) in `AppStore/screenshots/{en-US,tr-TR}`, taken on
      iPhone 18 Pro Max with the debug-only `-screenshotSeed` launch argument.
- [x] "What's New" text in English and Turkish (`AppStore/whats-new.md`).

## Task 7: Merge and submit (user)
- [ ] User reviews the spec and the branch, then approves the merge into `main`.
- [ ] User archives and uploads, updates the privacy URL, screenshots and What's New
      in App Store Connect, and submits.
