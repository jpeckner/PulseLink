---
name: finish-release-or-hotfix
description: Finish the current PulseLink `release/X.Y.Z` or `hotfix/X.Y.Z` branch. Checks its version, changelog entry and build number, dates the changelog entry, runs the pre-merge checks, and after the user confirms the device tests and says go, merges it into `main` with `--no-ff`, tags the merge `vX.Y.Z`, merges it back into `develop` (and a hotfix into any open release branch), rebuilds the changelog and resolves the version conflicts that back-merges bring, deletes the branch and prints the release notes and the push commands. Use when asked to finish, ship, tag or merge a release or hotfix, even if the user doesn't name this skill. Cutting one is the cut-release-or-hotfix skill.
argument-hint: [notes, e.g. "skip checks"]
---

# Finish a release or hotfix

Merge a checked release or hotfix into `main`, tag it, and merge it back, so `develop` gets its fixes and its version. docs/git-workflow.md's "Releases" and "Hotfixes" sections describe the whole process; this skill is its second half.

`tool/release.py` does every step: the checks, the dated entry and its commit, the merges, the tag, the changelog and version resolution, the analyze and tests after, the branch deletion, and the push commands. Your part is running the pre-merge checks and asking the user. **Never merge, tag, resolve `CHANGELOG.md` or `pubspec.yaml`, or push by hand.**

## Input

Arguments: `$ARGUMENTS`

Anything given is a note from the user, and notes override this skill's defaults, e.g. "skip checks" (when they've just run). Run it on the release or hotfix branch itself.

## 1. Prepare

```bash
python3 tool/release.py finish-prepare --ai-model "Claude <model>"
```

It fetches, checks the branch is ready (its version, build number, changelog entry and requirements, no tag yet, contains `main`, `main` and `develop` not behind `origin`), then dates the entry today and commits that. It prints `kind`, `branch`, `tag` and `version`.

On `error:` lines (exit 1), stop and report them, except these two, which you can offer to fix (ask first):
- **Doesn't contain `main`** (a hotfix landed after the cut): `git merge --no-ff --no-commit main`, then `python3 tool/release.py changelog-merge main`, and `git add CHANGELOG.md`. If anything else conflicts, list it and ask. Commit with `git commit --no-edit`, then rerun `finish-prepare`.
- **Build number not higher:** `python3 tool/release.py set-version X.Y.Z+$(python3 tool/release.py next-build)`, then `python3 tool/pre_merge.py commit --type chore --topic "build <N>" --bullet "Raise the build number to <N>, above every build that has shipped." --ai-model "Claude <model>" pubspec.yaml`, and rerun `finish-prepare`.

A branch `main` or `develop` behind `origin` means the user pulls first. A release refused because a hotfix is open waits for it: finish the hotfix first, which merges its fix into the release, then rerun `finish-prepare` here.

## 2. Pre-merge checks

Run the `pre-merge-checks` skill on the branch, unless the user's notes say to skip it. If it reports **not ready**, stop and give its report.

## 3. Ask to go ahead

**Ask before merging into `main`, every time,** even when the user asked to finish the release. One question, showing:
- the branch, version and build number, and the tag it will get;
- the pre-merge verdict;
- what happens next: merge into `main`, tag `vX.Y.Z`, merge into `develop` (and, for a hotfix, into the open release branch, naming it: `git branch --list 'release/*'`, ignoring `-OLD` ones), delete the branch;
- whether the manual test plan (`docs/test-plan.md`) passed on real devices with release builds of this branch. If not, suggest finishing after it has.

Go on only on a clear yes.

## 4. Merge, tag and merge back

```bash
python3 tool/release.py finish-merge --confirmed --notes-out "$SCRATCH/notes-<X.Y.Z>.md"
```

(`$SCRATCH` is your scratchpad directory.) It merges into `main` with `--no-ff` and tags the merge `vX.Y.Z` with the changelog entry. Then it merges back into `develop` (and a hotfix into the open release), rebuilding `CHANGELOG.md` from both sides and their merge base, since git's own merge of it can put new `[Unreleased]` entries inside the released section without a conflict. It sets `pubspec.yaml`'s version: the branch's into `develop`, and the release's name with a higher build number into a release. If the merge brought code into `develop`, it runs analyze and the tests there. Last, it deletes the branch and prints the push commands.

- **Exit 0:** done.
- **Exit 2:** a merge needed a person. If it's `main`'s, nothing changed. If it's a merge back, it aborted that merge: `main` is merged and tagged, and the branch is kept. Report the conflicting files and ask whether to resolve them by hand: `git merge --no-ff --no-commit <branch>`, then `python3 tool/release.py changelog-merge <branch>`, and resolve the rest. Then `git branch -d <branch>`.
- **Exit 4:** merged, but analyze or the tests failed on `develop` afterwards: the fix and `develop`'s newer code disagree. Report the output.

## 5. Report

- The merge commits on `main` and `develop` (and the release branch, for a hotfix), the tag, and the version and build number.
- Anything that needed a person and how it was resolved, and the analyze and test results if it ran them.
- How far each branch is ahead of `origin`, and the push commands it printed, in their own code blocks.
- The release notes file, for `gh release create` once the tag is pushed. Don't create the release yourself; it's public.
