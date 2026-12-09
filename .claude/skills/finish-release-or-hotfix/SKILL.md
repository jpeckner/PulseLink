---
name: finish-release-or-hotfix
description: Finish the current PulseLink `release/X.Y.Z` or `hotfix/X.Y.Z` branch. Checks its version, changelog entry and build number, dates the changelog entry, runs the pre-merge checks, and after the user confirms the device tests and says go, merges it into `main` with `--no-ff`, tags the merge `vX.Y.Z`, merges it back into `develop` (and a hotfix into any open release branch), rebuilds the changelog and resolves the version conflicts that back-merges bring, deletes the branch and prints the release notes and the push commands. Use when asked to finish, ship, tag or merge a release or hotfix, even if the user doesn't name this skill. Cutting one is the cut-release-or-hotfix skill.
argument-hint: [notes, e.g. "skip checks"]
---

# Finish a release or hotfix

Merge a checked release or hotfix into `main`, tag it, and merge it back, so `develop` gets its fixes and its version. docs/git-workflow.md's "Releases" and "Hotfixes" sections describe the whole process; this skill is its second half. **It never pushes**: the user pushes `main`, `develop` and the tag.

## Input

Arguments: `$ARGUMENTS`

Anything given is a note from the user, and notes override this skill's defaults, e.g. "skip checks" (when they've just run). Run it on the release or hotfix branch itself.

## Ground rules

- `tool/release.py` does the mechanical parts; its docstring lists its commands.
- Stage files by path, never with `git add -A`, `git add .` or `git commit -a`.
- Commit messages follow `.gitmessage` and the branch's commits: `<type>(heart_rate_monitor): Milestone <N> - <topic>`, with `<N>` from the branch's latest commit, a subject of 50 characters or less (measure it), a bullet body wrapped at 72, and `[AI-Generated 100% Claude <model>]` at the end. Don't add a `Co-Authored-By` line. Merge commits keep git's default message.
- **Ask before merging into `main`,** every time, even when the user asked to finish the release: step 4's question is that ask.
- Never push, force anything, or delete a branch with `-D`. If a merge goes wrong before it's committed, `git merge --abort` and stop.

## 1. Check the branch

```bash
git remote | grep -qx origin && git fetch origin --prune --tags
python3 tool/release.py check-finish
```

It prints `kind`, `branch`, `tag` and `version` (`X.Y.Z+N`), and fails with `error:` lines if:
- the branch isn't `release/X.Y.Z` or `hotfix/X.Y.Z`, or the working tree isn't clean;
- `pubspec.yaml`'s version isn't `X.Y.Z`, or its build number isn't higher than every build on `main` and the tags;
- `CHANGELOG.md` has no non-empty `[X.Y.Z]` section, or no `[X.Y.Z]` link at the bottom;
- the tag already exists;
- the branch doesn't contain `main`: a hotfix landed after this release was cut.

Stop on any error and report it, except these two, which you can offer to fix (ask first):
- **Doesn't contain `main`:** merge it in, `git merge --no-ff main`, resolving conflicts as in step 6. Then run `check-finish` again.
- **Build number not higher:** `python3 tool/release.py set-version X.Y.Z+$(python3 tool/release.py next-build)`, committed as `chore(heart_rate_monitor): Milestone <N> - build <N>`.

Also check `main` and `develop` aren't behind `origin`: `git rev-list --count main..origin/main` and the same for `develop` must print `0`. If either is behind, stop: the user pulls first.

## 2. Date the changelog entry

The entry is dated when the release ships:

```bash
python3 tool/release.py changelog-date <X.Y.Z> $(date +%F)
```

If it says the date changed, commit `CHANGELOG.md`: `docs(heart_rate_monitor): Milestone <N> - release date`.

## 3. Pre-merge checks

Run the `pre-merge-checks` skill on the branch, unless the user's notes say to skip it. It knows release and hotfix branches: it doesn't rebase them, checks they contain `main`, and reviews only their own commits. If it reports **not ready**, stop and give its report.

## 4. Ask to go ahead

Ask the user, in one question, showing:
- the branch, version and build number, and the tag it will get;
- the pre-merge verdict;
- what will happen: merge into `main`, tag `vX.Y.Z`, merge into `develop` (and, for a hotfix, into the open release branch, naming it), delete the branch.

Also ask whether the manual test plan (`docs/test-plan.md`) passed on real devices with release builds of this branch; if not, suggest finishing after it has. Go on only on a clear yes.

## 5. Merge into `main` and tag

```bash
git switch main
git merge --no-ff <branch>
python3 tool/release.py notes <X.Y.Z> > "$SCRATCH/notes-<X.Y.Z>.md"
git tag -a v<X.Y.Z> -F <(printf 'PulseLink %s (build %s)\n\n' <X.Y.Z> <N>; cat "$SCRATCH/notes-<X.Y.Z>.md")
```

(`$SCRATCH` is your scratchpad directory.) The merge can't conflict, since step 1 checked the branch contains `main`; if it does, abort and stop. The annotated tag goes on the merge commit, and its message is the changelog entry. Check with `git describe --exact-match HEAD`, which must print `v<X.Y.Z>`.

## 6. Merge back

```bash
git switch develop
git merge --no-ff --no-commit <branch>
python3 tool/release.py changelog-merge <branch>
```

For a hotfix, also merge it into the open release branch, if there is one (`git branch --list 'release/*'`, ignoring `-OLD` ones), the same way, so the release doesn't ship without the fix.

**Always rebuild `CHANGELOG.md`** with `changelog-merge`, whether or not git reported a conflict there. Git's own merge of it can't be trusted: when the target branch added `[Unreleased]` entries after the cut, it either conflicts or, worse, puts them inside the released section without a conflict. `changelog-merge` rebuilds the file from both sides and their merge base: every section from both, newest first (the merged-in branch's copy wins where both have one), only the `[Unreleased]` entries added since the cut, and the links at the bottom, so `[Unreleased]` compares from the newest release. Read the result, then `git add CHANGELOG.md`.

Then resolve any other conflicts:
- **`pubspec.yaml`:** into `develop`, take the branch's version: `develop` always carries the latest released version, so the next cut counts from it. Into an open release branch, keep the release's version name, with a build number higher than the hotfix's: `python3 tool/release.py next-build` after the hotfix is tagged.
- **Anything else** means the target changed code the release also fixed. Stop, list the files and ask whether to resolve them or abort with `git merge --abort`.

Check `git diff --cached --stat` shows what you expect, then `git commit --no-edit`.

If the merge brought code changes into `develop` (the release had fixes, or anything conflicted), run `flutter analyze --fatal-infos --fatal-warnings` and `flutter test` there, with `export PATH="$HOME/development/flutter/bin:$PATH"` first. A failure means the fix and `develop`'s newer code disagree; report it.

## 7. Delete the branch

```bash
git branch -d <branch>
```

`-d` refuses if it isn't merged; if it refuses, stop and say so. If `origin` has the branch, tell the user to delete it there when they push.

## 8. Report

- The merge commits on `main` and `develop` (and the release branch, for a hotfix), the tag, and the version and build number.
- Any conflicts and how you resolved them, and the analyze and test results if you ran them.
- How far each branch is ahead of `origin`, and the commands for the user to run:
  ```bash
  git push origin main develop v<X.Y.Z>
  ```
  plus `git push origin --delete <branch>` if `origin` had it.
- The release notes, from `python3 tool/release.py notes <X.Y.Z>`, ready to paste into a GitHub release once the tag is pushed (`gh release create v<X.Y.Z> --notes-file <file>`). Don't create the release yourself; it's public.

Don't push.
