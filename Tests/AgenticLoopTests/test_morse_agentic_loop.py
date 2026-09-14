import importlib.util
from pathlib import Path
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[2] / "Scripts" / "morse_agentic_loop.py"
SPEC = importlib.util.spec_from_file_location("morse_agentic_loop", SCRIPT)
assert SPEC and SPEC.loader
loop_module = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = loop_module
SPEC.loader.exec_module(loop_module)


def verification(passed: bool, fingerprint: str = "failure"):
    return loop_module.VerificationResult(
        passed=passed,
        return_code=0 if passed else 1,
        log_path="fixture.log",
        fingerprint=fingerprint,
    )


class AgenticLoopTests(unittest.TestCase):
    def recorder(self, directory: str):
        return loop_module.StateRecorder(Path(directory) / "state.json")

    def test_pass_stops_without_calling_agent(self):
        with tempfile.TemporaryDirectory() as directory:
            repair_calls = []
            machine = loop_module.AgenticLoop(
                verify=lambda _: verification(True),
                repair=lambda *_: repair_calls.append(True),
                recorder=self.recorder(directory),
                max_repairs=3,
            )

            self.assertEqual(machine.execute(), loop_module.COMPLETE)
            self.assertEqual(repair_calls, [])

    def test_failure_repair_and_authoritative_retest_reaches_complete(self):
        with tempfile.TemporaryDirectory() as directory:
            results = iter([verification(False), verification(True)])
            machine = loop_module.AgenticLoop(
                verify=lambda _: next(results),
                repair=lambda *_: loop_module.RepairResult(
                    outcome=loop_module.CHANGED,
                    diagnosis="Corrected total word gap",
                    changed_files=("Shared/MorseCore.swift",),
                ),
                recorder=self.recorder(directory),
                max_repairs=3,
            )

            self.assertEqual(machine.execute(), loop_module.COMPLETE)

    def test_blocked_agent_escalates_without_another_verification(self):
        with tempfile.TemporaryDirectory() as directory:
            verify_calls = []

            def verify_once(_):
                verify_calls.append(True)
                return verification(False)

            machine = loop_module.AgenticLoop(
                verify=verify_once,
                repair=lambda *_: loop_module.RepairResult(
                    outcome=loop_module.BLOCKED,
                    diagnosis="Failure is outside the repair allowlist",
                ),
                recorder=self.recorder(directory),
                max_repairs=3,
            )

            self.assertEqual(machine.execute(), loop_module.BLOCKED)
            self.assertEqual(len(verify_calls), 1)

    def test_repair_budget_is_a_hard_stop(self):
        with tempfile.TemporaryDirectory() as directory:
            repairs = []

            def repair(*_):
                repairs.append(True)
                return loop_module.RepairResult(
                    outcome=loop_module.CHANGED,
                    diagnosis="Tried bounded correction",
                    changed_files=("Shared/MorseCore.swift",),
                )

            machine = loop_module.AgenticLoop(
                verify=lambda number: verification(False, f"failure-{number}"),
                repair=repair,
                recorder=self.recorder(directory),
                max_repairs=2,
            )

            self.assertEqual(machine.execute(), loop_module.BLOCKED)
            self.assertEqual(len(repairs), 2)

    def test_allowlist_matching(self):
        self.assertTrue(
            loop_module.matches_any("Shared/MorseCore.swift", loop_module.ALLOWED_AGENT_PATHS)
        )
        self.assertFalse(
            loop_module.matches_any("Scripts/run-morse-correctness-loop.sh", loop_module.ALLOWED_AGENT_PATHS)
        )
        self.assertFalse(
            loop_module.matches_any("Tests/MorseCoreTests/MorseCoreTests.swift", loop_module.ALLOWED_AGENT_PATHS)
        )


if __name__ == "__main__":
    unittest.main()
