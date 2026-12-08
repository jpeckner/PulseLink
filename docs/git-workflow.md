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
  - In a project planned in milestones, the subject starts with the
    milestone: `<type>(<scope>): Milestone 3 - <topic>`, with `<N>` taken
    from the work's milestone (a commit that plans a later milestone uses
    that one's number). The topic is short, since the prefix uses most of
    the 50: `Milestone 8 - labels`, `Milestone 3 - battery`.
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
