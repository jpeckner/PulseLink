---
name: error-handling-review
description: Reviews PulseLink changes against the project's error-handling rule (typed results at the data layer, try/finally cleanup, specific catches, commented non-catches, failure tests). Use when asked to review error handling, and before committing changes to lib/ that add async calls, cleanup code (close, dispose, stop, cancel), catch blocks, stream subscriptions, or data-layer implementations.
---

# Error-handling review

Dart has no checked exceptions and no lint can tell what throws, so this review and the failure tests are the check. The rule it enforces is the "Error handling" section of `CLAUDE.md`, kept in sync with the build plan. Read that section first.

`tool/error_handling_scan.py` finds what a pattern can find. It reports findings, which are definite rule breaks on changed lines. It also lists what needs judgment: the changed lines to check, and cleanup and typed results without tests. Your part is that judgment. A finding in the scan is a finding in your report: don't argue it away.

## 1. Scan

```bash
python3 tool/error_handling_scan.py [--base <branch>] [<range> | <path> ...]
```

- With no arguments, it scans everything on this branch that isn't on `develop`, plus uncommitted and untracked changes.
- If the user named files, a directory or a commit range (`A...B`), pass those.
- If the branch's base isn't `develop`, pass `--base`.
- It skips generated files. Review the Pigeon contracts in `pigeons/` and the hand-written native code behind them yourself, against the same rule, with `ErrorTracker` in place of `TrackerService`.

The scan's findings cover:
- a bare `catch` or one catching an `Error`;
- `throw e` instead of `rethrow`;
- an empty catch block;
- `print` or `developer.log` in `lib/`;
- a `TrackerService` created outside `main()`, or taken as an optional argument;
- `final _ =` or a lint `ignore` without a reason;
- `super.close()` or `super.dispose()` after an `await` and outside a `finally`;
- async cleanup with no test using a failing dependency, and typed-result cases no test mentions.

## 2. Read and judge

Read each file under "Files to read in full" in full, not just the diff: a cleanup bug is usually about what runs after the changed line. For each item under "To check", and anything else you see while reading, work out a concrete failure: which call throws, what's skipped or leaked as a result, and what the user would see. Drop anything you can't turn into a concrete failure.

**Cleanup paths** (`[cleanup]` items: `close()`, `dispose()`, `stop()` and `cancel()`)
- Every step that must happen is in a `finally`, or nothing before it can throw.
- Steps that can't throw (`Timer.cancel()`) come before ones that can, when skipping them would leave something able to fire later.
- A Future created now and awaited later has an error handler attached at once: `Future.wait`, or `await` straight away. Otherwise its failure is reported as unhandled while the code awaits something else.
- A call that could throw before returning a Future is wrapped in `Future.sync`, so it fails the same way as an async failure.
- The original error still reaches the caller: no `catch` that only exists to make cleanup finish.

**Data-layer boundary** (`lib/data/` implementations calling packages such as Pigeon platform channels)
- Expected failures (Bluetooth off, permission denied, out of range, a failed write) are caught as specific types and returned as a typed sealed result, not thrown through the interface.
- The lints check that callers switch on every case and don't throw results away; check that each `final _ = ...;` and `// ignore:` reason holds.

**Catch blocks** (`[catch]` items)
- The error is turned into a result, reported, or rethrown.
- An error that shouldn't happen is reported through the injected `TrackerService` as non-fatal, and its test checks the report with `RecordingTrackerService`.
- Expected failures and normal events aren't reported as errors; note them with its `logInfo()`, if at all.

**Deliberately uncaught exceptions**
- Each has a short comment at that call saying why it's left uncaught and what handles it.

**Futures and streams** (`[unawaited]` and `[listen]` items)
- `unawaited(...)` and fire-and-forget calls either can't fail or have a comment saying what happens if they do.
- `listen(...)` on a stream that can emit errors has an `onError`, or a comment saying where those errors go.
- Every subscription and timer is cancelled on every exit path.

**Tests** (the "Tests" items)
- Every new or changed cleanup path has a test where a dependency fails. `test/helpers/failing_strap_data_source.dart` covers `StrapDataSource`; add similar helpers for other dependencies.
- Each case of a new typed result has a test.

## 3. Report

- List the scan's findings and yours, most severe first. For each, give:
  - its `file:line`;
  - the rule it breaks;
  - the concrete failure;
  - a suggested fix.
- If there are no findings, say so plainly, and name what was reviewed.
- Don't change code unless asked. Fixes still follow the no-assertions rule.
