# Pre-merge checks: a synopsis for mobile projects

A general outline of a "pre-merge checks" skill for Claude in an iOS,
Android or cross-platform mobile project (Flutter, React Native, Kotlin
Multiplatform and the like). It's distilled from a working skill in a
Flutter app with native Swift and Kotlin code. Use it to write a skill
tailored to another project: the steps and guidelines here apply broadly,
while the exact commands, tools and file names are the project's own.

## Purpose

Get the current branch into a state that can be merged without surprises:
run everything CI runs and the checks CI can't, fix the small mechanical
problems, and report the rest clearly so the human decides.

The skill does three kinds of fixes itself, each as its own commit:

- generated files that regenerate differently (code generators,
  lockfiles);
- formatting;
- unused code.

Everything else it reports, without changing code: failing tests, lint
findings in code the branch didn't touch, rule violations, suspect commits.

It never pushes. Whether it merges is the user's call: by default it stops
at the report, and merges only when asked (such as "merge it if everything
passes").

## Skill setup

- **Description:** name the triggers people actually say ("run pre-merge
  checks", "final checks", "get this branch ready to merge", "check the
  branch before I merge it"), so it's used even when the skill isn't named.
- **Arguments as notes:** accept free-form notes from the user that
  override the defaults, such as "skip sync", "no commits", "skip builds",
  or "base branch is epic/Milestone3; merge into it if everything passes".
  Empty or placeholder arguments mean "run every step".
- **Base branch:** say which branch feature branches merge into (often
  `develop`, or a per-milestone epic branch), and let notes change it.
- **Release and hotfix branches** need their own mode. They merge into
  `main` but are compared with the branch they were cut from (`develop`
  for a release, `main` for a hotfix), since that range is exactly their
  own commits. Never rebase them, since others may have tested or pulled
  them; instead check they contain `main`, and if a hotfix landed since the
  cut, ask to merge `main` in. Check the version too: the branch name, the
  version file, the changelog entry and the built apps must agree, and the
  build number must be higher than any shipped one.
- **Helper scripts:** keep project-specific checks as small scripts in the
  skill's folder (unused-code finder, dependency check, release-binary
  checks, coverage of changed lines), each with a docstring saying what it
  does, its usage and its exit codes.
- **Script it, so it runs the same way every time.** Put every step that
  needs no judgment in one script, with tests, and keep the skill to the
  judgment. In PulseLink that's `tool/pre_merge.py`. It runs the steps
  below as phases and keeps each check's result (pass, fixed, fail, info,
  skipped, review or stop) as a row in a state file. It also writes the
  commits, so their messages always follow the format.

  Claude then works through what's left:
  - It settles `review` rows (an error-handling review, two rule files
    that must agree) and records each judgment with a reason.
  - It fixes what the run's own commits broke, and reruns only those
    phases.
  - It asks the user about each `stop`.

  The report and the merge come from the state file. The merge refuses if
  the branch changed since the report.

## Ground rules

- **Environment first:** set up `PATH` and toolchains explicitly (the
  framework SDK, a JDK for Gradle), since a non-interactive shell often
  lacks them.
- **Logs to a scratch folder:** write each long command's output to a log
  file there, and show only the relevant lines.
- **Long commands in the background, one at a time:** builds, test runs
  and code generation can take minutes; run them in the background and
  wait. Don't run two at once when they share build folders (most mobile
  builds do).
- **Check exit codes properly:** capture each command's status directly
  (`cmd; echo $?`, or `set +e` around it). Status from a pipeline needs
  `PIPESTATUS` in bash and `pipestatus` in zsh; a wrong variable silently
  prints nothing.
- **Stage by path:** never `git add -A`, `git add .` or `git commit -a`.
  The user may be editing files while the checks run, and those edits must
  not ride along in the skill's commits. Run `git status` right before
  committing and stage only the files the commit is about.
- **Commit messages:** follow the project's own format and the branch's
  existing commits (type, scope, milestone or ticket, subject length limit,
  body wrapping, trailer lines). Measure the subject length before
  committing.
- **Fixes follow the project's rules:** a fix made by the skill obeys the
  same coding rules as everything else (no assertions, error handling and
  so on).
- **Note the starting commit:** record `git rev-parse HEAD` at the start,
  so `git reset --hard <start>` undoes everything the run did, and include
  it in the report.

## 1. Preconditions

- Stop if the current branch is the base branch, `main` or another
  protected branch.
- Stop and ask if the working tree isn't clean. The skill's commits would
  pick up unfinished work, or its fixes would mix with it.
- Note which optional tooling the branch has (a custom lint plugin, native
  lint scripts), since older branches may predate it; later steps use it
  only if present.

## 2. Sync with the base branch

Run the checks against the code that will actually be merged.

- Fast-forward the local base branch from the remote, refusing to rewrite
  it (`git fetch origin develop:develop`).
- Distinguish the two reasons that fetch can refuse: the local branch is
  merely **ahead** of the remote (unpushed merges, which is normal: go on),
  or the two have **diverged** (stop and tell the user; never reset either
  one). Compare `git rev-list --count develop..origin/develop` and the
  reverse.
- If the branch doesn't contain the base, rebase only when it's safe: no
  merge commits on the branch (a rebase would drop them), and no remote
  branch holds its commits (rebasing would rewrite shared history).
  Otherwise ask whether to rebase or merge.
- On rebase conflicts, stop, list the files, and ask. For a generated file
  that conflicts, resolve its source and regenerate it rather than editing
  the output.

## 3. Regenerate and check generated files

- Run a clean regeneration of everything generated: packages, code
  generators, localization, platform-channel bindings, native project
  config. A single script for this (also useful when "builds act
  strangely") keeps the skill and humans in step.
- Sort what changed:
  - **Generated output** (generated sources, lockfiles): out of date on the
    branch. Commit it.
  - **Native project files** (Xcode project, Gradle files, plist and
    manifest edits): tools rewrite these after upgrades or plugin changes.
    Stop, show the diff stat, and ask: native project changes need a human
    look.
  - **Anything else:** unexpected. Stop and report it.
- Find **orphaned generated files** whose source was deleted or renamed
  (most generators don't remove their old output) and delete them, since
  nothing can use them.
- Regenerate the **store account checklists** and commit any that
  changed:
  - **Apple Developer:** the App IDs, capabilities and provisioning
    profiles, from the Xcode project's bundle IDs and entitlements and the
    export options.
  - **Google Play Console:** the package names, how release is signed, the
    declaration each permission needs, and whether the release build can
    reach the network, which decides the Data safety answers, from
    `build.gradle.kts` and the manifests.

  Nothing in the build checks either account, so the report tells the user
  what to change there. An entitlement or permission a tool doesn't know,
  or an app with no profile or a shared ID, fails the check rather than
  leaving a checklist wrong.

## 4. Unused code and dependencies

- Find public declarations that nothing uses (the compiler or analyzer
  usually reports unused private code already). List two groups: unused,
  and used only by tests.
- **Check other local branches first:** the user may already have removed
  the same code on an unmerged branch. Cherry-pick that commit only if
  every change in it fixes a current finding, which keeps authorship and
  lets the branches merge cleanly later; otherwise write the fix, copying
  the relevant changes exactly.
- For each unused finding, prefer to **delete it**, following the deletion
  through tests, helpers, generated parts, imports and docs. **Keep it with
  a marker comment** (such as `// unused-code: keep, <reason>`) only when
  it's planned groundwork or used from outside the language (reflection,
  platform channels, native callers). Ask if unsure.
- Rerun until nothing unused remains: deleting code often makes more code
  unused.
- "Used only by tests" findings are informational, often the next
  milestone's groundwork. Report, don't delete.
- Check dependencies (informational): declared but unused, or in the wrong
  section (a test-only package in production dependencies).
- State the finder's limits in the report (for example, unused public
  members aren't checked).

## 5. CI checks

Run exactly what the CI workflow runs: read the workflow file each time,
and run any step not already listed.

- **Project shape checks**, such as "no CocoaPods: Swift Package Manager
  only" or "no Jetifier". Report; don't change the project yourself.
- **Formatting:** check, and if anything is off, format and commit.
- **Static analysis** with all lints, failing on infos and warnings. Fix
  only issues the run's own commits caused (such as an import left unused);
  report the rest with file, line and rule. A branch's own issues are the
  author's to fix.
- **Prove the linters ran:** a lint plugin that fails to load, or a config
  whose paths match nothing, reports "no issues" anyway. Keep a probe
  script that plants a violation of every rule and fails unless each one
  reports. Watch for stale cached lint plugins after switching branches.
- **Tests, in random order:** shuffle test order with a new seed each run,
  as CI should, so order dependence is caught before CI does. Record the
  seed. For each failing test, rerun it with the same seed, then several
  times with random seeds, and classify it as **consistent**,
  **order-dependent** or **flaky**. Fix only failures the run's commits
  caused; report the rest.
- **Lint tooling's own checks:** if the project has custom lint rules,
  run their format, analysis and tests too.
- **Native lints:** SwiftLint, detekt, Android Lint, ktlint and the like,
  each with the same pinned version CI uses. Fail if a linter checked zero
  files or zero tests ran, since that means a misconfiguration, not clean
  code. Run their probe too.
- **Native unit tests:** run Swift tests (on a simulator of each kind the
  project targets: iPhone, Apple Watch and so on) and Kotlin/JVM tests,
  even if CI doesn't yet. Fail if a test target ran no tests. If no
  simulator is available, skip and say so.
- **Coverage of the branch's changes (informational):** list lines the
  branch added or changed that no test runs, and changed files missing
  from the coverage report. Point out uncovered logic (parsers, state
  machines, data sources); uncovered UI or release-only code is expected.

## 6. Release builds

CI often doesn't build the apps, or builds them only on one platform.

- Build every app the project ships in its release configuration, one
  after another: iOS (`--no-codesign` or an ad hoc archive), Android
  (APK or App Bundle), and any companion app (watch, widget, extension).
  A failure usually means native code is broken. Show the first error.
- If a toolchain is missing (no Xcode on Linux, no Android SDK), skip that
  build and say so.
- **Known tooling flakes:** when a build tool has a known intermittent
  failure that isn't the app's, such as a race in its own code
  generation, order the steps to make it less likely, and retry the
  build once only when its log shows that failure's exact message. Say
  so in the report, and never retry other failures, so a real one can't
  pass. (PulseLink's skill builds iOS before the Swift tests, and with
  `-v`, since Flutter's tool sometimes rewrites its plugin package's
  `Package.swift` while Xcode resolves it.)
- **Check the release binaries, not just the source,** for things that
  must never ship:
  - **Debug-only code and tooling** (fake data sources, debug menus): if
    debug code lives in recognizable files, collect markers from them (type
    names, distinctive string literals) and search the compiled release
    binaries. A hit means something pulled debug code into release, usually
    an import outside the debug-only branch.
  - **SwiftUI previews:** Swift keeps the names of `PreviewRegistry` and
    `PreviewProvider` in the binary even when stripped, so a mention means
    preview code shipped. The same goes for Swift type names kept behind a
    debug-only compilation condition, such as demo data's.
  - Make a missing binary an error, so a wrong path can't pass.
  - Note what defeats a check, such as obfuscation hiding type names.

## 7. Project rules review

Review the branch's diff against the project's written rules (its
`CLAUDE.md` or equivalent). Typical ones:

- **No assertions:** where a lint enforces the rule, review the
  exceptions instead: every suppression the branch added must carry a
  comment explaining why (which means the user signed it off). A
  suppression without a reason, or a file-wide one, fails. Don't remove
  assertions yourself; that's the user's decision.
- **Error handling:** if the diff adds async calls, cleanup code, catch
  blocks, subscriptions or data-layer code, run the project's
  error-handling review and include its findings, without fixing them
  unless asked.
- **Rules kept in sync:** if rules are duplicated in two places (a
  `CLAUDE.md` and a design doc, say), check that a change to one changed
  the other to match. Compare with lines flattened, since rewrapping makes
  identical text look different.
- **Changelog:** if the project keeps one with an `[Unreleased]` section,
  check that a branch with user-visible changes (`feat` and `fix` commits
  are a good hint) added a line there. Judge the rest: a `feat` to tooling
  needs no entry.
- **Platform rules no lint can check:** threading (calling the
  cross-platform framework only from the main thread), release builds
  showing only real data, user-facing text going through localization.

## 8. Branch hygiene

After the sync, `base..HEAD` is exactly what will be merged.

- **Secrets:** search added lines for keys, tokens and passwords, and new
  files for keystores, signing keys, provisioning profiles,
  `google-services.json`, `GoogleService-Info.plist` and `.env`. If found,
  stop and name the commits: removing them means rewriting history, which
  is the user's decision. A secret that was ever pushed must be rotated.
- **Commit messages:** each subject matches the project's format and
  length limit, line 2 is blank, body lines wrap at the limit, and the
  trailers match the project's convention. Report problems; don't reword
  commits yourself.
- **WIP commits:** `wip`, `fixup!`, `squash!`, `tmp` and the like.
- **Leftovers in added lines:** `TODO`, `FIXME`, debug prints (`print`,
  `debugPrint`, `console.log`, `NSLog`, `Log.d`), debugger statements, and
  focused or skipped tests (`solo:`, `skip:`, `fit`, `.only`). Some may be
  intentional (a command-line tool's output): report, don't remove.
- **Large files:** anything over about 1 MB added or changed.

## 9. Final state

`git status` must be clean. If anything remains, say what and why, and
check whether it belonged in one of the run's commits.

## 10. Report

- Start with a one-line verdict: **ready to merge** or **not ready**, and
  why.
- Then a table with one row per check and its status: pass, fixed, fail,
  info or skipped, with a short detail (test totals and seed, file and test
  counts, build sizes). Coverage and dependencies are always info.
- Then:
  - the commits the run made (`git log <start>..HEAD`);
  - each failure in full: file, line and rule for lint issues; test names
    with their classification;
  - unused code that was kept, with reasons, and the "used only by tests"
    list;
  - for each cherry-pick, the original commit and the branches that hold
    it, noting that merging those later won't conflict;
  - what the checks couldn't cover, such as running on real devices,
    older OS versions, or hardware the simulator lacks (Bluetooth, camera).
- Suggest a code review before merging, without running one unasked.

## Merging, when asked

- Merge only when the user says to, and only after every check passes.
- Use the project's merge style (for example `--no-ff` into the base
  branch, so each feature stays visible as a unit), then delete the merged
  branch.
- Ask before merging an integration branch (an epic or release branch)
  into a long-lived branch, even if asked to merge features freely.
- Never push. Say how far the local branch is ahead of the remote.
- If the user resets or merges branches themselves, take their state as
  intended rather than restoring yours.

## Small lessons that pay off

- A check that "passes" because it checked nothing is the most common
  silent failure: guard every linter and test runner against zero files,
  zero tests and missing reports.
- When fixing by script, prefer the compiler as the source of truth (build,
  fix what it reports, repeat), and then scan the diff for the script's
  own mistakes.
- Keep fixes and findings separate: the skill's commits contain only its
  own mechanical fixes, never the user's work in progress.
- Stop and ask rather than guess at anything destructive or anything that
  needs a human look: native project changes, history rewrites, diverged
  branches, secrets.
