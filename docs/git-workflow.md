# Git workflow

A portable set of conventions for commits, branches, reviews and merges,
written for a project where Claude makes most of the changes and a human
reviews and owns the history. Give this file to Claude in another project
and ask it to apply it.

## Instructions for Claude

When asked to apply this guide to a project:

1. Add `.gitmessage` (below) at the repository root, and tell the user to
   enable it once per clone: `git config commit.template .gitmessage`.
   Git doesn't read config from the repository, so this can't be automatic.
2. Add these rules to the project's own instructions (its `CLAUDE.md` or
   equivalent), filling in the scope, the branch names and the base
   branches.
3. Follow them on every commit from then on.

Where this guide and the user disagree, the user wins: they own the
history. Some of these rules override a tool's defaults (such as
co-author trailers); follow the project's rule.

## Commit message template

Save as `.gitmessage` at the repository root:

```
# <type>(<scope>): <subject> (Max 50 characters)
# |<----  Using a Maximum Of 50 Characters  ---->|


# Explain WHY this change is being made (Wrap at 72 characters)
# |<----   Try To Limit Each Line to a Maximum Of 72 Characters   ---->|


# AI tooling/percentage
# Example: [AI-Generated 100% Claude Sonnet]


# --- COMMIT END ---
# Type can be:
#    feat     (new feature)
#    fix      (bug fix)
#    refactor (refactoring production code)
#    style    (formatting, missing semi colons, etc; no code change)
#    docs     (changes to documentation)
#    test     (adding or refactoring tests; no production code change)
#    chore    (updating build tasks, package manager configs, etc)
# --------------------
# Remember to:
#   - Capitalize the subject line
#   - Use the imperative mood in the subject line (e.g., "Add", not "Added")
#   - Do not end the subject line with a period
#   - Separate subject from body with a blank line
#   - Use the body to explain what and why vs. how
```

## Commit messages

- **Subject:** `<type>(<scope>): <subject>`, at most 50 characters.
  - `type` is one of the template's seven: `feat`, `fix`, `refactor`,
    `style`, `docs`, `test`, `chore`.
  - `scope` is fixed for the project (its package or module name, such as
    `heart_rate_monitor`), unless the project splits scopes by module.
  - In a project planned in milestones, work for a milestone starts the
    subject with it: `<type>(<scope>): Milestone 3 - <topic>`, with `<N>`
    taken from the work's milestone (a commit that plans a later milestone
    uses that one's number). The topic is short, since the prefix uses most
    of the 50: `Milestone 8 - labels`, `Milestone 3 - battery`. Work that
    isn't part of a milestone leaves it out: `refactor(<scope>): source`.
    A branch's commits all do one or the other, and `tool/pre_merge.py
    commit` follows the branch's own commits unless given `--milestone <N>`
    or `--no-milestone`.
  - Imperative mood, no trailing period.
  - **Measure the subject before committing.** If it's over 50, shorten the
    topic; never let it run over.
- **Body:** a short bullet list, wrapped at 72 characters, explaining what
  changed and why, not how. One bullet per logical change. Name files,
  types and commands where that helps a reader find them later.
- **Trailer:** end with the AI attribution line from the template, naming
  the tool and model honestly: `[AI-Generated 100% Claude Opus]`. A commit
  the user wrote with some help says a lower percentage.
- **No co-author trailers** unless the project wants them. Coding agents
  often add `Co-Authored-By` lines by default; the attribution line
  replaces them here.
- Write the message to a file and commit with `git commit -F <file>`, so
  the formatting is exact. Check line lengths before committing (for
  example with `awk 'length > 72'`).

Example:

```
refactor(heart_rate_monitor): Milestone 8 - layout

- Split the Android app's Kotlin into subpackages, each in its own
  folder: ble for the BLE code, components for AppSettingsOpener and
  ErrorTracker, and pigeon for Pigeon's generated code
- Point the Pigeon contracts' kotlinOut and Kotlin package at pigeon

[AI-Generated 100% Claude Opus]
```

## What goes in a commit

- **Commit only when asked.** Making changes and committing them are
  separate steps; the user reviews the working tree in between.
- **Stage by path.** Never `git add -A`, `git add .` or `git commit -a`.
  Run `git status` right before committing: the user may have edited files
  while Claude worked, and those edits must not ride along in Claude's
  commit. If an unexpected file is modified, ask.
- **One concern per commit.** Mechanical changes (formatting, renames,
  moves, regenerated code) go in their own commits, apart from behavior
  changes, so each diff is reviewable. A whitespace-only commit should show
  nothing under `git diff -w`.
- **Never commit secrets:** keys, tokens, keystores, signing certificates,
  provisioning profiles, `google-services.json`, `.env` files. If one was
  committed, stop and tell the user; removing it means rewriting history,
  which is their decision, and a pushed secret must be rotated.
- **Moves keep history:** use `git mv`, and keep content changes out of a
  move's commit where practical, so git records a rename.

## Branches

- **A branch for every change.** Never commit straight to the base branch,
  `develop` or `main`. If on one, branch first.
- **Names:** a type prefix and a PascalCase topic: `feat/StrapPicker`,
  `fix/ReconnectBackoff`, `refactor/BleActor`, `style/SwiftCodeFormatting`,
  `docs/PortableStyleGuides`, `chore/FlutterUpgrade`. Include the
  milestone when it helps: `feat/Milestone7_ConnectionBloc`.
- **Hierarchy:**
  - `main`: released or presentable states only.
  - `develop`: integration; always passes CI.
  - `epic/<MilestoneN_Name>` (optional, for milestone-based work): one per
    milestone, cut from `develop`. Feature branches are cut from the epic
    and merge into it.
  - Feature branches (`feat/`, `fix/` and so on): cut from the base they'll
    merge into.
  - `release/<version>`, such as `release/1.1.0`: cut from `develop` to
    prepare a release, merged into `main` and back into `develop` (see
    "Releases").
  - `hotfix/<version>`, such as `hotfix/1.0.1`: cut from `main` to fix the
    released app, merged into `main` and back into `develop` (see
    "Hotfixes").
- **Merges:**
  - Feature branches stay linear: rebase them onto their base before
    merging, when that's safe (no merge commits on the branch, and no
    remote branch holds its commits). Otherwise ask whether to rebase or
    merge.
  - Merge with `--no-ff`, so each branch stays visible as a unit in the
    history, then delete the merged branch.
  - Run the project's pre-merge checks before every merge (see
    `docs/pre-merge-checks-synopsis.md`).
  - **Ask before merging an epic** into `develop`, even if feature merges
    are routine.
- **Shelving:** work that's done but waits for a later milestone stays on
  its branch, unmerged, with a note in the plan saying where it went.
  Branches kept after a restructure get an `-OLD` suffix rather than being
  deleted.

## Releases

- **Versions:** the version name follows Semantic Versioning
  (`MAJOR.MINOR.PATCH`): a release bumps the minor version for new
  features, or the major one for breaking or large changes, and a hotfix
  bumps the patch. The build number goes up by one for every build that
  leaves the machine, across releases and hotfixes, since app stores and
  Android updates refuse a build number they've already seen. Keep both in
  one place the native projects read from (in Flutter, `pubspec.yaml`'s
  `version: 1.1.0+3`).
- **Changelog:** `CHANGELOG.md` follows
  [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Every branch
  that changes what the app's user sees (a feature, a fix they'd notice, a
  new requirement or limitation) adds a line under `[Unreleased]`, written
  for the user, in the same branch. Cutting a release moves those lines
  into the release's own section, which also lists what it needs and its
  known limitations. Notes written when the work lands beat notes
  reconstructed from commit subjects later.
- **One of each at a time:** at most one release branch and one hotfix
  branch are open at once, so an urgent fix needn't wait for a release
  in testing. When both are open, the hotfix finishes first, which
  merges its fix into the release (see "Hotfixes"). One that's abandoned
  gets an `-OLD` suffix, like any branch set aside.
- **Steps** (PulseLink's `cut-release-or-hotfix` and
  `finish-release-or-hotfix` skills do them):
  1. Cut `release/<version>` from an up-to-date, clean `develop`, with a
     version higher than the last release and the next unused build
     number.
  2. On it, make only what the release needs: the version bump, the
     changelog entry, docs that describe unreleased work as done, and fixes
     for what checking it turns up. New features wait for the next
     release.
  3. Run the pre-merge checks (comparing with `develop`, without rebasing),
     and the manual test plan on real devices, with release builds.
  4. Date the changelog entry, then **ask before merging into `main`.**
     Merge with `--no-ff`, then tag the merge commit with an annotated tag
     whose message is the changelog entry: `git tag -a v<version>`.
  5. Merge the release branch back into `develop` with `--no-ff`, so its
     fixes and version reach it, then delete it. `develop` keeps any
     `[Unreleased]` lines added since the cut. Don't trust git's merge of
     the changelog: it can put those lines inside the released section
     without a conflict. Rebuild it from both sides and the cut point
     instead (PulseLink's `tool/release.py changelog-merge`).
  6. The user pushes `main`, `develop` and the tag, and publishes the
     release notes.

## Hotfixes

For a fix that can't wait for the next release.

- Cut `hotfix/<version>` from `main`, with the latest release's patch
  bumped (`1.0.0` → `1.0.1`) and the next unused build number. Anything
  bigger than a patch belongs in a release.
- Make the fix, with a test, and its changelog entry under Fixed.
- Run the pre-merge checks (comparing with `main`) and the relevant part of
  the manual test plan.
- Finish it as a release: ask, merge into `main` with `--no-ff`, tag it,
  merge it into `develop`, and into the open release branch if there is
  one, so that release doesn't ship without the fix. That release then
  needs a build number above the hotfix's.
- While a hotfix is open, an open release waits for it: finishing the
  release first would put `main` on the release's version, and the hotfix
  would then take it back to an older one. Finishing the hotfix merges its
  fix into the release, so the release then contains `main`.

## Reviews

- **Review fixes go in new commits,** never amends. The reviewer has
  already read the earlier commits; amending changes what they reviewed.
  (Fixing the message of a commit made moments ago, in the same request,
  is fine.)
- **Stacked branches:** commit the fix on the branch it belongs to, then
  rebase the later branches onto it (`git rebase --onto`, or
  `git rebase --update-refs`).
- Let the user review each branch before running the pre-merge checks and
  merging it.

## Things Claude never does

- **Push.** The user pushes. Say how far local branches are ahead of the
  remote instead.
- **Rewrite shared history:** no force-push, and no rebase of a branch a
  remote holds.
- **Reset or overwrite the user's state.** If the user resets, rebases,
  renames or merges branches themselves, take their state as intended and
  work from it.
- **Use a bare `git stash`.** Anonymous stash entries get lost or popped
  onto the wrong branch. If work must be set aside, use a named stash
  (`git stash push -m "<why>" -- <paths>`) or a temporary branch, and say
  so.
- **Delete without looking:** check what a branch holds that isn't merged
  (`git log <base>..<branch>`) before deleting it, and use `git branch -d`
  (which refuses unmerged work) rather than `-D`.
