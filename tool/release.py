#!/usr/bin/env python3
# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""Cutting and finishing releases and hotfixes, as deterministically as
possible.

The `cut-release-or-hotfix` and `finish-release-or-hotfix` skills
(`.claude/skills/`) run this; docs/git-workflow.md's "Releases" and
"Hotfixes" sections describe the process. Claude only writes the changelog
entry's wording and asks the user before anything reaches `main`. This
script commits, merges and tags, but never pushes.

The whole flow:
  release.py cut <release|hotfix> <X.Y.Z> [--accept-warnings]
      Fetches, checks the cut can start (as `plan`), cuts the branch, sets
      the version, moves [Unreleased] into a new section, updates the
      README's status version, and prints what the entry still needs: the
      history since the last release, the requirements from the code, and
      docs that mention the previous version. Exits 3 on warnings until
      rerun with --accept-warnings.
  release.py commit-cut --ai-model <name> [<doc> ...]
      Checks only the version, changelog, README and the named docs
      changed and the entry is complete, then commits them.
  release.py verify-config
      Checks the iOS build config carries pubspec.yaml's version.
  release.py finish-prepare --ai-model <name>
      Fetches, checks the branch (as `check-finish`) and that main and
      develop aren't behind origin, and dates and commits the entry.
  release.py finish-merge --confirmed [--notes-out <file>]
      Only after the user said yes: merges into main, tags vX.Y.Z with the
      entry, merges back into develop (and a hotfix into an open release),
      resolving the changelog and version, runs analyze and tests there if
      code came with it, deletes the branch, and prints the push commands.

Its parts:
  release.py suggest <release|hotfix>
      The next patch, minor and major versions, and which fit the kind.
  release.py plan <release|hotfix> <X.Y.Z>
      Checks a cut can start here (branch, clean tree, not behind origin,
      no other branch of the same kind open, a version higher than the last one)
      and prints the branch name and the next build number.
  release.py set-version <X.Y.Z+N>
      Sets `version:` in pubspec.yaml.
  release.py changelog-cut <X.Y.Z> <YYYY-MM-DD>
      Moves CHANGELOG.md's [Unreleased] entries into a new [X.Y.Z] section,
      leaves [Unreleased] empty, and updates the links at the bottom.
  release.py changelog-date <X.Y.Z> <YYYY-MM-DD>
      Sets the date on CHANGELOG.md's [X.Y.Z] section.
  release.py changelog-merge <branch>  (or <ours> <theirs> <base> files)
      During a merge of branch into HEAD, conflicted or not, rebuilds
      CHANGELOG.md from both sides and their merge base: every section,
      newest first, the [Unreleased] entries added since the base, and the
      links.
  release.py changelog-check <base>
      Whether the branch added to [Unreleased], and its feat and fix commits.
  release.py check-finish
      Checks the current release or hotfix branch is ready to finish.
  release.py history [<since>]
      Merges and feat and fix commits since a tag (default: the latest).
  release.py requirements
      The minimum iOS, watchOS and Android versions, from the projects.
  release.py stale-docs <X.Y.Z>
      Lines in the docs (not the changelog or learning log) that mention it.
  release.py notes <X.Y.Z>
      Prints CHANGELOG.md's [X.Y.Z] section, for the GitHub release.
  release.py next-build
      Prints the next unused build number.

Branches whose names end in `-OLD` were set aside (see "Shelving" in
docs/git-workflow.md), so they don't count as open releases, and their
build numbers never shipped.

Exit codes: 0 ok, 1 a check failed, 2 bad usage or a merge needs a person,
3 warnings to accept, 4 merged but analyze or tests failed after.
"""

from __future__ import annotations

import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

KINDS = {"release": "develop", "hotfix": "main"}
VERSION_LINE = re.compile(r"^version:[ \t]*(\S+)[ \t]*$", re.MULTILINE)
VERSION = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$")
FULL_VERSION = re.compile(r"^((?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*))\+([1-9]\d*)$")
DATE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
SECTION = re.compile(r"^## \[([^\]]+)\]")
LINK = re.compile(r"^\[([^\]]+)\]: (\S+)\s*$")
REPO_URL = re.compile(r"^(https://github\.com/[^/]+/[^/]+)/")
COMMIT_TYPE = re.compile(r"^(feat|fix)\(")
SCOPE = "heart_rate_monitor"
MILESTONE = re.compile(r"Milestone (\d+) - ")
ANDROID_RELEASES = {31: "12", 32: "12L", 33: "13", 34: "14", 35: "15", 36: "16"}
# Paths whose changes in a merge back aren't code, so need no analyze or tests.
NOT_CODE = re.compile(r"(\.md$|^docs/|^pubspec\.yaml$|^CHANGELOG\.md$)")


@dataclass(frozen=True, order=True)
class Version:
    major: int
    minor: int
    patch: int

    @staticmethod
    def parse(text: str) -> Version | None:
        match = VERSION.match(text.strip())
        if match is None:
            return None
        return Version(*(int(part) for part in match.groups()))

    def __str__(self) -> str:
        return f"{self.major}.{self.minor}.{self.patch}"

    def next_patch(self) -> Version:
        return Version(self.major, self.minor, self.patch + 1)

    def next_minor(self) -> Version:
        return Version(self.major, self.minor + 1, 0)

    def next_major(self) -> Version:
        return Version(self.major + 1, 0, 0)


class Failed(Exception):
    """A check failed; the message says which and what to do."""


def git(*args: str, check: bool = True) -> str:
    result = subprocess.run(["git", *args], capture_output=True, text=True)
    if check and result.returncode != 0:
        raise Failed(f"git {' '.join(args)} failed: {result.stderr.strip()}")
    return result.stdout.strip() if result.returncode == 0 else ""


def ref_exists(ref: str) -> bool:
    return subprocess.run(
        ["git", "rev-parse", "--verify", "--quiet", ref], capture_output=True
    ).returncode == 0


def is_ancestor(ancestor: str, descendant: str) -> bool:
    return subprocess.run(
        ["git", "merge-base", "--is-ancestor", ancestor, descendant], capture_output=True
    ).returncode == 0


def missing_from_main(ref: str = "HEAD") -> list[str]:
    """main's commits that ref lacks, other than its merge commits. Those
    merge a release or hotfix into main, and stay on main: develop gets the
    same work by merging the branch itself, so a release cut from develop
    never contains them."""
    return git("rev-list", "--no-merges", f"{ref}..main", check=False).splitlines()


def pubspec_version(ref: str | None = None) -> tuple[Version, int] | None:
    """The version name and build number in pubspec.yaml at ref (None: the
    working tree), or None if there's no pubspec or no valid version."""
    if ref is None:
        path = Path("pubspec.yaml")
        if not path.exists():
            return None
        text = path.read_text()
    else:
        text = git("show", f"{ref}:pubspec.yaml", check=False)
    matches = VERSION_LINE.findall(text)
    if len(matches) != 1:
        return None
    full = FULL_VERSION.match(matches[0])
    if full is None:
        return None
    name = Version.parse(full.group(1))
    return None if name is None else (name, int(full.group(2)))


def release_tags() -> list[tuple[Version, str]]:
    tags = []
    for tag in git("tag", "--list", "v*").splitlines():
        version = Version.parse(tag[1:])
        if version is not None:
            tags.append((version, tag))
    return sorted(tags)


def open_branches() -> list[str]:
    """Local and origin release and hotfix branches, minus set-aside ones."""
    refs = git(
        "for-each-ref", "--format=%(refname:short)",
        "refs/heads/release", "refs/heads/hotfix",
        "refs/remotes/origin/release", "refs/remotes/origin/hotfix",
    ).splitlines()
    return [ref for ref in refs if ref and not ref.endswith("-OLD")]


def highest_build() -> int:
    """The highest build number on develop, main, their origin copies, open
    release and hotfix branches, and release tags."""
    refs = ["develop", "main", "origin/develop", "origin/main", *open_branches()]
    refs += [tag for _, tag in release_tags()]
    builds = [0]
    for ref in refs:
        if ref_exists(ref):
            version = pubspec_version(ref)
            if version is not None:
                builds.append(version[1])
    current = pubspec_version()
    if current is not None:
        builds.append(current[1])
    return max(builds)


def previous_version(base: str) -> Version | None:
    candidates = [version for version, _ in release_tags()]
    base_version = pubspec_version(base)
    if base_version is not None:
        candidates.append(base_version[0])
    return max(candidates) if candidates else None


def suggest(kind: str) -> list[str]:
    base = KINDS[kind]
    previous = previous_version(base)
    if previous is None:
        return [f"No version found on {base} or in tags; 1.0.0 is the usual first release."]
    lines = [f"Previous version: {previous}"]
    if kind == "hotfix":
        tags = release_tags()
        if not tags:
            return lines + ["No release tag yet, so there's nothing to hotfix."]
        lines.append(f"hotfix: {tags[-1][0].next_patch()} (the only choice)")
    else:
        lines.append(f"minor: {previous.next_minor()} (new features, nothing removed)")
        lines.append(f"major: {previous.next_major()} (breaking or large changes)")
        lines.append(f"patch: {previous.next_patch()} (fixes only; usually a hotfix)")
    return lines


def plan(kind: str, version_text: str) -> tuple[list[str], list[str], list[str]]:
    """Returns (errors, warnings, info lines) for cutting kind/version."""
    errors: list[str] = []
    warnings: list[str] = []
    base = KINDS[kind]

    version = Version.parse(version_text)
    if version is None:
        return [f"{version_text!r} isn't MAJOR.MINOR.PATCH, such as 1.2.0."], [], []

    current = git("branch", "--show-current")
    if current != base:
        errors.append(f"A {kind} is cut from {base}, but {current or 'a detached HEAD'} is checked out.")
    if git("status", "--porcelain"):
        errors.append("The working tree isn't clean; commit or set aside the changes first.")
    if ref_exists(f"origin/{base}"):
        behind = git("rev-list", "--count", f"{base}..origin/{base}")
        if behind != "0":
            errors.append(f"{base} is {behind} commit(s) behind origin/{base}; pull first.")

    branch = f"{kind}/{version}"
    # One release and one hotfix may be open at once, so an urgent fix
    # needn't wait for a release in testing; finishing the hotfix merges it
    # into the release. Two of the same kind may not.
    others = [ref for ref in open_branches() if ref.split("/")[-2] == kind]
    if others:
        errors.append(
            f"Another {kind} is open: " + ", ".join(others)
            + ". Finish it, or rename it with an -OLD suffix if it's abandoned."
        )
    if ref_exists(f"refs/heads/{branch}") or ref_exists(f"refs/remotes/origin/{branch}"):
        errors.append(f"{branch} already exists.")
    if ref_exists(f"refs/tags/v{version}"):
        errors.append(f"The tag v{version} already exists.")

    previous = previous_version(base)
    tags = release_tags()
    if previous is not None and version <= previous:
        errors.append(f"{version} isn't higher than the previous version, {previous}.")
    if kind == "hotfix":
        if not tags:
            errors.append("There's no release tag, so there's no release to hotfix.")
        else:
            latest, latest_tag = tags[-1]
            if version != latest.next_patch():
                errors.append(
                    f"A hotfix bumps the patch of the latest release, {latest}, so it's "
                    f"{latest.next_patch()}. Anything bigger belongs in a release."
                )
            if not is_ancestor(latest_tag, "main"):
                errors.append(f"main doesn't contain {latest_tag}; finish that release first.")
    elif previous is not None and version > previous:
        if version == previous.next_patch():
            warnings.append(
                f"{version} only bumps the patch of {previous}. Releases usually bump the "
                "minor or major version; fixes for a release go out as hotfixes."
            )
        elif version not in (previous.next_minor(), previous.next_major()):
            warnings.append(
                f"{version} skips a version: after {previous} come {previous.next_patch()}, "
                f"{previous.next_minor()} and {previous.next_major()}."
            )

    build = highest_build() + 1
    info = [
        f"branch={branch}",
        f"base={base}",
        f"version={version}+{build}",
        f"previous={previous if previous is not None else ''}",
        f"previous_tag={tags[-1][1] if tags else ''}",
    ]
    return errors, warnings, info


def set_version(full: str, path: Path = Path("pubspec.yaml")) -> None:
    if FULL_VERSION.match(full) is None:
        raise Failed(f"{full!r} isn't MAJOR.MINOR.PATCH+BUILD, such as 1.2.0+7.")
    text = path.read_text()
    if len(VERSION_LINE.findall(text)) != 1:
        raise Failed(f"{path} needs exactly one `version:` line.")
    path.write_text(VERSION_LINE.sub(f"version: {full}", text, count=1))


def changelog_sections(lines: list[str]) -> dict[str, tuple[int, int]]:
    """Maps each `## [name]` section to its (heading line, end line) span; a
    section ends at the next section or the link definitions."""
    starts = [(i, m.group(1)) for i, line in enumerate(lines) if (m := SECTION.match(line))]
    links = [i for i, line in enumerate(lines) if LINK.match(line)]
    sections = {}
    for n, (start, name) in enumerate(starts):
        later = [s for s, _ in starts[n + 1:]] + [i for i in links if i > start] + [len(lines)]
        sections[name] = (start, min(later))
    return sections


def repo_url(lines: list[str]) -> str:
    for line in lines:
        link = LINK.match(line)
        if link and (url := REPO_URL.match(link.group(2) + "/")):
            return url.group(1)
    raise Failed("CHANGELOG.md has no GitHub link to take the repository's URL from.")


def changelog_cut(version_text: str, date: str, path: Path = Path("CHANGELOG.md")) -> list[str]:
    """Returns warnings; raises Failed if the changelog can't be cut."""
    version = Version.parse(version_text)
    if version is None or DATE.match(date) is None:
        raise Failed("Usage: changelog-cut X.Y.Z YYYY-MM-DD")
    lines = path.read_text().splitlines()
    sections = changelog_sections(lines)
    if "Unreleased" not in sections:
        raise Failed(f"{path} has no `## [Unreleased]` section.")
    if str(version) in sections:
        raise Failed(f"{path} already has a [{version}] section.")
    start, end = sections["Unreleased"]
    body = lines[start + 1:end]
    while body and not body[0].strip():
        body.pop(0)
    while body and not body[-1].strip():
        body.pop()
    warnings = [] if body else ["[Unreleased] was empty: write the entry from the history."]

    url = repo_url(lines)
    earlier = [tag for v, tag in release_tags() if v < version]
    version_link = (
        f"[{version}]: {url}/compare/{earlier[-1]}...v{version}" if earlier
        else f"[{version}]: {url}/releases/tag/v{version}"
    )
    new_section = ["## [Unreleased]", "", f"## [{version}] - {date}", ""]
    new_section += body + ([""] if body else [])
    out = lines[:start] + new_section + lines[end:]

    unreleased_link = f"[Unreleased]: {url}/compare/v{version}...HEAD"
    link_lines = [i for i, line in enumerate(out) if (m := LINK.match(line)) and m.group(1) == "Unreleased"]
    if link_lines:
        out[link_lines[0]] = unreleased_link
        out.insert(link_lines[0] + 1, version_link)
    else:
        while out and not out[-1].strip():
            out.pop()
        out += ["", unreleased_link, version_link]
    path.write_text("\n".join(out) + "\n")
    return warnings


def changelog_date(version_text: str, date: str, path: Path = Path("CHANGELOG.md")) -> bool:
    """Sets the section's date; returns whether it changed."""
    if Version.parse(version_text) is None or DATE.match(date) is None:
        raise Failed("Usage: changelog-date X.Y.Z YYYY-MM-DD")
    text = path.read_text()
    heading = re.compile(rf"^## \[{re.escape(version_text)}\] - .*$", re.MULTILINE)
    if len(heading.findall(text)) != 1:
        raise Failed(f"{path} needs exactly one `## [{version_text}] - <date>` heading.")
    new = heading.sub(f"## [{version_text}] - {date}", text)
    path.write_text(new)
    return new != text


def _parse_changelog(text: str) -> tuple[list[str], dict[str, list[str]], dict[str, str]]:
    """Splits a changelog into its header, its sections (name to lines,
    heading included, without trailing blank lines) and its links."""
    lines = text.splitlines()
    sections = changelog_sections(lines)
    first = min((start for start, _ in sections.values()), default=len(lines))
    parsed = {}
    for name, (start, end) in sections.items():
        body = lines[start:end]
        while body and not body[-1].strip():
            body.pop()
        parsed[name] = body
    links = {m.group(1): m.group(2) for line in lines if (m := LINK.match(line))}
    return lines[:first], parsed, links


def _entries(body: list[str]) -> list[tuple[str, list[str]]]:
    """Splits an [Unreleased] body into (heading, entry lines) pairs: each
    `- ` bullet with the indented lines that continue it, under the `###`
    heading above it."""
    entries = []
    heading = ""
    for line in body:
        if line.startswith("### "):
            heading = line
        elif line.startswith("- "):
            entries.append((heading, [line]))
        elif line.strip() and entries and line.startswith(" "):
            entries[-1][1].append(line)
        elif line.strip():
            entries.append((heading, [line]))
    return entries


def _unreleased_since(text: str, base: str) -> list[tuple[str, list[str]]]:
    """The [Unreleased] entries in text that weren't there in base."""
    _, sections, _ = _parse_changelog(text)
    _, base_sections, _ = _parse_changelog(base)
    before = {"\n".join(lines) for _, lines in _entries(base_sections.get("Unreleased", [])[1:])}
    return [e for e in _entries(sections.get("Unreleased", [])[1:]) if "\n".join(e[1]) not in before]


def changelog_merge(ours: str, theirs: str, base: str) -> str:
    """Merges two branches' CHANGELOG.md from their merge base. Git's own
    merge can't be trusted here: it can conflict, or worse, put an entry
    added after the cut into the released section without a conflict.

    Every section from both sides, newest first, with theirs winning where
    both have one (it's the branch being merged in, with the released
    entry). [Unreleased] keeps only the entries either side added since the
    merge base, since the ones there at the cut were released. The links at
    the bottom are rebuilt, so [Unreleased] compares from the newest
    release and each release from the one before it."""
    header, our_sections, our_links = _parse_changelog(ours)
    _, their_sections, their_links = _parse_changelog(theirs)

    grouped: dict[str, list[list[str]]] = {}
    for heading, lines in _unreleased_since(ours, base) + _unreleased_since(theirs, base):
        if lines not in grouped.setdefault(heading, []):
            grouped[heading].append(lines)
    unreleased = ["## [Unreleased]"]
    for heading, entries in grouped.items():
        unreleased += ["", heading, ""] if heading else [""]
        for lines in entries:
            unreleased += lines

    versions = sorted(
        {Version.parse(name) for name in [*our_sections, *their_sections]} - {None},
        reverse=True,
    )
    others = [n for n in [*our_sections, *their_sections]
              if n != "Unreleased" and Version.parse(n) is None]
    out = header[:]
    while out and not out[-1].strip():
        out.pop()
    out += ["", *unreleased]
    for name in [str(v) for v in versions] + list(dict.fromkeys(others)):
        out += ["", *(their_sections.get(name) or our_sections[name])]

    links = {**our_links, **their_links}
    url = repo_url([f"[x]: {link}" for link in links.values()])
    rebuilt = {}
    if versions:
        rebuilt["Unreleased"] = f"{url}/compare/v{versions[0]}...HEAD"
    elif "Unreleased" in links:
        rebuilt["Unreleased"] = links["Unreleased"]
    for n, version in enumerate(versions):
        older = versions[n + 1] if n + 1 < len(versions) else None
        rebuilt[str(version)] = (
            f"{url}/compare/v{older}...v{version}" if older else f"{url}/releases/tag/v{version}"
        )
    for name, link in links.items():
        rebuilt.setdefault(name, link)
    out += [""] + [f"[{name}]: {link}" for name, link in rebuilt.items()]
    return "\n".join(out) + "\n"


def notes(version_text: str, path: Path = Path("CHANGELOG.md")) -> str:
    lines = path.read_text().splitlines()
    sections = changelog_sections(lines)
    if version_text not in sections:
        raise Failed(f"{path} has no [{version_text}] section.")
    start, end = sections[version_text]
    return "\n".join(lines[start + 1:end]).strip()


def unreleased_body(text: str) -> list[str]:
    lines = text.splitlines()
    sections = changelog_sections(lines)
    if "Unreleased" not in sections:
        return []
    start, end = sections["Unreleased"]
    return [line for line in lines[start + 1:end] if line.strip()]


def changelog_check(base: str) -> tuple[bool, list[str]]:
    """Whether the branch added lines to [Unreleased], and its feat and fix
    commit subjects."""
    merge_base = git("merge-base", base, "HEAD")
    before = set(unreleased_body(git("show", f"{merge_base}:CHANGELOG.md", check=False)))
    path = Path("CHANGELOG.md")
    after = unreleased_body(path.read_text()) if path.exists() else []
    added = any(line not in before for line in after)
    subjects = git("log", "--format=%s", f"{base}..HEAD").splitlines()
    return added, [s for s in subjects if COMMIT_TYPE.match(s)]


def check_finish() -> tuple[list[str], list[str]]:
    errors: list[str] = []
    info: list[str] = []
    branch = git("branch", "--show-current")
    match = re.match(r"^(release|hotfix)/(.+)$", branch)
    version = Version.parse(match.group(2)) if match else None
    if match is None or version is None:
        return [f"{branch or 'A detached HEAD'} isn't a release/X.Y.Z or hotfix/X.Y.Z branch."], []
    kind = match.group(1)
    if git("status", "--porcelain"):
        errors.append("The working tree isn't clean.")

    current = pubspec_version()
    if current is None:
        errors.append("pubspec.yaml has no valid `version: X.Y.Z+N` line.")
    else:
        name, build = current
        if name != version:
            errors.append(f"pubspec.yaml's version is {name}, but the branch is {version}.")
        shipped = [0]
        for ref in ["main", "origin/main", *(tag for _, tag in release_tags())]:
            if ref_exists(ref) and (v := pubspec_version(ref)) is not None:
                shipped.append(v[1])
        if build <= max(shipped):
            errors.append(
                f"Build {build} isn't higher than build {max(shipped)} on main or a tag; "
                f"set it with `release.py set-version {version}+{highest_build() + 1}`."
            )
        info.append(f"version={name}+{build}")

    path = Path("CHANGELOG.md")
    if not path.exists():
        errors.append("There's no CHANGELOG.md.")
    else:
        lines = path.read_text().splitlines()
        sections = changelog_sections(lines)
        if str(version) not in sections:
            errors.append(f"CHANGELOG.md has no [{version}] section.")
        elif not notes(str(version), path):
            errors.append(f"CHANGELOG.md's [{version}] section is empty.")
        elif kind == "release":
            errors += requirement_errors(notes(str(version), path))
        if not any((m := LINK.match(line)) and m.group(1) == str(version) for line in lines):
            errors.append(f"CHANGELOG.md has no [{version}] link at the bottom.")

    if ref_exists(f"refs/tags/v{version}"):
        errors.append(f"The tag v{version} already exists.")
    if ref_exists("main") and missing_from_main():
        errors.append("The branch doesn't contain main: merge main into it first (a hotfix landed).")
    info += [f"kind={kind}", f"branch={branch}", f"tag=v{version}"]
    return errors, info


def milestone(base: str) -> str | None:
    """The milestone a new commit's subject names, if any, following the branch.

    If the branch has commits of its own since `base`, it's the milestone in
    the newest of those that names one, or none if none of them do: a branch
    whose commits leave the milestone out goes on leaving it out. A branch
    with no commits of its own yet, such as a release just cut, follows the
    recent history instead."""
    own = git("log", "--format=%s", f"{base}..HEAD", check=False).splitlines() if ref_exists(base) else []
    subjects = own or git("log", "-50", "--format=%s", check=False).splitlines()
    for subject in subjects:
        match = MILESTONE.search(subject)
        if match:
            return match.group(1)
    return None


def subject_of(kind: str, topic: str, milestone_number: str | None) -> str:
    """`<type>(<scope>): Milestone <N> - <topic>`, or without the milestone."""
    prefix = f"Milestone {milestone_number} - " if milestone_number else ""
    return f"{kind}({SCOPE}): {prefix}{topic}"


def wrap_bullet(text: str) -> list[str]:
    import textwrap
    # No breaks at hyphens, which would split names like finish-merge.
    return textwrap.wrap(text, width=72, initial_indent="- ", subsequent_indent="  ",
                         break_on_hyphens=False, break_long_words=False)


def commit(paths: list[str], kind: str, topic: str, bullets: list[str], ai_model: str,
           milestone_number: str | None) -> str:
    """Commits exactly these paths with a message in .gitmessage's format, and
    returns the new commit's short hash. The subject names `milestone_number`,
    if given; see `milestone()`."""
    subject = subject_of(kind, topic, milestone_number)
    if len(subject) > 50:
        raise Failed(f"The subject {subject!r} is {len(subject)} characters; the limit is 50.")
    if not ai_model.strip():
        raise Failed("--ai-model is required, such as 'Claude Opus'.")
    body = [line for bullet in bullets for line in wrap_bullet(bullet)]
    message = "\n".join([subject, "", *body, "", f"[AI-Generated 100% {ai_model.strip()}]"]) + "\n"
    git("add", "--", *paths)
    result = subprocess.run(["git", "commit", "-q", "-F", "-"], input=message, text=True,
                            capture_output=True)
    if result.returncode != 0:
        raise Failed(f"git commit failed: {result.stderr.strip() or result.stdout.strip()}")
    return git("rev-parse", "--short", "HEAD")


def changed_paths() -> list[str]:
    """Paths `git status` reports, untracked ones included."""
    # -z: unquoted paths, and a rename's new path first with its old one as
    # the next entry, which is skipped. git() strips output, which would eat
    # the first entry's leading status space, so this runs git directly.
    result = subprocess.run(["git", "status", "--porcelain", "-z", "--untracked-files=all"],
                            capture_output=True, text=True, check=False)
    entries = result.stdout.split("\0")
    paths = []
    i = 0
    while i < len(entries):
        entry = entries[i]
        if len(entry) > 3:
            paths.append(entry[3:])
            if entry[0] in "RC":
                i += 1
        i += 1
    return paths


def history(since: str | None = None) -> list[str]:
    tags = release_tags()
    since = since or (tags[-1][1] if tags else None)
    span = f"{since}..HEAD" if since else "HEAD"
    merges = [line for line in git("log", "--first-parent", "--merges", "--format=%h %s", span).splitlines()
              if not re.search(r"Merge branch '(release|hotfix)/", line)]
    changes = [line for line in git("log", "--no-merges", "--format=%h %s", span).splitlines()
               if COMMIT_TYPE.match(line.split(" ", 1)[-1])]
    lines = [f"Since {since or 'the first commit'}:", "", "Merges:"]
    lines += [f"  {line}" for line in merges] or ["  (none)"]
    lines += ["", "feat and fix commits:"]
    lines += [f"  {line}" for line in changes] or ["  (none)"]
    return lines


def deployment_targets() -> dict[str, str]:
    """The minimum versions the projects set: iOS, watchOS and Android's
    minSdk. A value that differs between targets is reported as such."""
    found: dict[str, str] = {}
    pbxproj = Path("ios/Runner.xcodeproj/project.pbxproj")
    if pbxproj.exists():
        text = pbxproj.read_text()
        for key, name in (("IPHONEOS_DEPLOYMENT_TARGET", "ios"), ("WATCHOS_DEPLOYMENT_TARGET", "watchos")):
            values = set(re.findall(rf"{key} = ([0-9.]+);", text))
            if len(values) == 1:
                found[name] = values.pop()
            elif values:
                found[name] = "differs: " + ", ".join(sorted(values))
    gradle = Path("android/app/build.gradle.kts")
    if gradle.exists():
        match = re.search(r"^\s*minSdk\s*=\s*(\d+)", gradle.read_text(), re.MULTILINE)
        if match:
            found["android"] = match.group(1)
    return found


def requirements() -> list[str]:
    targets = deployment_targets()
    lines = []
    if "ios" in targets or "watchos" in targets:
        phone = f"iPhone with iOS {targets.get('ios', '?')} or later"
        watch = f"Apple Watch with watchOS {targets['watchos']} or later" if "watchos" in targets else ""
        lines.append(f"- {phone}" + (f"; {watch}." if watch else "."))
    if "android" in targets:
        api = int(targets["android"])
        release = ANDROID_RELEASES.get(api, "?")
        lines.append(f"- Android phone with Android {release} (API {api}) or later.")
    return lines


def requirement_errors(section: str) -> list[str]:
    """What a release section's Requirements say that the projects don't."""
    targets = deployment_targets()
    errors = []
    for key, label in (("ios", "iOS"), ("watchos", "watchOS")):
        if key in targets and f"{label} {targets[key]} or later" not in section:
            errors.append(f"The changelog entry doesn't say {label} {targets[key]} or later, "
                          "as the Xcode project requires.")
    if "android" in targets and f"(API {targets['android']})" not in section:
        errors.append(f"The changelog entry doesn't say API {targets['android']}, "
                      "as android/app/build.gradle.kts's minSdk requires.")
    return errors


def stale_docs(previous: str) -> list[str]:
    if not previous:
        return []
    # Whole version numbers only: 1.0.0 isn't in 11.0.0 or 1.0.01.
    pattern = r"(^|[^0-9.])" + re.escape(previous).replace("\\.", "[.]") + r"([^0-9]|$)"
    return git("grep", "-nE", pattern, "--", "*.md", ":!CHANGELOG.md", ":!docs/learning-log.md",
               ":!.claude/**", check=False).splitlines()


def readme_status(version: str, path: Path = Path("README.md")) -> bool:
    """Sets the version in README.md's Status section ("Version X.Y.Z ...");
    returns False if the section has no such sentence."""
    if not path.exists():
        return False
    text = path.read_text()
    match = re.search(r"^## Status\n(.*?)(?=^## |\Z)", text, re.MULTILINE | re.DOTALL)
    if match is None:
        return False
    section = match.group(1)
    new_section, count = re.subn(r"\bVersion \d+\.\d+\.\d+\b", f"Version {version}", section, count=1)
    if count == 0:
        return False
    path.write_text(text[:match.start(1)] + new_section + text[match.end(1):])
    return True


def parse_info(lines: list[str]) -> dict[str, str]:
    return dict(line.split("=", 1) for line in lines if "=" in line)


def fetch() -> None:
    if "origin" in git("remote").splitlines():
        git("fetch", "-q", "origin", "--prune", "--tags", check=False)


def cut(kind: str, version_text: str, date: str, accept_warnings: bool) -> int:
    fetch()
    errors, warnings, info_lines = plan(kind, version_text)
    for line in errors:
        print(f"error: {line}")
    for line in warnings:
        print(f"warning: {line}")
    if errors:
        return 1
    if warnings and not accept_warnings:
        print("Show the user each warning; rerun with --accept-warnings if they want this version.")
        return 3
    info = parse_info(info_lines)
    git("switch", "-q", "-c", info["branch"])
    set_version(info["version"])
    cut_warnings = changelog_cut(version_text, date)
    readme = readme_status(version_text)
    print("\n".join(info_lines))
    print(f"Cut {info['branch']} from {info['base']} at {git('rev-parse', '--short', 'HEAD')}.")
    print(f"pubspec.yaml: version: {info['version']}")
    print(f"CHANGELOG.md: [Unreleased] moved into [{version_text}] - {date}")
    print("README.md: " + ("Status version set" if readme else
                           "no `Version X.Y.Z` sentence in its Status section; write one"))
    print("")
    if cut_warnings:
        print("The [Unreleased] section was empty, so write the entry from this history:")
        print("\n".join(history(info.get("previous_tag") or None)))
        print("")
    print("Requirements, from the projects:")
    print("\n".join(requirements()) or "  (none found)")
    print("")
    stale = stale_docs(info.get("previous", ""))
    print(f"Docs that mention {info.get('previous') or 'the previous version'}:")
    print("\n".join(f"  {line}" for line in stale) or "  (none)")
    return 0


def release_branch() -> tuple[str, str, Version]:
    branch = git("branch", "--show-current")
    match = re.match(r"^(release|hotfix)/(.+)$", branch)
    version = Version.parse(match.group(2)) if match else None
    if match is None or version is None:
        raise Failed(f"{branch or 'A detached HEAD'} isn't a release/X.Y.Z or hotfix/X.Y.Z branch.")
    return branch, match.group(1), version


def commit_cut(ai_model: str, docs: list[str]) -> int:
    branch, kind, version = release_branch()
    allowed = {"pubspec.yaml", "CHANGELOG.md", "README.md", *docs}
    changed = changed_paths()
    unexpected = [path for path in changed if path not in allowed]
    if unexpected:
        print("error: Only the version, changelog, README and named docs may change in a cut; "
              "also changed: " + ", ".join(unexpected))
        return 1
    current = pubspec_version()
    if current is None or current[0] != version:
        print(f"error: pubspec.yaml's version isn't {version}.")
        return 1
    body = notes(str(version))
    errors = []
    if not body:
        errors.append(f"CHANGELOG.md's [{version}] section is empty.")
    if kind == "release":
        for heading in ("### Requirements", "### Known limitations"):
            if heading not in body:
                errors.append(f"CHANGELOG.md's [{version}] section has no `{heading}`.")
        errors += requirement_errors(body)
    for line in errors:
        print(f"error: {line}")
    if errors:
        return 1
    base = KINDS[kind]
    had_entries = bool(unreleased_body(git("show", f"{git('merge-base', base, 'HEAD')}:CHANGELOG.md",
                                           check=False)))
    bullets = [
        f"Set the version to {current[0]}+{current[1]}, with the next unused build number.",
        (f"Move the Unreleased changelog entries into {version}'s section" if had_entries
         else f"Write {version}'s changelog entry")
        + (", with its requirements and known limitations." if kind == "release" else "."),
    ]
    if "README.md" in changed:
        bullets.append(f"Update the README's status to {version}.")
    other_docs = [path for path in changed if path in docs]
    if other_docs:
        bullets.append("Update " + ", ".join(other_docs) + f" for {version}.")
    sha = commit([path for path in changed], "chore", f"v{version}", bullets, ai_model, milestone(base))
    print(f"Committed {sha}: v{version} on {branch}.")
    return 0


def flutter_env() -> dict[str, str]:
    import os
    env = dict(os.environ)
    env["PATH"] = f"{Path.home() / 'development/flutter/bin'}:{env.get('PATH', '')}"
    return env


def verify_config() -> int:
    current = pubspec_version()
    if current is None:
        print("error: pubspec.yaml has no valid version.")
        return 1
    result = subprocess.run(["flutter", "build", "ios", "--config-only"], capture_output=True,
                            text=True, env=flutter_env())
    if result.returncode != 0:
        print("error: flutter build ios --config-only failed:")
        print(result.stdout[-2000:] + result.stderr[-2000:])
        return 1
    config = Path("ios/Flutter/Generated.xcconfig").read_text()
    found = dict(re.findall(r"^(FLUTTER_BUILD_(?:NAME|NUMBER))=(.*)$", config, re.MULTILINE))
    expected = {"FLUTTER_BUILD_NAME": str(current[0]), "FLUTTER_BUILD_NUMBER": str(current[1])}
    for key, value in expected.items():
        print(f"{key}={found.get(key, '(missing)')}")
    if any(found.get(key) != value for key, value in expected.items()):
        print(f"error: the iOS config doesn't carry {current[0]}+{current[1]}.")
        return 1
    return 0


def hotfix_first() -> list[str]:
    """Refuses to finish a release while a hotfix is open. Finishing the
    release first would put main on X.Y.Z, and the hotfix would then take
    main back to an older version. The pre-merge checks don't use this:
    testing a release can go on meanwhile."""
    branch = git("branch", "--show-current")
    if not branch.startswith("release/"):
        return []
    hotfixes = [ref for ref in open_branches() if ref.split("/")[-2] == "hotfix"]
    if not hotfixes:
        return []
    return [f"{', '.join(hotfixes)} is open: finish it first, which merges its fix into this release."]


def finish_prepare(ai_model: str, date: str) -> int:
    fetch()
    errors, info_lines = check_finish()
    errors += hotfix_first()
    for ref in ("main", "develop"):
        if ref_exists(f"origin/{ref}") and ref_exists(ref):
            behind = git("rev-list", "--count", f"{ref}..origin/{ref}")
            if behind != "0":
                errors.append(f"{ref} is {behind} commit(s) behind origin/{ref}; the user pulls first.")
    for line in errors:
        print(f"error: {line}")
    if errors:
        return 1
    info = parse_info(info_lines)
    version = info["tag"][1:]
    if changelog_date(version, date):
        sha = commit(["CHANGELOG.md"], "docs", "release date",
                     [f"Date {version}'s changelog entry {date}, the day it's released."], ai_model,
                     milestone(KINDS[info["kind"]]))
        print(f"Committed {sha}: dated {version}'s entry {date}.")
    else:
        print(f"CHANGELOG.md: [{version}] already dated {date}.")
    print("\n".join(info_lines))
    return 0


def merge_version_file(target_version: str, branch: str) -> bool:
    """Resolves pubspec.yaml in a merge of branch into HEAD: sets the version
    line on all three sides to target_version, then merges the rest, so
    other changes (a dependency added on either side) survive. Returns
    False if the rest conflicts."""
    import tempfile
    base = git("merge-base", "HEAD", branch)
    sides = []
    with tempfile.TemporaryDirectory() as folder:
        for name, ref in (("ours", "HEAD"), ("base", base), ("theirs", branch)):
            text = git("show", f"{ref}:pubspec.yaml", check=False) + "\n"
            text = VERSION_LINE.sub(f"version: {target_version}", text, count=1)
            path = Path(folder) / name
            path.write_text(text)
            sides.append(str(path))
        result = subprocess.run(["git", "merge-file", "-p", *sides], capture_output=True, text=True)
    if result.returncode != 0:
        return False
    Path("pubspec.yaml").write_text(result.stdout)
    return True


def merge_back(branch: str, target: str, kind: str, version: Version, build: int) -> tuple[str, list[str]]:
    """Merges branch into target. Returns (commit, code paths it brought);
    raises Failed after aborting the merge if anything needs a person."""
    git("switch", "-q", target)
    subprocess.run(["git", "merge", "--no-ff", "--no-commit", branch], capture_output=True, text=True)
    if not git("rev-parse", "-q", "--verify", "MERGE_HEAD", check=False):
        raise Failed(f"git merge of {branch} into {target} didn't start.")

    merge_base = git("merge-base", "HEAD", branch)
    Path("CHANGELOG.md").write_text(changelog_merge(
        git("show", "HEAD:CHANGELOG.md"), git("show", f"{branch}:CHANGELOG.md"),
        git("show", f"{merge_base}:CHANGELOG.md", check=False)))
    git("add", "CHANGELOG.md")

    if target == "develop":
        target_version = f"{version}+{build}"
    else:
        ours = pubspec_version("HEAD")
        if ours is None:
            git("merge", "--abort", check=False)
            raise Failed(f"{target}'s pubspec.yaml has no valid version.")
        # The release keeps its version name, with a build number above the
        # hotfix's, which has just shipped.
        target_version = f"{ours[0]}+{ours[1] if ours[1] > build else highest_build() + 1}"
    if not merge_version_file(target_version, branch):
        git("merge", "--abort", check=False)
        raise Failed(f"pubspec.yaml conflicts beyond the version in {target}; merge by hand.")
    git("add", "pubspec.yaml")

    conflicts = git("diff", "--name-only", "--diff-filter=U").splitlines()
    if conflicts:
        git("merge", "--abort", check=False)
        raise Failed(f"Merging {branch} into {target} conflicts in " + ", ".join(conflicts)
                     + f": {target} changed code the {kind} also changed. Aborted; merge by hand.")
    git("commit", "-q", "--no-edit")
    code = [path for path in git("diff", "--name-only", "HEAD^1", "HEAD").splitlines()
            if not NOT_CODE.search(path)]
    return git("rev-parse", "--short", "HEAD"), code


def verify_code() -> list[str]:
    """Runs analyze and the tests; returns what failed."""
    failed = []
    for command in (["flutter", "analyze", "--fatal-infos", "--fatal-warnings"],
                    ["flutter", "test"]):
        result = subprocess.run(command, capture_output=True, text=True, env=flutter_env())
        status = "passed" if result.returncode == 0 else "FAILED"
        print(f"{' '.join(command)}: {status}")
        if result.returncode != 0:
            failed.append(" ".join(command))
            print((result.stdout + result.stderr)[-3000:])
    return failed


def finish_merge(confirmed: bool, notes_out: str | None) -> int:
    if not confirmed:
        print("error: pass --confirmed only after the user said yes to merging into main.")
        return 1
    errors, info_lines = check_finish()
    errors += hotfix_first()
    for line in errors:
        print(f"error: {line}")
    if errors:
        return 1
    branch, kind, version = release_branch()
    current = pubspec_version()
    if current is None:
        return 1
    build = current[1]
    on_origin = ref_exists(f"refs/remotes/origin/{branch}")
    entry = notes(str(version))
    import tempfile
    notes_path = Path(notes_out) if notes_out else Path(tempfile.gettempdir()) / f"pulselink-notes-{version}.md"

    git("switch", "-q", "main")
    result = subprocess.run(["git", "merge", "--no-ff", "--no-edit", branch], capture_output=True,
                            text=True)
    if result.returncode != 0:
        git("merge", "--abort", check=False)
        git("switch", "-q", branch)
        print(f"error: merging into main failed, so it was aborted: {result.stdout}{result.stderr}")
        return 2
    main_commit = git("rev-parse", "--short", "HEAD")
    tag_message = f"PulseLink {version} (build {build})\n\n{entry}\n"
    subprocess.run(["git", "tag", "-a", f"v{version}", "-F", "-"], input=tag_message, text=True,
                   check=True, capture_output=True)
    if git("describe", "--exact-match", "HEAD", check=False) != f"v{version}":
        print(f"error: v{version} isn't on main's merge commit.")
        return 1
    notes_path.write_text(entry + "\n")
    print(f"main: merged {branch} as {main_commit}, tagged v{version}.")

    targets = ["develop"]
    if kind == "hotfix":
        targets += [ref for ref in open_branches() if ref.startswith("release/") and ref != branch]
    pushes = ["main"]
    code_changed = False
    for target in targets:
        try:
            sha, code = merge_back(branch, target, kind, version, build)
        except Failed as failure:
            print(f"error: {failure}")
            print(f"main is merged and tagged; {target} isn't. {branch} is kept.")
            return 2
        print(f"{target}: merged {branch} as {sha}"
              + (f"; it brought code: {', '.join(code)}" if code else "; no code changes."))
        pushes.append(target)
        if target == "develop" and code:
            code_changed = True

    git("switch", "-q", "develop")
    failed = verify_code() if code_changed else []
    deleted = subprocess.run(["git", "branch", "-d", branch], capture_output=True, text=True)
    if deleted.returncode == 0:
        print(f"Deleted {branch}.")
    else:
        # Such as when its upstream on origin is behind it: git won't
        # delete it until that's pushed. Everything else is done.
        print(f"Kept {branch}: git branch -d refused: {deleted.stderr.strip().splitlines()[0]}")
        print(f"Delete it with `git branch -d {branch}` once origin has it.")
    print("")
    for ref in pushes:
        ahead = git("rev-list", "--count", f"origin/{ref}..{ref}", check=False) if ref_exists(f"origin/{ref}") else "all"
        print(f"{ref}: {ahead} commit(s) ahead of origin.")
    print("")
    print("For the user to run:")
    print(f"  git push origin {' '.join(pushes)} v{version}")
    if on_origin:
        print(f"  git push origin --delete {branch}")
    print(f"  gh release create v{version} --title \"PulseLink {version}\" --notes-file {notes_path}")
    print(f"Release notes: {notes_path}")
    return 4 if failed else 0


def today() -> str:
    import datetime
    return datetime.date.today().isoformat()


def option(args: list[str], name: str, required: bool = True) -> tuple[str, list[str]]:
    """Takes `name value` out of args; returns (value, the rest)."""
    if name in args:
        i = args.index(name)
        if i + 1 < len(args):
            return args[i + 1], args[:i] + args[i + 2:]
    if required:
        raise Failed(f"{name} <value> is required.")
    return "", args


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    command, args = argv[0], argv[1:]
    try:
        if command == "suggest" and len(args) == 1 and args[0] in KINDS:
            print("\n".join(suggest(args[0])))
            return 0
        if command == "plan" and len(args) == 2 and args[0] in KINDS:
            errors, warnings, info = plan(args[0], args[1])
            for line in errors:
                print(f"error: {line}")
            for line in warnings:
                print(f"warning: {line}")
            print("\n".join(info))
            return 1 if errors else 0
        if command == "set-version" and len(args) == 1:
            set_version(args[0])
            print(f"pubspec.yaml: version: {args[0]}")
            return 0
        if command == "changelog-cut" and len(args) == 2:
            for line in changelog_cut(args[0], args[1]):
                print(f"warning: {line}")
            print(f"CHANGELOG.md: [Unreleased] moved into [{args[0]}] - {args[1]}")
            return 0
        if command == "changelog-date" and len(args) == 2:
            changed = changelog_date(args[0], args[1])
            print(f"CHANGELOG.md: [{args[0]}] dated {args[1]}" + ("" if changed else " (unchanged)"))
            return 0
        if command == "changelog-merge" and len(args) in (1, 3):
            if len(args) == 3:
                ours, theirs, base = (Path(arg).read_text() for arg in args)
            else:
                merge_base = git("merge-base", "HEAD", args[0])
                ours = git("show", "HEAD:CHANGELOG.md")
                theirs = git("show", f"{args[0]}:CHANGELOG.md")
                base = git("show", f"{merge_base}:CHANGELOG.md", check=False)
            Path("CHANGELOG.md").write_text(changelog_merge(ours, theirs, base))
            print("CHANGELOG.md: merged; read it, then `git add CHANGELOG.md`")
            return 0
        if command == "changelog-check" and len(args) == 1:
            added, commits = changelog_check(args[0])
            print("unreleased=" + ("added" if added else "unchanged"))
            for subject in commits:
                print(f"commit: {subject}")
            return 0 if added or not commits else 1
        if command == "check-finish" and not args:
            errors, info = check_finish()
            for line in errors:
                print(f"error: {line}")
            print("\n".join(info))
            return 1 if errors else 0
        if command == "notes" and len(args) == 1:
            print(notes(args[0]))
            return 0
        if command == "cut" and len(args) in (2, 3) and args[0] in KINDS:
            accept = "--accept-warnings" in args[2:]
            if args[2:] and not accept:
                print(__doc__)
                return 2
            return cut(args[0], args[1], today(), accept)
        if command == "commit-cut":
            model, rest = option(args, "--ai-model")
            return commit_cut(model, rest)
        if command == "verify-config" and not args:
            return verify_config()
        if command == "finish-prepare":
            model, rest = option(args, "--ai-model")
            if rest:
                print(__doc__)
                return 2
            return finish_prepare(model, today())
        if command == "finish-merge":
            notes_out, rest = option(args, "--notes-out", required=False)
            confirmed = "--confirmed" in rest
            if [arg for arg in rest if arg != "--confirmed"]:
                print(__doc__)
                return 2
            return finish_merge(confirmed, notes_out)
        if command == "history" and len(args) <= 1:
            print("\n".join(history(args[0] if args else None)))
            return 0
        if command == "requirements" and not args:
            print("\n".join(requirements()))
            return 0
        if command == "stale-docs" and len(args) == 1:
            print("\n".join(stale_docs(args[0])))
            return 0
        if command == "next-build" and not args:
            print(highest_build() + 1)
            return 0
    except Failed as failure:
        print(f"error: {failure}")
        return 1
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
