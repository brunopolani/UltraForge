# UltraForge Roadmap

## Roadmap policy

This roadmap records direction, priority, and completion state. It does not claim
that unchecked features exist or promise delivery dates. Detailed architecture
belongs in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md); current verified state
belongs in [ULTRAFORGE_CONTEXT.md](ULTRAFORGE_CONTEXT.md).

Priority labels:

| Priority | Meaning |
| --- | --- |
| **P0** | Required for correctness, safe recovery, or a trustworthy baseline |
| **P1** | High-value work after the baseline is safe and reproducible |
| **P2** | Planned improvement with no immediate correctness dependency |
| **Future** | Direction requiring a proposal and acceptance criteria before implementation |

Checklist completion means evidence exists in the repository or project handoff.
An unchecked item is not implemented.

## Phase 1 — Safe Bag Mode and reproducible baseline

### Bag Mode — P0

- [x] Trace HF, LF, button, and USB System OFF wake paths.
- [x] Prove that interrupt masking alone is not the correct RF teardown.
- [x] Identify `tag_emulation_sense_end()` as the complete HF/LF teardown.
- [x] Commit the always-enabled proof of concept.
- [x] Verify the always-enabled proof of concept on a real Chameleon Ultra.
- [x] Hardware-test simultaneous A+B and identify it as a reserved forced-restart
  gesture while awake and sleeping.
- [x] Identify long-hold A as the existing RFID/NFC field-generator control and
  reserve both buttons' long presses from Bag Mode.
- [x] Remove application A+B and long-hold Bag Mode gesture handling.
- [x] Implement non-overlapping A-B-A short presses within two seconds, delaying
  intermediate actions until completion, timeout, or wrong input.
- [x] Fix the OFF transition to restore slot-eligible HF/LF sensing through
  `tag_emulation_sense_run()`.
- [x] Retain Bag Mode across System OFF resets in conflict-free GPREGRET2 bit 1;
  preserve bit 0 for the LF reset marker and GPREGRET0 for DFU.
- [x] Account for the button-wake animation running before runtime gesture
  handling when the device starts in System OFF.
- [x] Ensure one toggle per hold and rearm only after both buttons are released.
- [ ] Confirm normal single-button actions and the reserved A+B restart remain unchanged.
- [x] Clean-build the exact corrected runtime-toggle source.
- [ ] Test toggle enable and disable on owned Ultra hardware.
- [x] Verify Bag Mode blocks HF wake.
- [x] Verify Bag Mode blocks LF wake, including the tested shutdown/wake cycle.
- [ ] Verify either physical button and USB still wake the device.
- [x] Verify normal RF wake and restoration after disabling Bag Mode.
- [ ] Repeat the complete ON/OFF RF-wake acceptance cycle twice without rebooting.
- [ ] Verify retained state across button wake and ordinary software reset, plus
  OFF default after complete power loss.
- [ ] Measure and record System OFF current.
- [ ] Decide whether the A-B-A short sequence remains the production local control.
- [ ] Keep persistence, commands, and clients out until the runtime behavior passes.

### RGB feedback — P0

- [x] Implement a timer-driven yellow/orange blink and sparkle prototype.
- [x] Append nonblocking 400 ms endpoint confirmation: LEDs 1 and 8 red when RF
  wake is disabled, green when it is enabled.
- [ ] Validate LED polarity, approximately 1–1.5 second duration, and visual result.
- [ ] Validate PWM ownership with USB idle/open, slot, RF-field, and shutdown effects.
- [ ] Confirm the animation does not starve USB, BLE, RFID, timers, or watchdog feed.
- [ ] Decide whether production feedback should distinguish enable from disable.
- [ ] Remove or simplify the prototype if hardware evidence does not justify its complexity.

### Flashlight Mode — P0

- [x] Implement non-overlapping B-A-B short presses within two seconds using the
  shared buffered sequence recognizer.
- [x] Illuminate all eight LEDs with PWM-controlled `RGB_WHITE`; leave P1.01 off
  so PWM does not own the HF/LF status-indicator pin.
- [x] Suspend tag/reader RF, BLE advertising/connection, RGB/slot/USB effects,
  and System OFF while preserving USB event draining and watchdog service.
- [x] Start at maximum brightness and use short A/B releases to move up/down
  through fixed 20/40/60/80/99 brightness levels.
- [x] Preserve the existing A+B hardware reset as the Flashlight exit path;
  individual A/B presses remain in Flashlight Mode.
- [x] Hardware-test B-A-B entry, stepped A/B controls, A+B exit, and illumination
  of all eight main LEDs. The earlier full-on field/status indicator was also
  tested but is intentionally disabled in the current RF-wake fix.
- [x] Hardware-test initial 99-level output.
- [x] Hardware-test restored HF/LF wake after normal boot, Bag Mode ON/OFF, and
  Flashlight teardown/reset using the repeated acceptance sequence.
- [x] Hardware-test RF inactivity, USB behavior, watchdog operation, and A+B
  reset recovery.
- [x] Verify retained Bag Mode is unchanged across Flashlight entry/reset.

### Build system and tooling — P0

- [x] Install Arm GNU Toolchain 15.2.Rel1 permanently.
- [x] Install nRF Util and the `nrf5sdk-tools` and `device` commands permanently.
- [x] Compile the Ultra application with the permanent toolchain.
- [x] Generate and integrity-check `ultra-dfu-app.zip`.
- [ ] Install and record a permanent compatible `mergehex`.
- [ ] Correct or replace the macOS-incompatible `firmware/build.sh` shebang.
- [ ] Clean-build the full Ultra bootloader/application/SoftDevice pipeline.
- [ ] Reproduce a Lite build without claiming hardware validation.
- [ ] Pin/reference a reproducible toolchain for contributors and CI.
- [ ] Record artifact hashes, source SHA, target, and tool versions for every test build.

### Testing — P0

- [ ] Create a checked-in manual hardware test matrix for sleep/wake changes.
- [ ] Record board model and revision with every hardware result.
- [ ] Capture `RESETREAS`/`GPREGRET2` evidence during wake-source testing.
- [ ] Test HF-only, LF-only, dual, disabled, and empty slots.
- [ ] Test battery, USB, BLE-connected, BLE-disconnected, and cold/warm-reset states.
- [ ] Define which firmware changes require Ultra and Lite builds.
- [ ] Add regression tests where host-side testing is feasible.

### Documentation — P0

- [x] Create detailed Bag Mode analysis.
- [x] Create repository improvement plan.
- [x] Establish project context, roadmap, coding guidelines, and architecture documents.
- [x] Reconcile the root README and contributing guide with UltraForge identity.
- [x] Add UltraForge v0.1.0 changelog and upstream attribution.
- [x] Add supported local/mobile DFU build and flashing guidance.
- [ ] Add a hardware-test report template.

## Phase 2 — Wake policy and developer-facing controls

Phase 2 starts only after Phase 1 Bag Mode behavior and recovery are verified.

### Wake Manager — P1

- [ ] Write a design proposal using the existing wake-source inventory.
- [ ] Define a small policy interface without replacing Nordic power management.
- [ ] Keep wake-source ownership in existing NFCT, LPCOMP, GPIOTE, USB, and sleep modules.
- [ ] Define normal-mode behavior as the compatibility baseline.
- [ ] Model enabled wake sources explicitly: HF, LF, buttons, and USB.
- [ ] Define transition ordering, cancellation, and reinitialization rules.
- [ ] Preserve balanced NRFX state and LF HFCLK references.
- [ ] Add unit-testable policy decisions where possible.
- [ ] Migrate Bag Mode only after behavior matches the hardware-tested implementation.

### Bag Mode production integration — P1

- [ ] Decide whether Bag Mode should persist across reset.
- [ ] If persistence is approved, verify `settings_data_t` size/layout with the actual ARM compiler.
- [ ] Design version migration and downgrade behavior.
- [ ] Add protocol commands only after command IDs and compatibility are reviewed.
- [ ] Preserve the fixed `GET_DEVICE_SETTINGS` payload unless a versioned change is designed.
- [ ] Define reset/factory-reset recovery semantics.
- [ ] Add CLI support after firmware commands stabilize.
- [ ] Add BLE/mobile controls only after protocol behavior stabilizes.

### Developer Mode — P1

- [ ] Define the developer problem and current limitations before selecting behavior.
- [ ] Specify safety, recovery, power, logging, and compatibility requirements.
- [ ] Decide whether it is a runtime state, build configuration, or tooling workflow.
- [ ] Produce an architecture proposal and hardware test plan.
- [ ] Implement only after the proposal is accepted.

### CLI improvements — P1

- [ ] Make `software/pyproject.toml` and `software/uv.lock` the documented dependency path.
- [ ] Define supported Python versions based on CI evidence.
- [ ] Run Ruff, Pyrefly, and tests through one deterministic environment.
- [ ] Improve device discovery and DFU error reporting.
- [ ] Add Bag Mode controls only after stable firmware commands exist.
- [ ] Preserve compatibility with existing command framing and clients.

### BLE protocol — P1

- [ ] Document current BLE NUS transport and command framing.
- [ ] Define protocol compatibility/versioning policy.
- [ ] Inventory command-ID ownership and reserved ranges.
- [ ] Add malformed-frame and disconnect/reconnect tests.
- [ ] Review security and pairing behavior before new control surfaces.
- [ ] Keep feature semantics transport-independent where possible.

### CI — P1

- [ ] Replace untrusted `pull_request_target` code execution with read-only `pull_request` CI.
- [ ] Remove package-write permission from ordinary firmware validation.
- [ ] Separate validation, toolchain publication, releases, and Pages deployment.
- [ ] Pin third-party actions and builder images immutably.
- [ ] Add timeouts, concurrency cancellation, and stable check names.
- [ ] Validate Ultra and Lite artifacts without publishing from PRs.
- [ ] Add deterministic Python and native-tool checks.
- [ ] Add Markdown, link, YAML, and repository-template checks.

## Phase 3 — Product modes and cross-platform quality

Each mode requires a written problem statement, wake/power policy, recovery path,
compatibility assessment, and hardware acceptance test before implementation.

### Travel Mode — P2

- [ ] Define how Travel Mode differs from Bag Mode.
- [ ] Specify RF, button, USB, BLE, persistence, and recovery behavior.
- [ ] Determine whether it composes with or replaces power profiles.
- [ ] Review transport/security implications.
- [ ] Implement only through the accepted Wake Manager boundary.

### Power Profiles — P2

- [ ] Inventory current timers, peripherals, clocks, and power states.
- [ ] Define measurable profile goals and unchanged default behavior.
- [ ] Specify profile interactions with RF emulation, reader mode, BLE, USB, LEDs, and watchdog.
- [ ] Establish current-consumption and wake-latency measurements.
- [ ] Add profiles incrementally with rollback and compatibility tests.

### RGB improvements — P2

- [ ] Define single ownership for concurrent LED effects.
- [ ] Replace blocking legacy animations incrementally where hardware behavior is preserved.
- [ ] Make animation cancellation and restoration explicit.
- [ ] Provide portable color/effect behavior for Ultra and Lite.
- [ ] Add deterministic timing tests where practical.
- [ ] Preserve RF-field, slot, battery, USB, and shutdown meanings.

### Mobile app — P2

- [ ] Identify the maintained mobile client and ownership.
- [ ] Document current protocol compatibility.
- [ ] Add no UI until firmware commands and semantics are stable.
- [ ] Design recovery-first controls for power/wake modes.
- [ ] Test BLE reconnect, stale state, version mismatch, and unsupported firmware.
- [ ] Keep mobile changes in a separate repository/change scope when applicable.

### Cross-platform tooling — P2

- [ ] Define supported macOS, Linux, and Windows versions.
- [ ] Make firmware tool installation reproducible on Apple silicon and x86_64 hosts.
- [ ] Resolve `lsusb`, Bash, `mergehex`, and path assumptions.
- [ ] Validate Python CLI and native tools on supported operating systems.
- [ ] Provide clear diagnostics for missing toolchain components.
- [ ] Avoid requiring global tools when a locked/project-local path is viable.

### Build system improvements — P2

- [ ] Separate compilation, packaging, merge, and archive stages.
- [ ] Make target, versions, signing key, and output directory explicit inputs.
- [ ] Avoid destructive removal of unrelated artifacts.
- [ ] Validate expected outputs and fail with actionable messages.
- [ ] Support reproducible local and CI invocation.
- [ ] Record compiler and packaging versions in build metadata.

### Releases — P2

- [x] Publish the first hardware-tested UltraForge application DFU as v0.1.0.
- [x] Add tag-driven DFU release automation with checksums.
- [x] Add reviewed weekly/manual upstream synchronization without auto-merge.
- [ ] Define UltraForge versioning and compatibility policy.
- [ ] Establish production signing-key ownership and storage.
- [ ] Protect release tags and release environments.
- [ ] Build releases from immutable tags.
- [ ] Publish target-specific artifacts, checksums, and source SHA.
- [ ] Add provenance/attestation where feasible.
- [ ] Document rollback and recovery before the first supported release.
- [ ] Preserve inherited Chameleon Ultra release history without presenting it as UltraForge releases.

## Future — proposals required

These areas are explicitly not committed implementations.

### Wake and power

- [ ] Evaluate whether additional wake policies are justified by measured use cases.
- [ ] Consider hardware-in-the-loop power and wake regression testing.
- [ ] Consider automated reset-reason and current-consumption capture.

### Developer experience

- [ ] Evaluate a supported debug/logging workflow after Developer Mode is defined.
- [ ] Evaluate simulator or host-side seams for policy/state-machine tests.
- [ ] Evaluate upstream contribution-back for generally useful fixes.

### Protocol and clients

- [ ] Evaluate protocol capability discovery and negotiated versions.
- [ ] Evaluate coordinated CLI, BLE, and mobile release compatibility.
- [ ] Avoid adding commands or settings for speculative features.

## Completion gates

A phase is complete only when:

1. code and documentation agree;
2. required builds pass from a recorded toolchain;
3. applicable hardware tests are recorded;
4. recovery and compatibility behavior are documented;
5. generated artifacts identify their source;
6. the maintainer has explicitly accepted any persistence, protocol, or release-policy change.
