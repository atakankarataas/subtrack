# Subtrack 1.2 redesign: design

Date: 2026-12-05 · Branch: `claude/redesign-spike` · Status: spike approved by the user, needs a final review of this doc

## Intent

The user disliked the 1.1 interface and wanted a fresh one. The redesign was worked out
on the simulator, screen by screen, with the user reacting to each step. This document
records what came out of that, so it can be cleaned up and released as 1.2.

**Goal:** ship the spike's look and flows as 1.2 without losing existing users' data.

**Non-goals:** new features beyond what the spike has. Cloud sync. New currencies. A
String Catalog or Swift 6 migration (later).

**Anti-goals (things the user rejected):**
- Colors taken from brand icons on cards or sheets. They make the theme meaningless.
  The one exception: a faint glow behind the icon in the add/edit header.
- A custom number keypad.
- Text Cancel/Done buttons in sheet headers.
- Any colored or boxed card around the name and price.
- A two-column header (icon on the left, name and price on the right). It looked
  crooked and cramped.

## What the user decided

### Home
- Large monthly average, then yearly total and active count.
- Exchange rates (USD/EUR/GBP → display currency) sit right under the totals, so a
  long list never hides them.
- Search field, then the list grouped by due date: "Next 3 days", "This week",
  "Later". Empty groups are hidden.
- Centered "Add" capsule. Cards scrolling under it fade into the background.
- Swipe left on a card to reveal delete. Dragging up or down from a card scrolls the list.

### Add sheet (opens at half height)
1. **Service step:** a ✕ button and title, a search field, and a 4-column grid of
   popular services with "Other" first. If the typed name doesn't match a service,
   an "Add “x”" row appears.
2. **Details step:** same layout as edit. The keyboard opens on the price field (or on
   the name for "Other"). ‹ goes back, ✕ closes, and a solid "Add" button sits at the bottom.

### Edit sheet (opens at half height)
- ✕ and title at the top, with padding under the drag indicator.
- Centered header: a large icon with a faint glow, the name with a pencil, the price
  with a pencil (sized to the value, not the placeholder), then the renewal line.
- A chips row: period (menu) · next payment (date sheet) · reminders (multi-toggle menu).
  These replace a full options form.
- A light "Delete subscription" text button. A solid "Save" button at the bottom.
- Everything fits at half height on iPhone 17.

## Approaches considered

1. **Merge the spike branch as-is after cleanup (chosen).** The spike already runs in
   the real app with the real data model. It needs dead-code removal, accessibility
   work, and release safety (schema versioning, unsaved-changes prompt).
2. **Rebuild the screens fresh on main from this doc.** Cleaner history, but it repeats
   work the user already approved screen by screen, and it risks drifting from what
   they saw.
3. **Ship 1.1 fixes only and keep the redesign for later.** Throws away the work the
   user asked for.

## Constraints

- 1.1 is live. The persisted `Subscription` schema must keep its existing columns
  (`emoji`, `colorHex`, `notifyDay*` stay). Add a `VersionedSchema` and migration plan
  now, so future changes have a base.
- Version 1.2, build 8 or higher.
- The privacy label stays "Data Not Collected". Service names are sent to Apple's
  iTunes Search API to find icons (it can be turned off in Settings). Currency codes
  are sent to frankfurter.dev for rates. Neither request carries an identifier or is
  kept by us. The privacy policy must say this.
- The privacy policy URL in App Store Connect currently returns 404 and must be
  replaced before submission.

## Left to the builder

- How unsaved-changes confirmation looks (a confirmation dialog on ✕ when values differ).
- Accessibility labels for the icon-only buttons.
- Dynamic Type behavior of the chips row (allow wrapping or scrolling at large sizes).
