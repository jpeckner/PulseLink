#!/usr/bin/env python3
# Copyright (c) 2026 Justin Peckner
# SPDX-License-Identifier: MIT
# See the LICENSE file in the project root for the full license text.

"""The mechanical half of cutting and finishing releases and hotfixes.

The `cut-release-or-hotfix` and `finish-release-or-hotfix` skills
(`.claude/skills/`) run this; docs/git-workflow.md's "Releases" and
"Hotfixes" sections describe the process. It never commits, merges, tags or
pushes: it checks, computes and edits files, and the skills do the rest.

Usage:
  release.py suggest <release|hotfix>
      The next patch, minor and major versions, and which fit the kind.
  release.py plan <release|hotfix> <X.Y.Z>
      Checks a cut can start here (branch, clean tree, not behind origin,
      no other release or hotfix open, a version higher than the last one)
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
  release.py notes <X.Y.Z>
      Prints CHANGELOG.md's [X.Y.Z] section, for the GitHub release.
  release.py next-build
      Prints the next unused build number.

Branches whose names end in `-OLD` were set aside (see "Shelving" in
docs/git-workflow.md), so they don't count as open releases, and their
build numbers never shipped.

Exit codes: 0 ok (warnings may be printed), 1 a check failed, 2 bad usage.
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
    others = open_branches()
    if others:
        errors.append(
            "Another release or hotfix is open: " + ", ".join(others)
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
        if not any((m := LINK.match(line)) and m.group(1) == str(version) for line in lines):
            errors.append(f"CHANGELOG.md has no [{version}] link at the bottom.")

    if ref_exists(f"refs/tags/v{version}"):
        errors.append(f"The tag v{version} already exists.")
    if ref_exists("main") and not is_ancestor("main", "HEAD"):
        errors.append("The branch doesn't contain main: merge main into it first (a hotfix landed).")
    info += [f"kind={kind}", f"branch={branch}", f"tag=v{version}"]
    return errors, info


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
