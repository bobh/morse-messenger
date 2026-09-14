#!/usr/bin/env python3
"""Bounded autonomous observe-diagnose-act-verify loop for Morse correctness."""

from __future__ import annotations

import argparse
import dataclasses
import datetime as dt
import fnmatch
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
from typing import Callable, Sequence


COMPLETE = "complete"
BLOCKED = "blocked"
CHANGED = "changed"
NO_CHANGE = "no_change"

ALLOWED_AGENT_PATHS = (
    "Shared/MorseCore.swift",
    "MorseMessenger_ios/AudioEngine.swift",
    "MorseMessenger_ios/ContentView.swift",
    "MorseMessenger_ios/MorseMessengerApp.xcodeproj/project.pbxproj",
    "MorseMessenger_mac/AudioEngine.swift",
    "MorseMessenger_mac/ContentView.swift",
    "MorseMessenger_mac/MorseMessengerApp.xcodeproj/project.pbxproj",
)


@dataclasses.dataclass(frozen=True)
class VerificationResult:
    passed: bool
    return_code: int
    log_path: str
    fingerprint: str


@dataclasses.dataclass(frozen=True)
class RepairResult:
    outcome: str
    diagnosis: str
    changed_files: tuple[str, ...] = ()
    tests_run: tuple[str, ...] = ()
    next_action: str = ""


class StateRecorder:
    def __init__(self, path: Path) -> None:
        self.path = path
        self.data: dict[str, object] = {
            "status": "running",
            "transitions": [],
        }

    def transition(self, state: str, **details: object) -> None:
        transitions = self.data["transitions"]
        assert isinstance(transitions, list)
        transitions.append(
            {
                "timestamp": dt.datetime.now(dt.timezone.utc).isoformat(),
                "state": state,
                **details,
            }
        )
        self.data["status"] = state if state in (COMPLETE, BLOCKED) else "running"
        self._write()

    def _write(self) -> None:
        self.path.parent.mkdir(parents=True, exist_ok=True)
        temporary = self.path.with_suffix(".tmp")
        temporary.write_text(json.dumps(self.data, indent=2) + "\n", encoding="utf-8")
        temporary.replace(self.path)


class AgenticLoop:
    """Pure state machine; command execution is supplied by adapters."""

    def __init__(
        self,
        verify: Callable[[int], VerificationResult],
        repair: Callable[[int, VerificationResult], RepairResult],
        recorder: StateRecorder,
        max_repairs: int,
    ) -> None:
        self.verify = verify
        self.repair = repair
        self.recorder = recorder
        self.max_repairs = max_repairs

    def execute(self) -> str:
        repairs = 0
        verification_number = 0

        while True:
            verification_number += 1
            self.recorder.transition("observe", verification=verification_number)
            result = self.verify(verification_number)
            self.recorder.transition(
                "evaluate",
                verification=verification_number,
                passed=result.passed,
                return_code=result.return_code,
                log=result.log_path,
                failure_fingerprint=None if result.passed else result.fingerprint,
            )

            if result.passed:
                self.recorder.transition(
                    COMPLETE,
                    reason="authoritative deterministic gate passed",
                    repairs=repairs,
                    verifications=verification_number,
                )
                return COMPLETE

            if repairs >= self.max_repairs:
                self.recorder.transition(
                    BLOCKED,
                    reason="repair budget exhausted",
                    repairs=repairs,
                    last_failure_fingerprint=result.fingerprint,
                )
                return BLOCKED

            repairs += 1
            self.recorder.transition(
                "diagnose_act",
                repair=repairs,
                failure_fingerprint=result.fingerprint,
            )
            repair = self.repair(repairs, result)
            self.recorder.transition(
                "agent_result",
                repair=repairs,
                outcome=repair.outcome,
                diagnosis=repair.diagnosis,
                changed_files=list(repair.changed_files),
                tests_run=list(repair.tests_run),
                next_action=repair.next_action,
            )

            if repair.outcome != CHANGED:
                self.recorder.transition(
                    BLOCKED,
                    reason=(
                        "agent requested human escalation"
                        if repair.outcome == BLOCKED
                        else "agent made no repair; another identical verification would not add evidence"
                    ),
                    repairs=repairs,
                )
                return BLOCKED


class ProductionAdapters:
    def __init__(
        self,
        root: Path,
        run_dir: Path,
        model: str | None,
        allowed_paths: Sequence[str],
    ) -> None:
        self.root = root
        self.run_dir = run_dir
        self.model = model
        self.allowed_paths = tuple(allowed_paths)
        self.schema = root / "Scripts" / "morse-agent-result.schema.json"
        self.prior_diagnoses: list[str] = []

    def verify(self, number: int) -> VerificationResult:
        log_path = self.run_dir / f"verify-{number}.log"
        with log_path.open("wb") as log:
            process = subprocess.run(
                [str(self.root / "Scripts" / "run-morse-correctness-loop.sh")],
                cwd=self.root,
                stdout=log,
                stderr=subprocess.STDOUT,
                check=False,
            )
        content = log_path.read_bytes()
        return VerificationResult(
            passed=process.returncode == 0,
            return_code=process.returncode,
            log_path=str(log_path),
            fingerprint=hashlib.sha256(content).hexdigest()[:16],
        )

    def repair(self, number: int, failure: VerificationResult) -> RepairResult:
        before = workspace_snapshot(self.root)
        result_path = self.run_dir / f"agent-result-{number}.json"
        events_path = self.run_dir / f"agent-events-{number}.jsonl"
        stderr_path = self.run_dir / f"agent-stderr-{number}.log"
        prompt_path = self.run_dir / f"agent-prompt-{number}.txt"
        prompt = self._prompt(number, failure)
        prompt_path.write_text(prompt, encoding="utf-8")

        command = [
            "codex",
            "exec",
            "--ephemeral",
            "--sandbox",
            "workspace-write",
            "--approve-for-me",
            "--cd",
            str(self.root),
            "--output-schema",
            str(self.schema),
            "--output-last-message",
            str(result_path),
            "--json",
        ]
        if self.model:
            command.extend(["--model", self.model])
        command.append("-")

        with events_path.open("wb") as stdout, stderr_path.open("wb") as stderr:
            process = subprocess.run(
                command,
                cwd=self.root,
                input=prompt.encode("utf-8"),
                stdout=stdout,
                stderr=stderr,
                check=False,
            )

        if process.returncode != 0 or not result_path.exists():
            return RepairResult(
                outcome=BLOCKED,
                diagnosis=f"Codex invocation failed with exit code {process.returncode}",
                next_action=f"Inspect {stderr_path}",
            )

        try:
            payload = json.loads(result_path.read_text(encoding="utf-8"))
            repair = RepairResult(
                outcome=str(payload["outcome"]),
                diagnosis=str(payload["diagnosis"]),
                changed_files=tuple(str(item) for item in payload["changes"]),
                tests_run=tuple(str(item) for item in payload["tests_run"]),
                next_action=str(payload["next_action"]),
            )
        except (KeyError, TypeError, json.JSONDecodeError) as error:
            return RepairResult(
                outcome=BLOCKED,
                diagnosis=f"Codex returned invalid structured output: {error}",
                next_action=f"Inspect {result_path}",
            )

        after = workspace_snapshot(self.root)
        actual_changes = changed_paths(before, after)
        disallowed = sorted(
            path for path in actual_changes if not matches_any(path, self.allowed_paths)
        )
        if disallowed:
            return RepairResult(
                outcome=BLOCKED,
                diagnosis="Agent changed files outside the Morse repair allowlist",
                changed_files=tuple(sorted(actual_changes)),
                tests_run=repair.tests_run,
                next_action="Human review required for: " + ", ".join(disallowed),
            )

        if repair.outcome == CHANGED and not actual_changes:
            return RepairResult(
                outcome=NO_CHANGE,
                diagnosis="Agent reported a repair but produced no workspace change",
                tests_run=repair.tests_run,
                next_action="Inspect the agent event log",
            )

        self.prior_diagnoses.append(repair.diagnosis)
        return dataclasses.replace(repair, changed_files=tuple(sorted(actual_changes)))

    def _prompt(self, number: int, failure: VerificationResult) -> str:
        failure_text = bounded_log_excerpt(Path(failure.log_path))
        prior = "\n".join(f"- {item}" for item in self.prior_diagnoses) or "- None"
        allowed = "\n".join(f"- {path}" for path in self.allowed_paths)
        return f"""You are repair iteration {number} in a bounded Morse-correctness loop.

Objective:
Diagnose the deterministic gate failure below, make the smallest safe correction, and run focused checks. The outer controller will independently rerun the complete authoritative gate after you finish.

Required behavior:
- Inspect the failure and relevant repository code before editing.
- Preserve all pre-existing user changes.
- Change only files in this allowlist:
{allowed}
- Do not modify tests, verification scripts, this controller, schemas, or documentation.
- Do not weaken assertions, skip checks, change expected Morse reference values, commit, push, use network access, or run destructive commands.
- Keep the repair strictly within Morse mapping, timing, filtering, playback scheduling, cancellation, or the listed Xcode integrations.
- If the failure is environmental, ambiguous, outside the allowlist, or unsafe to repair autonomously, return outcome `blocked` without editing.
- Return outcome `changed` only if you actually changed an allowlisted file.

Previous diagnoses from this run:
{prior}

Failure fingerprint: {failure.fingerprint}
Failure log: {failure.log_path}

Failure output excerpt:
-----
{failure_text}
-----
"""


def bounded_log_excerpt(path: Path, limit: int = 24_000) -> str:
    text = path.read_text(encoding="utf-8", errors="replace")
    if len(text) <= limit:
        return text
    half = limit // 2
    return text[:half] + "\n... output truncated by controller ...\n" + text[-half:]


def dirty_paths(root: Path) -> set[str]:
    tracked = subprocess.run(
        ["git", "diff", "--name-only", "-z", "HEAD", "--"],
        cwd=root,
        stdout=subprocess.PIPE,
        check=True,
    ).stdout
    untracked = subprocess.run(
        ["git", "ls-files", "--others", "--exclude-standard", "-z"],
        cwd=root,
        stdout=subprocess.PIPE,
        check=True,
    ).stdout
    return {
        item.decode("utf-8")
        for item in (tracked + untracked).split(b"\0")
        if item
    }


def workspace_snapshot(root: Path) -> dict[str, str]:
    snapshot: dict[str, str] = {}
    for relative in dirty_paths(root):
        path = root / relative
        if path.is_file():
            snapshot[relative] = hashlib.sha256(path.read_bytes()).hexdigest()
        else:
            snapshot[relative] = "<deleted-or-non-file>"
    return snapshot


def changed_paths(before: dict[str, str], after: dict[str, str]) -> set[str]:
    return {
        path
        for path in set(before) | set(after)
        if before.get(path) != after.get(path)
    }


def matches_any(path: str, patterns: Sequence[str]) -> bool:
    return any(fnmatch.fnmatchcase(path, pattern) for pattern in patterns)


def parser() -> argparse.ArgumentParser:
    result = argparse.ArgumentParser(
        description="Run a bounded autonomous Codex repair loop around Morse correctness gates."
    )
    result.add_argument("--max-repairs", type=int, default=3)
    result.add_argument("--model", help="Optional explicit Codex model; otherwise use configured default.")
    result.add_argument(
        "--artifacts-dir",
        type=Path,
        default=Path(".morse-agent-loop"),
        help="Directory for state, prompts, logs, and structured agent results.",
    )
    result.add_argument(
        "--dry-run",
        action="store_true",
        help="Validate prerequisites and print the graph without running tests or Codex.",
    )
    return result


def main(argv: Sequence[str] | None = None) -> int:
    args = parser().parse_args(argv)
    if args.max_repairs < 0:
        print("--max-repairs must be zero or greater", file=sys.stderr)
        return 2

    root = Path(__file__).resolve().parent.parent
    required = [
        root / "Scripts" / "run-morse-correctness-loop.sh",
        root / "Scripts" / "morse-agent-result.schema.json",
    ]
    missing = [str(path) for path in required if not path.exists()]
    if missing or shutil.which("codex") is None:
        print("Missing prerequisite: " + ", ".join(missing or ["codex"]), file=sys.stderr)
        return 2

    if args.dry_run:
        print("observe -> evaluate -> complete")
        print("                    \\-> diagnose_act -> agent_result -> observe")
        print("                                         \\-> blocked")
        print(f"repair budget: {args.max_repairs}; sandbox: workspace-write")
        print("allowed agent paths:")
        for path in ALLOWED_AGENT_PATHS:
            print(f"  {path}")
        return 0

    run_id = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    artifacts = args.artifacts_dir
    if not artifacts.is_absolute():
        artifacts = root / artifacts
    run_dir = artifacts / run_id
    run_dir.mkdir(parents=True, exist_ok=False)

    recorder = StateRecorder(run_dir / "state.json")
    recorder.transition(
        "initialized",
        run_id=run_id,
        root=str(root),
        max_repairs=args.max_repairs,
        model=args.model or "configured default",
        sandbox="workspace-write",
        initial_dirty_paths=sorted(dirty_paths(root)),
        allowed_agent_paths=list(ALLOWED_AGENT_PATHS),
    )
    adapters = ProductionAdapters(root, run_dir, args.model, ALLOWED_AGENT_PATHS)
    outcome = AgenticLoop(
        verify=adapters.verify,
        repair=adapters.repair,
        recorder=recorder,
        max_repairs=args.max_repairs,
    ).execute()

    print(f"Morse agentic loop: {outcome}")
    print(f"Run artifacts: {run_dir}")
    return 0 if outcome == COMPLETE else 2


if __name__ == "__main__":
    raise SystemExit(main())
