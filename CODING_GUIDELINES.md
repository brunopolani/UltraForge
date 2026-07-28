# UltraForge Coding Guidelines

## Purpose

These rules are written primarily for Codex and also apply to contributors.
They define how to change UltraForge safely and reviewably. Read
[ULTRAFORGE_CONTEXT.md](ULTRAFORGE_CONTEXT.md) before working, consult
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for component ownership, and check
[ULTRAFORGE_ROADMAP.md](ULTRAFORGE_ROADMAP.md) before expanding scope.

## Core rules

1. Inspect the current code, branch, status, and diff before modifying anything.
2. Read the relevant existing analysis and nearby implementations completely.
3. Keep patches small, focused, and reversible.
4. Preserve upstream behavior unless the task explicitly and narrowly changes it.
5. Preserve normal/default behavior when introducing an optional feature.
6. Avoid unnecessary abstractions and new architecture for a local problem.
7. Reuse existing state machines, drivers, timers, command framing, and storage paths.
8. Keep functions focused; separate policy decisions from hardware operations.
9. Avoid blocking delays and busy waits in runtime paths.
10. Preserve Ultra/Lite and host-platform portability where the existing code supports it.
11. Maintain compatibility with upstream protocols, settings, DFU, and clients unless a reviewed migration is part of the task.
12. Document architectural decisions and rejected alternatives when they affect future work.
13. Avoid speculative refactoring, mass formatting, and unrelated cleanup.
14. Build before finishing any source change unless the user explicitly prohibits a build.
15. Test the hypothesis before adding persistence, protocol commands, or client UI.
16. Separate proof-of-concept code from production features in scope, naming, validation, and documentation.
17. Explain the reason for a change, the behavior preserved, and remaining uncertainty.
18. Never commit, tag, push, publish, or open a pull request automatically.

## Before editing

Run:

```sh
git branch --show-current
git rev-parse HEAD
git status --short
git diff --check
git diff
```

Then:

- identify existing user changes and preserve them;
- locate repository-specific instructions;
- inspect call sites, headers, state variables, and lifecycle functions;
- check whether the same problem is already solved elsewhere;
- determine which claims require hardware rather than build-only validation;
- state assumptions that materially affect behavior.

Do not infer that generated files match the current source.

## Code structure

- Prefer one clear state owner.
- Use file-local `static` state unless other modules genuinely need access.
- Expose the smallest API that expresses the required operation.
- Keep hardware setup/teardown symmetrical.
- Do not bypass NRFX state with direct register writes unless the existing
  architecture requires it and the consequences are understood.
- Preserve reference-counted resources such as the LF HFCLK request.
- Avoid hidden persistence, implicit protocol changes, or behavior tied to
  unrelated settings.
- Keep comments focused on why a constraint exists, not a line-by-line
  translation of the code.
- Do not rename unrelated functions or move files as incidental cleanup.

## Git

- Work from the intended base branch and record its SHA.
- Use one branch for one concern.
- Keep upstream synchronization separate from features and fixes.
- Do not discard a dirty worktree or overwrite untracked files.
- Never use destructive reset/checkout operations without explicit authorization.
- Do not add generated `firmware/objects/` content to Git.
- Do not modify vendored `firmware/nrf52_sdk/` files incidentally.
- Before handoff, run `git diff --check`, inspect `git status --short`, and review
  the complete diff.

Recommended branch names:

```text
feature/<kebab-case-name>
fix/<kebab-case-name>
poc/<kebab-case-name>
docs/<kebab-case-name>
chore/<kebab-case-name>
upstream/<kebab-case-name>
```

## Commits

- Do not commit unless explicitly requested.
- When requested, make atomic commits with no unrelated files.
- Prefer Conventional Commit-style subjects when they accurately describe scope,
  for example `power:`, `fix:`, `docs:`, `build:`, or `ci:`.
- Explain compatibility, migration, hardware evidence, and recovery implications
  in the commit body when relevant.
- Never amend, squash, rebase shared work, or force-push without explicit direction.
- Never commit secrets, credential/tag captures, production keys, or private
  hardware identifiers.

## Testing

Match evidence to risk:

| Change | Minimum expected validation |
| --- | --- |
| Markdown only | Link/path review, Markdown structure review, `git diff --check` |
| Python CLI | Locked environment, Ruff, Pyrefly, and relevant tests |
| Native tools | Configure/build plus relevant tests |
| Firmware logic | Clean target build and static diff review |
| RF, sleep, wake, button, USB, BLE, LED, flash, or power behavior | Firmware build plus real-hardware tests |
| Settings/storage | Layout/size check, migration, reset, downgrade, and hardware persistence tests |
| Protocol | Framing, invalid input, compatibility, transport, and client tests |
| Bootloader/DFU | Recovery-first review, signed artifact validation, and target hardware tests |
| CI/release | Least-privilege review and non-publishing dry run |

Rules:

- Record target, board revision, source SHA/diff, compiler, commands, artifacts,
  and results.
- Clearly say “not tested on hardware” when that is true.
- Do not turn a successful compile into a hardware-behavior claim.
- Rebuild after the final source edit; do not package stale output.
- Verify archives with `unzip -t` and publish a checksum when handing off a DFU.
- Test defaults and rollback, not only the new enabled path.

## Debugging

- Reproduce before changing behavior.
- Trace the complete call path from event source to state transition.
- Distinguish a System OFF wake/reset animation from a runtime gesture action;
  startup feedback can run before the main loop observes a held button.
- Inspect hardware polarity, pull configuration, peripheral state, and reset
  reasons rather than relying on names.
- Use `RESETREAS`, `GPREGRET2`, structured logs, and measured current where
  relevant.
- Change one hypothesis at a time.
- Prefer temporary instrumentation that is easy to remove.
- Do not leave sensitive tag data, keys, device identifiers, or verbose debug
  paths in production code.
- When a build fails, distinguish source errors from host-tooling, packaging, and
  permission failures.

## Animations

- Inspect `rgb_marquee.c`, its header, board LED polarity, PWM ownership, and
  current callers before adding an effect.
- Prefer a nonblocking state machine driven by existing timers.
- Do not add long `bsp_delay_ms()` loops to ordinary runtime paths.
- Keep total duration bounded and document it.
- Define start, cancellation, completion, and restoration behavior.
- Restore the active slot or owning UI state when an effect ends.
- Mode confirmation must represent the resulting state, not the requested
  transition; for Bag Mode, LEDs 1 and 8 red mean RF wake disabled and green
  means RF wake enabled.
- Prevent competing USB, field, battery, slot, or shutdown effects from
  reconfiguring PWM concurrently.
- Use existing color constants; document approximations such as
  `RGB_YELLOW` for orange.
- For full-white output, use the board's real `RGB_WHITE` selection and an
  existing safe drive level; never infer white from a mixed UI color.
- For active-low PWM outputs, set both the safe high/off pin-idle configuration
  and the sequence-value polarity bit. The NRFX inverted-pin flag alone does not
  invert PWM sequence polarity.
- Feed the watchdog and continue processing USB, BLE, RFID, logs, and timers.
- Hardware-test visual timing and polarity on each claimed target.

## Power management

- Distinguish System ON idle from System OFF reset/wake.
- Do not treat ordinary RAM as authoritative across System OFF. Audit all
  bootloader and application retention-register masks before assigning a bit.
- Preserve the existing `sleep_timer_start()` gates for USB, BLE, active tag
  emulation, and reader field unless the task explicitly changes policy.
- Keep normal upstream wake behavior as the baseline.
- Configure or remove System OFF wake at the peripheral level; interrupt masking
  is not a substitute.
- Use existing teardown functions such as `tag_emulation_sense_end()` when they
  maintain driver state and resource balance.
- Pair teardown with the existing balanced inverse. For Bag Mode,
  `tag_emulation_sense_run()` restores slot-eligible HF/LF sensing and relies on
  the owners' state guards to avoid double initialization.
- If an exclusive runtime mode performs complete RF teardown, re-arm sensing
  through that guarded inverse at the final Bag-OFF System OFF boundary; do not
  assume an earlier startup or mode transition still owns the peripherals.
- Preserve GPREGRET ownership: GPREGRET0 is used by DFU; GPREGRET2 bit 0 is the
  LF reset marker; Bag Mode uses GPREGRET2 bit 1. Clear only owned bits.
- Keep the LF-present reset workaround unchanged in normal mode.
- Do not uninitialize GPIOTE globally when button wake must remain available.
- Preserve USB/VBUS wake unless a reviewed mode explicitly changes it.
- Place irreversible teardown after cancellable shutdown behavior, or provide a
  correct reinitialization path.
- Measure current and verify reset reasons on hardware.
- Do not create a new power-management architecture for one mode.

## Button handling

- Confirm physical pin, logical label, pull, and active polarity.
- In this repository, Ultra `BUTTON_1` is logical B and `BUTTON_2` is logical A;
  both use pulldowns and are active high.
- On the tested Ultra, simultaneous A+B is a hardware-level forced restart
  gesture. Treat it as reserved and never assign it to application behavior.
- Long-hold A owns the existing RFID/NFC field-generator behavior. Do not reuse
  either button's long press for Bag Mode.
- Reuse the existing GPIOTE and 50 ms debounce path where practical.
- Keep the shared 50 ms debounce timer dedicated to debounce; use a separate
  one-shot timer when a gesture must remain armed across later GPIO edges.
- Do not infer that a visible animation proves a chord handler exists. Trace
  reset reason handling, startup feedback, press/release classification, and
  action dispatch separately.
- If raw GPIO polling is required for a chord, define its interaction with
  debounced press/release events explicitly.
- Use wrap-safe app-timer difference functions for holds.
- A long-hold action must fire once, latch, and require a complete release before
  rearming.
- When a multi-press sequence delays normal actions, replay them in order after
  timeout or wrong input and suppress them only if the sequence completes.
- Preserve single-button behavior and the reserved simultaneous A+B restart.
- Keep sequence prefixes symmetric and replay buffered actions in their original
  order: A-B-A is Bag Mode and B-A-B is Flashlight Mode.
- Treat disabled application actions separately from hardware wake capability.
- Test press order, release order, bounce, reset-held buttons, shutdown
  cancellation, and repeated holds.
- A runtime-exclusive mode must retain a documented physical recovery path,
  keep watchdog/required transport servicing alive, and avoid energizing RF for
  indicator-only feedback. Flashlight Mode reserves A+B hardware reset for
  recovery while individual debounced releases adjust brightness.

## Settings and persistence

- Do not add persistence merely because a runtime proof of concept works.
- Define defaults, migration, downgrade, reset, corruption, and recovery behavior first.
- Verify `sizeof` and bit-field layout with the actual target compiler.
- Consume reserved storage only through an explicit versioned migration.
- Keep fixed protocol payloads compatible unless a versioned client change is coordinated.
- Prefer existing FDS helpers and save semantics.
- Ensure factory/settings reset returns optional safety modes to a recoverable default.
- Test power loss and repeated writes where relevant.

## Protocol, BLE, USB, and clients

- Preserve the existing data-frame format and status/error conventions.
- Check command-ID collisions before adding a command.
- Validate length, range, state, and malformed input.
- Keep feature semantics consistent over BLE and USB transports.
- Do not modify mobile or CLI interfaces before firmware behavior and command
  contracts stabilize.
- Maintain recovery when a mode affects wake or connectivity.
- Document compatibility and version requirements.

## Documentation

- Keep [ULTRAFORGE_CONTEXT.md](ULTRAFORGE_CONTEXT.md) current-state only.
- Put plans and unchecked work in [ULTRAFORGE_ROADMAP.md](ULTRAFORGE_ROADMAP.md).
- Put component relationships and sequences in
  [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).
- Record engineering working rules here rather than duplicating them elsewhere.
- Use repository-relative links.
- Distinguish verified behavior, reported behavior, inference, and proposal.
- Do not claim hardware support without recorded evidence.
- Preserve upstream attribution and inherited history.
- Update documentation in the same change when architecture or user-visible
  behavior changes.
- Add an architecture decision record or an explicit decision section for
  persistent formats, protocol compatibility, bootloader/DFU, wake policy, and
  release/security boundaries.
- Publish application DFU binaries as GitHub Release assets rather than tracked
  `dist/` files. Validate their Nordic manifest and checksum after the final
  copy.
- Synchronize official upstream only through a dated branch and reviewed pull
  request. Never force-push, auto-resolve conflicts, or auto-merge upstream.

## Code review

Review in this order:

1. Scope: does the diff do only what was requested?
2. Baseline: is default/upstream behavior preserved?
3. State: is ownership clear and are transitions complete?
4. Hardware: are polarity, peripheral lifecycle, clocks, and wake sources correct?
5. Concurrency: can interrupts, timers, main-loop work, or animations race?
6. Recovery: can the user disable or recover from the feature?
7. Compatibility: are settings, protocol, DFU, targets, and clients preserved?
8. Timing: are waits bounded and nonblocking where required?
9. Validation: was the final source built and was hardware behavior actually tested?
10. Documentation: do context, architecture, roadmap, and handoff claims match code?
11. Hygiene: are generated, vendored, secret, and unrelated files excluded?

Do not approve based solely on a small diff. A small power or GPIO change can
have large hardware consequences.

## Codex handoff checklist

Before finishing:

- [ ] State the outcome first.
- [ ] List modified files.
- [ ] Explain the important state machine or architectural decision.
- [ ] Report exact build/test commands and results.
- [ ] Separate build evidence from hardware evidence.
- [ ] Report remaining risks and intentionally deferred work.
- [ ] Show or summarize the final diff as requested.
- [ ] Confirm that no commit was made unless explicitly requested.
