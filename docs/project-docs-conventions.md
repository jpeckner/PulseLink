# Project docs conventions

A portable set of conventions for planning a project with Claude and
keeping its documentation alive: the build plan, Claude's instructions,
milestones, the learning log, the test plan, the architecture doc, the
README, the writing style, and license headers. Give this file to Claude in
another project and ask it to apply it.

## Instructions for Claude

When asked to apply this guide to a project:

1. Create the documents below that the project doesn't have yet, starting
   with the build plan and `CLAUDE.md`. Ask the user for what only they
   know: their background, the project's goals, constraints and milestones.
2. Keep each document current in the same change that makes it stale, not
   in a later cleanup.
3. Follow the writing style below in every document, comment and commit
   message.

## The build plan: the source of truth

One Markdown file holds the plan, such as
`<Project> Build Plan.md` at the repository root. Its sections:

1. **Instructions for Claude** (see below).
2. **Project overview:** what it is, who it's for, and what it isn't (for
   example "a learning and portfolio app, not a medical device").
3. **Tech stack and architecture:** a table of layers and choices, each
   with a note on why; the app's layers, top to bottom.
4. **Feature scope:** the MVP, then nice-to-haves, then stretch goals in
   priority order.
5. **Milestones** (see below).
6. **Domain details:** the technical specifics the project depends on (for
   a Bluetooth app, the GATT services, packet formats and reliability
   rules).
7. **Testing, CI and docs:** what's tested how, what CI runs, which docs
   exist.
8. **Setup checklist and open questions:** decisions still pending, marked
   as decided once they are.

### Instructions for Claude

The plan's first section tells Claude how to work on the project:

- **About the user:** their background and what they want from the
  project (learning a framework, a portfolio piece, shipping a product).
  This sets how much Claude explains.
- **How to work:**
  - Start each milestone by restating its goal and listing the files to
    create or change; wait for a go-ahead before large changes.
  - Explain new concepts by comparing them to what the user already knows
    (for a native developer learning Flutter: SwiftUI and Jetpack Compose).
  - Keep changes small enough to run and check on a device.
  - When there's a real design choice (a package, a state approach, an API
    shape), give two options with trade-offs and a recommendation.
  - Say when something needs a physical device, IDE setup or a permission
    change.
- **Constraints:** what never to do (make medical claims, rely on package
  versions from memory instead of checking), and the project's coding
  rules, such as "no assertions", error handling, threading, localization
  and release-build rules.

### `CLAUDE.md`, kept in sync

`CLAUDE.md` at the repository root points to the build plan's instructions
as the source of truth, then repeats the rules that apply to every change,
expanded with examples. Because the rules live in two places:

- Change both in the same commit.
- Say so at the top of `CLAUDE.md` ("keep the two in sync").
- Check they match before merging; compare with lines flattened, since
  rewrapping makes identical text look different.

## Milestones

- **Numbered, each ending in something runnable on a device and a
  commit,** with a "Done when:" line saying exactly what proves it's done:
  > 3. **Real BLE on iOS.** Scan, connect, subscribe, battery level, and a
  > clear message for each failure.
  >    - Done when: on an iPhone, a real strap shows live bpm and battery
  >      level, and every failure is explained on screen.
- **Marked "Done"** with a summary of what was built once merged, and the
  merge commit recorded.
- **Nice-to-haves marked as such,** so the project can be shown without
  them. Plan as if they might never happen: the earlier milestones must
  stand on their own.
- **Renumber in the docs, not the history.** If plans change mid-milestone,
  rename and renumber milestones in the plan, README, test plan and code
  comments, but leave old commit messages alone. Add a note where the
  numbering changed (in the learning log, say) explaining what the old
  numbers now mean.
- **A wrap-up branch per milestone** updates every document (plan, README
  checklist, learning log, test plan, architecture doc) before the
  milestone merges.

## The learning log

`docs/learning-log.md`: one entry per milestone, newest last.

- **Heading:** `## Milestone 3: Real BLE on iOS (2026-11-13 to 2026-11-14)`.
- **"Built:" paragraph:** what was built, what it was checked on (devices
  and OS versions), and the test counts at the end.
- **Subsections of lessons,** each a few bullets that lead with a bold
  takeaway and compare to what the user already knows:
  > - **gen-l10n turns an ARB file into a typed class,** so
  >   `context.l10n.tryAgain` is checked by the compiler, like Android's
  >   generated `R.string` and unlike iOS's string-keyed
  >   `NSLocalizedString`.
- **Decisions and why:** "Why native BLE through Pigeon, not a plugin".
- **Corrections:** when an entry turns out wrong, fix it, rather than
  leaving a misleading lesson.

## The manual test plan

`docs/test-plan.md`: what to check by hand on real devices, which tests
can't cover (hardware, permissions, OS dialogs, the watch).

- **Setup section:** devices, accessories, accounts, how to install.
- **One section per milestone,** with subsections by area (launch,
  finding a device, live data, failures, debug tools), each a checklist
  of steps and expected results.
- **A "Known issues" subsection** where something is understood but not
  fixed.
- **A run log table** at the end, one row per run on real hardware:

  | Date | Build (commit) | Device and OS | Accessory | Result |
  | --- | --- | --- | --- | --- |
  | 2026-11-24 | e8049da | iPhone 17 Pro Max, iOS 27.0.1, with Apple Watch Series 9 | COOSPO strap | Pass |

  Record failures too, with what failed.

## The architecture doc

`docs/architecture.md`: how the pieces fit, written for someone new to the
code (or an interviewer).

- **Numbered sections per app or layer:** the cross-platform app, its
  native code, any companion app (watch, widget), and how they talk.
- **Swap points:** each interface and what can replace it (a fake data
  source in tests, another wearable's bridge).
- **One change, end to end:** follow a single event from the hardware to
  the screen, naming each type it passes through.
- **Decisions in tables,** such as which delivery API is used when, and why.
- Diagrams where they help, kept simple enough to update.
- A line saying how current it is ("as of Milestone 6").

## The README

Sections, in order:

1. **What it is,** in a sentence or two.
2. **Status:** a checklist of milestones, checked off as they merge.
3. **Tech stack:** a short table.
4. **Running:** prerequisites, setup steps, and how to run each build type
   on each platform, including anything one-time (enabling the commit
   template, trusting a developer certificate).
5. **Platform specifics:** how to make test builds for others (Ad Hoc
   IPAs), build warnings that are expected and why, debug tools and how to
   reach them.
6. **Logs and error reporting:** a table of where each part logs and how to
   read it (Console.app, Logcat, the IDE).
7. **Commit messages:** the template and how to enable it.
8. **License.**

Keep the README about using and running the project; reasons and history
go in the learning log and architecture doc.

## Writing style

For every document, comment, commit message and message to the user:

- **Plain language, short sentences, active voice.** Say "the scan stops
  when Bluetooth turns off", not "scanning is terminated upon adapter
  state transitions".
- **Lead with the point.** The first sentence of a section, bullet or
  comment says what matters; detail follows.
- **Explain why, not what.** Code says what it does; a comment says why
  it's done this way, what would go wrong otherwise, or what calls it.
  ```swift
  // `queue: nil` makes CoreBluetooth call the delegate methods on the
  // main queue, which the main-actor isolation above relies on.
  ```
- **Name things exactly:** file paths, types, commands and settings in
  backticks, as they appear in the code, so a reader can search for them.
- **Concrete over abstract:** an example beats a general statement.
- **Doc comments on everything non-obvious,** including why a type exists
  and who creates it; skip them where the name says it all.
- **No stale claims:** a comment or doc that describes old behavior is a
  bug. Fix it in the same change.

## License headers

Every new source file (code, scripts, build files) starts with a short
license header, using the file's comment syntax:

```dart
// Copyright (c) 2026 <Name>
// SPDX-License-Identifier: MIT
// See the LICENSE file in the project root for the full license text.
```

```bash
#!/usr/bin/env bash
# Copyright (c) 2026 <Name>
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.
```

- The same three lines in Dart, Swift, Kotlin, Gradle Kotlin scripts and
  JavaScript (`//`), and in shell and Python (`#`, after the shebang).
- Generated files, config files and docs don't need one.
- A pre-merge check can look for new source files without it.
