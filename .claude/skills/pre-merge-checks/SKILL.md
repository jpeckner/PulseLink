---
name: pre-merge-checks
description: Run PulseLink's final checks on the current branch before it is merged into `develop` (or, for a `release/` or `hotfix/` branch, into `main`). Rebases a feature branch onto `develop` when it's safe, regenerates freezed code and lockfiles and commits the results, finds and removes unused code, fixes formatting, runs every CI check (analyze with all lints, shuffled tests with coverage, the lint plugin's own checks), builds iOS and Android release apps and checks no debug-only code is in them, runs the Swift tests, reviews the diff against the no-assertions and error-handling rules, checks the changelog and the branch's commits for secrets, message format, WIP leftovers and debug prints, and reports pass/fail per check. Use when asked to run pre-merge checks, final checks, "get this branch ready to merge", or "check the branch before I merge it", even if the user doesn't name this skill.
argument-hint: [notes, e.g. "skip sync", "no commits", "skip builds"]
---

# Pre-merge checks

Get the current branch to a state the user can merge into its base without surprises.

`tool/pre_merge.py` runs every check and keeps each one's result as a row in a state file. It syncs with the base, commits regenerated code and formatting, and runs CI's checks. It also builds and checks the release apps, runs the Swift tests, and checks the diff and the commits. Its docstring and comments say what each phase does and why.

Your part is what needs judgment:
- the `fail` rows that need a fix;
- the `review` rows;
- the `stop`s that need the user.

**It doesn't push, and merges only when the user's notes ask.**

## Input

Arguments: `$ARGUMENTS`

Anything given is a note from the user, and notes override this skill's defaults. Turn them into options:

| Note | Option |
|---|---|
| "skip sync", "skip builds", "skip Swift tests" and the like | `--skip sync`, `--skip builds`, `--skip swift-tests` (a comma-separated list of phases) |
| "no commits" | `--no-commits` |
| a base other than `develop`, such as an epic | `--base <branch>` |
| "merge if everything passes" | step 4 |

## Branch kinds

The script reads the branch's kind from its name, which sets its base:

| Branch | Base (`$BASE`) | Sync | Merges into |
|---|---|---|---|
| Feature (`feat/`, `fix/`, `chore/` and so on) | `develop`, or the epic the notes name | rebased onto the base when safe | the base |
| `release/X.Y.Z` | `develop` | never rebased; must contain `main` | `main`, by the finish skill |
| `hotfix/X.Y.Z` | `main` | never rebased; must contain `main` | `main`, by the finish skill |

## 1. Run

```bash
python3 tool/pre_merge.py run --ai-model "Claude <model>" --logs "$SCRATCH/pre-merge" [options]
```

`$SCRATCH` is your scratchpad directory. Pass the same `--logs` to every later command. Run it in the background: it takes 15 to 30 minutes.

Its exit codes:
- 0: the branch is ready;
- 1: a check failed;
- 2: it stopped for the user;
- 3: rows need your review.

Each phase's output is in `<logs>/<phase>.log`.

## 2. Settle what it found

Work through each row in the report whose status isn't `pass`, `fixed`, `info` or `skipped`.

### Stops

**`stop`:** the script says why and what to ask. Ask the user, and don't work around it. Without their answer, don't:
- reset a branch;
- resolve a rebase;
- commit native project files.

### Failures

**`unused code` fail:** for each unused declaration, prefer the first of these that fits:
1. **A commit on another branch already removes it.** The row lists candidate commits.
   - Cherry-pick one (`git cherry-pick <sha>`) only if `git show <sha>` shows **every** change in it fixes a current finding.
   - Otherwise, or if the cherry-pick conflicts (`git cherry-pick --abort`), copy its relevant changes exactly, so the branches still merge cleanly.
2. **Delete it.** Follow the deletion through:
   - tests and helpers that only exercised it;
   - its `part` file, which the rerun regenerates;
   - imports left unused;
   - mentions in `README.md`, `lib/*/README.md` and `docs/`.
3. **Keep it.** Put `// unused-code: keep, <reason>` on the line above the declaration, after its doc comment. Keep it only when it's groundwork for an upcoming milestone in the build plan, or something outside Dart uses it. Ask if you're not sure it's planned.

Never edit generated files: fix their source. "Used only by tests" findings are informational, so don't delete them.

**A failure this run's own commits caused,** such as an import that removing unused code left behind, or a test those commits broke: fix it.

**Other failures** belong to the branch. Report them, and don't change any of these:
- the branch's logic;
- code the branch didn't change;
- commit messages or history.

**`changelog` fail:** a `feat` or `fix` commit changed app code, and `[Unreleased]` has no new entry. Report it, and suggest the entry's wording for the user. If the change truly isn't visible to the app's user, such as an internal refactor labeled `feat`, resolve the row as a pass with that reason.

**`Apple Developer setup` or `Google Play setup` fail:** `tool/apple_developer_setup.py` or `tool/google_play_setup.py` found something in the project that its checklist (`docs/apple-developer-setup.md` or `docs/google-play-setup.md`) can't be made from: an app the export options don't sign, two Android build types with one application ID, or an entitlement or permission it doesn't know. The row lists each problem. Report them; for an unknown entitlement or permission, the fix is a line in the tool's `CAPABILITIES` or `PERMISSIONS`, saying what it needs in the account.

**`tests` fail:** the script classifies each failing file as consistent, order-dependent or flaky. It does this by rerunning the file with the same seed and in five random orders.

### Reviews

**`error handling` review:** run the `error-handling-review` skill on `$BASE...HEAD`. Then resolve the row:
- `pass` if it found nothing;
- otherwise `fail`, with a note on the findings.

Don't fix the findings unless the user asks.

**`no assertions` review** (a branch without the lint rule): read each hit in context. A real assertion passes only with a comment beside it saying why it's needed, which means the user signed it off. Don't remove one yourself.

**`rules in sync` review:** both `CLAUDE.md` and the build plan's "Instructions for Claude" section changed. Check that they say the same thing.

**`CI steps` review:** CI has a step the script doesn't run. Run that step by hand, resolve the row with the result, and say the script needs the step added.

### Information

**`coverage of changes` info:** point out changed lines in logic that no test runs, such as in parsers, cubits and data sources. Rendering code reached only through `kReleaseMode` is expected to be uncovered.

### Commit and record

Commit each fix with the script, which writes the message in the repo's format:

```bash
python3 tool/pre_merge.py commit --type <refactor|fix|...> --topic "unused code" --ai-model "Claude <model>" --bullet "<what changed and why>" <paths>
```

Then rerun the phases the fix touched; `--only` keeps the other rows. For example, after removing unused code:

```bash
python3 tool/pre_merge.py run --only generated,unused,analyze,tests,hygiene --ai-model "Claude <model>" --logs "$SCRATCH/pre-merge"
```

Record each judgment:

```bash
python3 tool/pre_merge.py resolve "<row>" <pass|fail|info|skipped> "<reason>" --logs "$SCRATCH/pre-merge"
```

## 3. Report

```bash
python3 tool/pre_merge.py report --logs "$SCRATCH/pre-merge"
```

Give the user its output: the verdict, the table, the commits this run made, and each failure in full. Add:
- the unused code you kept, with each reason, and the "used only by tests" list;
- for each commit you cherry-picked:
  - the original commit, and the branches that contain it;
  - that merging those branches later won't conflict;
  - that the user can drop the cherry-pick if they'd rather merge one of those branches first;
- if the `Apple Developer setup` or `Google Play setup` row is `fixed`, what changed in its checklist, as what to add or change in the Apple Developer account (App IDs, capabilities, profiles) or Play Console (package names, signing, permission declarations, Data safety). Nothing in the build checks those, so the user has to make the changes by hand;
- **"If you'd like a review before merging, run `/code-review`."** Don't run it yourself.

## 4. Merge, only if the notes ask

This applies to a feature branch whose report says **ready to merge**, when the user's notes asked for the merge:

```bash
python3 tool/pre_merge.py merge --confirmed --logs "$SCRATCH/pre-merge"
```

It merges into the base with `--no-ff`, then deletes the branch. It refuses if the branch changed since the report.

Ask first if either of these holds:
- the base is `main`;
- the branch is an epic going into `develop`.

Release and hotfix branches finish with the `finish-release-or-hotfix` skill instead. Never push.
