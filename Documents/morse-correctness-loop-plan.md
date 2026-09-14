# Morse Correctness Loop — Implementation Plan

**Status:** Deterministic loop implemented  
**Saved:** August 25, 2026  
**Project:** MorseMessengerRelease_1

## Implemented deterministic loop

Run the complete automated checkpoint from the repository root:

```text
Scripts/run-morse-correctness-loop.sh
```

The command performs three gates in order:

```text
Shared Morse reference-vector tests
        ↓
macOS application integration build
        ↓
iOS application integration build
        ↓
Pass, or stop immediately at the failing gate
```

The platform-neutral implementation is in `Shared/MorseCore.swift`. It owns the
reference table, content filtering, source offsets, WPM conversion, and the complete
tone/silence event graph. Both `AudioEngine` implementations now render those events
instead of maintaining independent mapping and spacing logic.

Each `MorseToken` owns its following boundary gap. A boundary is therefore exactly
three units between characters or exactly seven units between words; the renderer
cannot append a three-unit character gap and then add seven more units for a space.

The automated suite in `Tests/MorseCoreTests/MorseCoreTests.swift` verifies:

- A–Z, 0–9, and every supported punctuation mapping
- Case normalization
- One-unit dots and three-unit dashes
- One-unit element gaps
- Three-unit total character gaps
- Seven-unit total word gaps
- The 50-unit start-to-start `PARIS PARIS` reference
- `1.2 / WPM` at 5, 15, 20, and 25 WPM
- Filtering of unsupported content and normalization of whitespace
- Preservation of source offsets for UI highlighting
- Word-boundary rendering in text-to-Morse output
- Cancellation before another event can be scheduled

Initial implementation result on August 25, 2026: eight test groups passed with
zero failures; unsigned Debug integration builds passed for macOS and iOS.

## Automated stop condition

The deterministic checkpoint passes only when all reference vectors pass and the
same shared core compiles inside both application targets. Any failed test or build
terminates the script with a nonzero status. Listening and instrument checkpoints
remain separate human gates because they evaluate the rendered physical output.

## Autonomous outer agentic loop

The deterministic checkpoint can now be operated by a bounded autonomous controller:

```text
Scripts/run-morse-agentic-loop.sh
```

Its state graph is:

```text
Observe: run authoritative gate
        ↓
Evaluate result ────────────────────────── pass → Complete
        │
        fail
        ↓
Diagnose and act with Codex
        ├── changed → record state → Observe again
        ├── blocked → human escalation
        └── no change → human escalation

Repair budget exhausted → human escalation
Policy violation → human escalation
```

This is the agentic layer: the failure output becomes an observation; Codex interprets
that state and chooses a bounded correction; the controller then independently runs
the authoritative gate again. The model cannot declare success by itself.

The controller uses Codex non-interactive mode with structured output and the
`workspace-write` sandbox. It does not use unrestricted access. The official basis
for these options is the [Codex non-interactive mode documentation](https://learn.chatgpt.com/docs/non-interactive-mode).

Default safety boundaries:

- At most three repair attempts; configure with `--max-repairs`.
- No commit, push, network access, destructive command, or test weakening is authorized.
- Tests, verification scripts, controller code, schema, and documentation are immutable
  to the repair agent.
- The repair agent may change only the shared Morse implementation, the two platform
  renderers/coordinators, and their Xcode integration references.
- Pre-existing dirty-worktree changes are recorded and must be preserved.
- Actual workspace changes are measured independently of the agent's report.
- Any out-of-allowlist change stops the loop for human review.
- Every transition, prompt, failure log, agent event stream, and structured response is
  saved under `.morse-agent-loop/<UTC timestamp>/`.

Useful commands:

```text
# Inspect the graph, prerequisites, budget, and allowlist without executing anything
Scripts/run-morse-agentic-loop.sh --dry-run

# Run with the default configured Codex model and three-repair budget
Scripts/run-morse-agentic-loop.sh

# Set a smaller repair budget
Scripts/run-morse-agentic-loop.sh --max-repairs 1

# Test controller branching without invoking Codex
python3 -m unittest discover -s Tests/AgenticLoopTests -v
```

Exit status `0` means the independent deterministic gate passed. Exit status `2`
means the loop stopped safely and requires human review; `state.json` records why.

## Revised hybrid loop

```text
Automated mapping and timing tests
        ↓
Human listening and transcription
        ↓
Optional oscilloscope measurements
        ↓
Record results and diagnose failures
        ↓
Adjust code and repeat
```

## Oscilloscope calibration patterns

A future debug-only Audio QA mode should generate fixed patterns:

| Pattern | Measurement |
|---|---|
| Continuous tone for 2 seconds | Tone frequency and waveform stability |
| `EEEEE` | Dot duration and inter-character spacing |
| `TTTTT` | Dash duration and inter-character spacing |
| `H` | One-unit inter-element spacing |
| `A` | Dot-to-dash 1:3 ratio |
| `E E` | Seven-unit total word spacing |
| Repeated `PARIS` | Overall WPM calibration |
| Start/stop burst | Clipping, latency, and unwanted residual audio |

The screen should display the selected WPM, expected frequency, unit duration, and expected measurement values.

## Expected timing values

The unit duration is:

```text
unit = 1.2 / WPM seconds
```

| Speed | Unit/dot | Dash | Character gap | Word gap |
|---:|---:|---:|---:|---:|
| 5 WPM | 240 ms | 720 ms | 720 ms | 1,680 ms |
| 15 WPM | 80 ms | 240 ms | 240 ms | 560 ms |
| 20 WPM | 60 ms | 180 ms | 180 ms | 420 ms |
| 25 WPM | 48 ms | 144 ms | 144 ms | 336 ms |

The word gap is seven units total—not a three-unit character gap followed by another seven units.

## Measurement procedure

### Tone frequency

1. Select the continuous-tone calibration pattern.
2. Set frequency to 500, 800, or 1,200 Hz.
3. Measure several cycles in the stable center of the waveform.
4. Calculate or use the scope's automatic frequency measurement.
5. Compare measured and requested frequency.

Recommended acceptance tolerance:

```text
±2% of requested frequency
```

For an 800 Hz tone, that means approximately 784–816 Hz. A tighter tolerance can be adopted after observing actual device and scope performance.

### Dot and dash duration

1. Select `EEEEE` or `TTTTT`.
2. Trigger on the rising edge of the first tone envelope.
3. Measure from the beginning of the raised-cosine envelope until its return to baseline.
4. Compare the result with one unit for a dot or three units for a dash.
5. Measure several pulses, not only one.

Because the app intentionally applies short attack and release ramps, frequency should be measured in the stable center of the pulse. Pulse duration includes the complete envelope.

Recommended timing tolerance:

```text
±5%, or ±2 ms—whichever is greater
```

### Spacing

Use:

- `H` for one-unit element gaps
- `EEEEE` for three-unit character gaps
- `E E` for the seven-unit word gap

Measure between the end of one tone envelope and the beginning of the next. At least three occurrences should be measured where the pattern permits.

### Overall WPM

Measure repeated `PARIS` sequences.

A standard `PARIS` word represents 50 timing units:

```text
PARIS duration = 60 / WPM seconds
```

Examples:

- 5 WPM: 12 seconds
- 15 WPM: 4 seconds
- 20 WPM: 3 seconds
- 25 WPM: 2.4 seconds

This provides an end-to-end check that individual timing values combine correctly.

## Optional waveform-quality observations

The oscilloscope operator can also record:

- Symmetrical waveform around zero
- Stable amplitude during each pulse
- Smooth attack and release
- No visible DC offset
- No unexpected discontinuity between samples
- No truncated first or final cycle
- No extra pulses during silence
- No lingering signal after Stop
- Consistent amplitude between dots and dashes

FFT-capable scopes may optionally inspect harmonic content, but this should not be required for the initial loop.

## Connection safety

Prefer a headphone or line-level output through an appropriate adapter or isolated audio interface. Use the oscilloscope's high-impedance input.

Do not connect an earth-referenced oscilloscope ground directly to powered or bridged speaker terminals unless the output circuit and grounding arrangement are known to be safe. Built-in device speakers are better evaluated by listening; electrical measurements should use a suitable audio output or isolated interface.

## Measurement record

Each instrument checkpoint should capture:

- Platform and device
- OS version
- Application build
- Audio adapter or interface
- Oscilloscope model
- Sample rate
- Requested WPM and frequency
- Expected value
- Measured value
- Percentage error
- Pass/fail
- Waveform observations
- Screenshot or photograph of the scope trace, when practical

The test harness or report template can calculate percentage error automatically after the human enters the measurement.

## When to inject the checkpoint

Oscilloscope testing should be requested when:

- Morse timing code changes
- Tone generation or envelope code changes
- Audio sample rate or buffer construction changes
- A listener reports distorted rhythm or pitch
- A new platform or output path is introduced
- A release candidate is being approved

It need not run after unrelated UI, website, documentation, or AI-story changes.

## Instrument checkpoint stop condition

The optional checkpoint passes when:

- Frequency is within the agreed tolerance.
- Dot duration is one unit within tolerance.
- Dash duration is three units within tolerance.
- Element, character, and word spacing measure 1, 3, and 7 units.
- Repeated measurements are consistent.
- `PARIS` produces the expected overall WPM.
- No unexplained pulses, truncation, or waveform discontinuities appear.
- Stop leaves no residual output.

The human listener remains the final judge of intelligibility and comfort; the oscilloscope provides objective confirmation of the physical waveform. No Morse decoder is required.

## Implementation boundary

No implementation has been started. The next session should begin by reviewing this plan, defining the automated test architecture and development sequence, and then obtaining confirmation before changing application code.
