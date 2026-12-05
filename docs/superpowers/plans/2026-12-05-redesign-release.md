# Subtrack 1.2 release plan

Spec: `docs/superpowers/specs/2026-12-05-redesign-design.md`

**Goal:** turn the `claude/redesign-spike` branch into a releasable 1.2 and merge it into `main`.

**Architecture:** the spike already lives in the real app. This plan is cleanup, release
safety and App Store material, done on the spike branch, then merged after the user approves.

Build: `xcodebuild -scheme subtrack -destination 'id=C2668A03-342C-4F34-B550-0AE868C56DE3' build`
Tests: the same destination with `test`.

## Task 1: Remove dead code
- [ ] Delete `FormSegments`, `SubscriptionOptionsCard` and `FormMetrics` from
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
- [ ] Add `SubtrackSchemaV1` (`VersionedSchema`, the current model) and
      `SubtrackMigrationPlan`. Use them in `subtrackApp.modelContainer`.
- [ ] Bump `MARKETING_VERSION` to 1.2 and `CURRENT_PROJECT_VERSION` to 8 (app target).
- [ ] Check that `PrivacyInfo.xcprivacy` is still accurate (UserDefaults CA92.1, nothing collected).
- [ ] Run all tests. Commit.

## Task 5: Visual checks (simulator)
- [ ] Light mode: home, add (both steps), edit.
- [ ] iPhone SE size: edit at half height, chips row width.
- [ ] Largest Dynamic Type sizes: chips row, home cards.
- [ ] Fix what breaks. Commit.

## Task 6: App Store material
- [ ] Static privacy and support page (`AppStore/legal-site/`) ready for Vercel.
      **Needs the user's OK before going live.**
- [ ] New screenshots (6.9" / 6.5") from the simulator with clean sample data.
- [ ] "What's New" text in English and Turkish.

## Task 7: Merge and submit (user)
- [ ] User reviews the spec and the branch, then approves the merge into `main`.
- [ ] User archives and uploads, updates the privacy URL, screenshots and What's New
      in App Store Connect, and submits.
