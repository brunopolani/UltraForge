# UltraForge Project Context

## Purpose and authority

This file records the current, verified state of UltraForge. It is the first
document a new contributor or Codex session should read. It describes what
exists now, not possible future features.

Use these documents together:

- [ULTRAFORGE_CONTEXT.md](ULTRAFORGE_CONTEXT.md) — current project state and
  operating procedures.
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — current technical architecture
  and explicitly separated extension boundaries.
- [ULTRAFORGE_ROADMAP.md](ULTRAFORGE_ROADMAP.md) — planned work; roadmap entries
  are not current capabilities.
- [CODING_GUIDELINES.md](CODING_GUIDELINES.md) — engineering rules for Codex and
  contributors.
- [BAG_MODE_ANALYSIS.md](BAG_MODE_ANALYSIS.md) — detailed sleep, wake, and Bag
  Mode research against the upstream baseline.
- [CODEX_SESSION_HANDOFF.md](CODEX_SESSION_HANDOFF.md) — historical session
  record. It may contain stale snapshots and is not authoritative over this file
  or the checked-out source.

When documentation and code disagree, inspect the current branch, diff, and
hardware evidence before changing either.

## Project vision

UltraForge is an independent, open-source downstream firmware project based on
Chameleon Ultra. Its present goal is to establish a maintainable, testable base
for carefully scoped firmware improvements while preserving upstream behavior,
hardware compatibility, attribution, and recovery paths.

UltraForge is not the official Chameleon Ultra firmware and does not imply
endorsement by the upstream maintainers.

## Repository information

| Item | Current value |
| --- | --- |
| Local repository | `/Users/jakubmierzejewski/Projects/codex/UltraForge` |
| Origin | `https://github.com/brunopolani/UltraForge.git` |
| Upstream | `https://github.com/RfidResearchGroup/ChameleonUltra.git` |
| Active feature branch | `feature/bag-mode-toggle` |
| Current HEAD | `e72c329b2a1de67a6c977966dc9d4550e77ad145` |
| HEAD description | `power: add proof-of-concept RF wake disable` |
| Upstream baseline | `f349dbe`, tagged `v2.2.0` in this checkout |
| Primary MCU | Nordic nRF52840 |
| SoftDevice | S140 7.2.0 |
| Firmware targets present | Chameleon Ultra and Chameleon Lite |

UltraForge v0.1.0 firmware changes are concentrated in:

- `firmware/application/src/app_main.c`
- `firmware/application/src/ble_main.c`
- `firmware/application/src/ble_main.h`
- `firmware/application/src/rgb_marquee.c`
- `firmware/application/src/rgb_marquee.h`

Review their history and nearby code before modifying them.

## Development philosophy

- Preserve upstream behavior by default.
- Establish a hardware-tested proof of concept before designing persistence,
  commands, clients, or generalized frameworks.
- Prefer the smallest change that tests one hypothesis.
- Reuse existing drivers, state machines, timers, and recovery paths.
- Keep firmware, repository infrastructure, and upstream synchronization in
  separate changes.
- Treat build success as necessary but not sufficient; RF, sleep, wake, button,
  USB, BLE, and power behavior require hardware evidence.
- Do not commit generated firmware, captured credentials, production signing
  material, or incidental changes to the vendored Nordic SDK.

See [CODING_GUIDELINES.md](CODING_GUIDELINES.md) for the complete working rules.

## Hardware currently owned and tested

| Hardware | Ownership/test state | Evidence |
| --- | --- | --- |
| Chameleon Ultra | Owned and used for real-hardware v0.1.0 acceptance testing | Normal operation, Bag Mode, Flashlight Mode, RF wake policy, USB processing, and watchdog service passed |
| Chameleon Lite | Source and build target are present, but no owned/tested Lite hardware is recorded | Do not claim Lite hardware validation. |
| Other revisions, clones, or derivatives | Not recorded as owned or tested | Treat as unsupported until identified and tested. |

The hardware report confirms the core proof-of-concept result: fully ending tag
sensing before System OFF prevents RF wake. The handoff does not contain a
complete per-source measurement log, current trace, board serial, or formal test
matrix. Future claims should record those details.

## Development environment

### Host

| Component | Current installation |
| --- | --- |
| Host OS | macOS on Apple silicon |
| Observed OS | macOS 27.0, Darwin arm64 |
| Shell | zsh; firmware scripts use Bash |
| Project Python environment | Repository-root `.venv` |
| Python observed in `.venv` | Python 3.14.6 |
| Python package observed | `pyserial==3.5` |
| Python project requirement | `software/pyproject.toml` declares Python `>=3.9` |

The root `.venv` is the current local device/tooling environment. The Python CLI
also has locked project metadata in `software/pyproject.toml` and
`software/uv.lock`; use `uv` for reproducible CLI development rather than
assuming the root `.venv` is a complete CLI development environment.

### ARM GNU Toolchain

The permanent, hardware-build-tested compiler is:

```text
Arm GNU Toolchain 15.2.Rel1
arm-none-eabi-gcc 15.2.1 20251203
/opt/arm/arm-gnu-toolchain-15.2.rel1-darwin-arm64-arm-none-eabi/
```

Set:

```sh
GNU_INSTALL_ROOT=/opt/arm/arm-gnu-toolchain-15.2.rel1-darwin-arm64-arm-none-eabi/bin/
```

The Homebrew `arm-none-eabi-gcc` 16.1.0 formula is also installed, but it was not
usable for this Nordic SDK build because it lacked the target newlib C library
headers. Failures included missing `stdint.h`, `string.h`, and `sys/stat.h`.

### Nordic tooling

| Tool | Permanent location/version | Purpose |
| --- | --- | --- |
| nRF Util core | `/opt/homebrew/bin/nrfutil`, 8.2.0 | Command host |
| `nrf5sdk-tools` | Installed persistently under `~/.nrfutil`, version 1.1.0 | nRF5 SDK DFU package, keys, settings, DFU, and Zigbee commands |
| `device` | Installed persistently under `~/.nrfutil`, version 2.19.4 | Device discovery, programming, and recovery |
| `lsusb` | `/opt/homebrew/bin/lsusb` | DFU device detection in flashing scripts |
| `mergehex` | Required by the full `firmware/build.sh` pipeline, but not currently found on `PATH` | Merge settings, application, bootloader, and SoftDevice HEX files |

The application-only DFU package does not require `mergehex`. The full-image
pipeline does.

## Build process

### Current validated application build

From `firmware/application`:

```sh
GNU_INSTALL_ROOT=/opt/arm/arm-gnu-toolchain-15.2.rel1-darwin-arm64-arm-none-eabi/bin/ \
  make -j
```

Expected outputs are placed in `firmware/objects/`:

- `application.out`
- `application.hex`
- `application.bin`

Generate an Ultra application DFU package:

```sh
cd firmware/objects
nrfutil nrf5sdk-tools pkg generate \
  --hw-version 0 \
  --key-file ../../resource/dfu_key/chameleon.pem \
  --application application.hex \
  --application-version 1 \
  --sd-req 0x0100 \
  ultra-dfu-app.zip
unzip -t ultra-dfu-app.zip
shasum -a 256 ultra-dfu-app.zip
```

The repository key is development material inherited from upstream. Do not
present it as a production trust root.

### Full firmware pipeline

`firmware/build.sh` builds the bootloader and application, generates application
and full DFU packages, creates bootloader settings, merges HEX images, and emits
a binaries archive. It supports:

```sh
CURRENT_DEVICE_TYPE=ultra
CURRENT_DEVICE_TYPE=lite
```

Current local limitations:

- The script shebang is `#!/bin/env bash`, which is not valid on this macOS host;
  invoke it as `bash firmware/build.sh` until corrected in a separately reviewed
  build-system change.
- `mergehex` is not currently available on `PATH`, so the complete merge/archive
  stage is not locally validated.
- Only the Ultra application build and application DFU package have been
  validated in the current environment.

The repository also provides Docker Compose targets:

```sh
cd firmware
docker compose up --pull=always build-ultra
docker compose up --pull=always build-lite
```

These currently reference the upstream builder image and have not been recorded
as the local path used for the Bag Mode build.

Generated content under `firmware/objects/` is ignored by Git and must be rebuilt
after source changes. Treat existing artifacts as stale unless their source SHA,
diff, toolchain, and packaging command are recorded.

## Flashing process

The application DFU path is:

```sh
cd firmware
bash flash-dfu-app.sh
```

The script:

1. attempts to enter DFU using `resource/tools/enter_dfu.py`;
2. otherwise asks the user to power the device off, hold Button B, and connect
   USB;
3. waits for USB VID:PID `1915:521f`;
4. distinguishes Ultra from Lite;
5. programs `objects/<target>-dfu-app.zip` using:

```sh
nrfutil device program --firmware <package> --traits nordicDfu
```

`flash-dfu-full.sh` follows the same sequence with the full DFU package. Do not
use the full-image route until the full build pipeline and recovery procedure are
validated. Always confirm target identity and retain a known recovery path before
flashing.

## Current Git workflow

1. Fetch both `origin` and `upstream`.
2. Record the starting branch, commit, and worktree state.
3. Create one focused branch from the intended base.
4. Inspect before editing; do not mix upstream syncs with feature work.
5. Keep generated files and unrelated working-tree changes out of the patch.
6. Build and test in proportion to the change.
7. Review `git diff --check`, `git status --short`, and the full diff.
8. Commit only when the maintainer explicitly requests it.

No branch-protection, merge-strategy, DCO, CLA, signed-commit, or signed-tag
policy has been formally recorded. Do not claim one.

### Branch naming convention

Use lowercase kebab-case after a category:

| Prefix | Use |
| --- | --- |
| `feature/<name>` | Production-intended feature work |
| `fix/<name>` | Focused defect correction |
| `poc/<name>` | Disposable or hardware-validation proof of concept |
| `docs/<name>` | Documentation-only work |
| `chore/<name>` | Build, dependency, or repository maintenance |
| `upstream/<name>` | Isolated upstream synchronization work |

Examples already represented in this repository include
`feature/bag-mode-toggle` and `poc/bag-mode`.

## Completed milestones

- [x] Fork/upstream remotes established.
- [x] Upstream `v2.2.0` baseline recorded at `f349dbe`.
- [x] Repository-wide project analysis created in
  `ULTRAFORGE_PROJECT_PLAN.md`.
- [x] Detailed RF sleep/wake and Bag Mode analysis created in
  `BAG_MODE_ANALYSIS.md`.
- [x] Minimal always-enabled Bag Mode proof of concept committed at `e72c329`.
- [x] The proof of concept replaced interrupt-only masking with
  `tag_emulation_sense_end()` and skipped the LF-present reset workaround.
- [x] The always-enabled proof of concept was tested successfully on a real
  Chameleon Ultra.
- [x] Arm GNU Toolchain 15.2.Rel1 installed permanently.
- [x] nRF Util 8.2.0 with `nrf5sdk-tools` and `device` installed permanently.
- [x] Ultra application compilation and application DFU packaging demonstrated
  with the permanent tools.
- [x] UltraForge v0.1.0 Bag Mode and Flashlight Mode acceptance sequence passed
  on owned Chameleon Ultra hardware.
- [x] Mobile-compatible application DFU release pipeline and upstream-sync
  review workflow established.

## Verified hardware tests

| Test | Result | Scope |
| --- | --- | --- |
| Always-enabled proof of concept enters System OFF with RF sensing fully ended | Pass, reported from real hardware | Commit `e72c329` |
| RF fields do not wake the proof-of-concept firmware | Pass, reported from real hardware | Exact per-frequency test log is not retained in the repository |
| Simultaneous A+B press | Forced restart on every attempt | Hardware-tested while awake and sleeping, including very short and approximately one-second presses; the visible swoosh is the normal startup animation |
| Non-overlapping A-B-A short-press sequence within two seconds | Pass | Toggles retained Bag Mode and suppresses the completed gesture |
| RF wake after toggling Bag Mode off | Failed before restoration fix | Hardware showed that changing `m_bag_mode` alone left HF/LF sensing stopped until reboot |
| Corrected RF wake restoration through `tag_emulation_sense_run()` | Pass | RF wake restored without reboot and still correct after Flashlight reset |
| Bag Mode retained state and RF-wake disable | Pass | Survives System OFF reset through GPREGRET2 bit 1 |
| Bag Mode orange/yellow animation and red/green endpoint | Pass | Red means RF wake disabled; green means enabled |
| B-A-B Flashlight entry and five brightness levels | Pass | LEDs 1–8; starts at 99; A increases and B decreases |
| Flashlight RF inactivity and A+B reset exit | Pass | RF/status LED remains off; retained Bag Mode policy restored after reset |
| USB processing and watchdog service in Flashlight Mode | Pass | Included in v0.1.0 hardware acceptance |
| Chameleon Lite | Not tested | No owned/tested Lite hardware is recorded |

## Current known issues

1. Simultaneous A+B is a hardware-level forced restart gesture on the tested
   Chameleon Ultra, whether the application is awake or sleeping. It is reserved
   and must not be intercepted or assigned to an application feature. The
   red/green/blue swoosh after it is normal startup feedback.
2. Long-hold A is already assigned to the RFID/NFC field-generator behavior,
   indicated by the field LED and two quick red sweeps. Neither long-hold A nor
   long-hold B is available to Bag Mode.
3. System OFF wake resets the MCU, so ordinary RAM cannot hold authoritative Bag
   Mode state. The current implementation mirrors the runtime bool in retained
   GPREGRET2 bit 1 across System OFF and ordinary resets. Complete power loss
   clears the retained state and defaults Bag Mode off.
4. Hardware testing found that toggling Bag Mode off previously changed only
   `m_bag_mode`; it did not restart sensing stopped by
   `tag_emulation_sense_end()`. The v0.1.0 transition and Bag-OFF System OFF
   boundary use the existing guarded inverse `tag_emulation_sense_run()`; the
   repeated hardware acceptance cycle passed.
5. A continuous active RF transaction can prevent the normal sleep timer from
   starting because `sleep_timer_start()` refuses to arm while
   `g_is_tag_emulating` is true.
6. The full local build pipeline is incomplete without `mergehex`; the build
   script shebang is also incompatible with this macOS host.
7. Inherited GitHub Actions include trust-boundary and reproducibility issues
   documented in `ULTRAFORGE_PROJECT_PLAN.md`.
8. Chameleon Lite is not supported by the v0.1.0 hardware-test claim.

## Decisions already made

- Normal upstream RF wake behavior remains the default.
- Bag Mode controls RF wake only; it does not disable button or USB wake.
- Disabling interrupts alone is insufficient for the proof of concept.
- Bag Mode RF teardown uses `tag_emulation_sense_end()` so NFCT and LPCOMP/PWM
  driver state and LF HFCLK reference counting remain consistent.
- Toggling Bag Mode off immediately restores slot-eligible HF/LF sensing through
  `tag_emulation_sense_run()`. Its underlying HF/LF state guards make repeated
  enable requests safe without double initialization.
- The LF-present reset workaround runs in normal mode and is skipped only when RF
  sensing has been fully ended for Bag Mode.
- Bag Mode is retained across System OFF and ordinary reset through GPREGRET2
  bit 1 (`0x02`), not flash/FDS. Complete power loss defaults it off.
- GPREGRET0 remains reserved for bootloader DFU signaling. GPREGRET2 bit 0 remains
  the LF-present reset marker; startup clears only that bit and preserves the Bag
  Mode bit.
- Simultaneous A+B is reserved for the tested hardware's forced restart behavior.
- Long-hold A remains assigned to the existing RFID/NFC field-generator action;
  Bag Mode does not use either button's long press.
- Bag Mode uses non-overlapping short presses A, then B, then A. Every press must
  be released before the next, and the complete sequence must finish within two
  seconds.
- Flashlight Mode uses non-overlapping short presses B, then A, then B within two
  seconds. It is runtime-only and does not change retained Bag Mode.
- In Flashlight Mode, a released short A increases main-LED brightness one step
  and a released short B decreases it one step across 20/40/60/80/99 levels.
  Simultaneous A+B remains the device's existing hardware reset and exits the
  mode; individual buttons do not reset or exit it.
- Flashlight PWM1 drives only the three shared active-low RGB controls. Sequence
  bit 15 selects active-low polarity; the driver's inverted-pin flag only
  establishes the safe high/off idle level. PWM0 remains owned by LF RFID.
- P1.01 is an independent active-low indicator GPIO in the repository mapping
  and schematic, not an RF enable or detector input. Flashlight nevertheless
  leaves it off to avoid extending PWM ownership into a pin used by HF/LF state
  transitions.
- Before every normal System OFF entry with Bag Mode off, the application calls
  guarded `tag_emulation_sense_run()` and then preserves the upstream interrupt
  and LF-present wake preparation. This repairs sensing after any earlier
  complete teardown without double initialization.
- The same closest-available orange (`RGB_YELLOW`) animation is intended for both
  enable and disable in the current iteration.
- After the orange animation, LEDs 1 and 8 flash red for 400 ms when RF wake is
  disabled, or green for 400 ms when RF wake is enabled, then slot indication is
  restored.
- Ordinary single-button behavior and the hardware A+B restart must remain
  unchanged.
- Release binaries are published as GitHub Release assets named
  `UltraForge-v0.1.0-DFU.zip`; `dist/` remains untracked.
- Upstream synchronization always uses a dated review branch and pull request.
  Conflicts are never discarded or resolved automatically, and upstream updates
  are never merged automatically.

## Intentionally not implemented yet

- Persistent Bag Mode storage or settings migration.
- Bag Mode protocol command IDs or command handlers.
- CLI, BLE client, or mobile-app Bag Mode controls.
- Persistent Flashlight Mode state, settings, commands, or client controls.
- A generalized wake-policy module.
- Production-ready Bag Mode UI or distinct enable/disable animation.
- A production signing-key and release-signing policy.
- Hardware-in-the-loop automation.
- Verified Chameleon Lite support for UltraForge changes.

These items belong in [ULTRAFORGE_ROADMAP.md](ULTRAFORGE_ROADMAP.md), not in
current-capability claims.

## Important commands

```sh
# Establish state
git branch --show-current
git rev-parse HEAD
git status --short
git diff --check
git diff

# Inspect remotes and upstream relationship
git remote -v
git fetch origin
git fetch upstream

# Build the Ultra application
cd firmware/application
GNU_INSTALL_ROOT=/opt/arm/arm-gnu-toolchain-15.2.rel1-darwin-arm64-arm-none-eabi/bin/ \
  make -j

# Generate and verify the Ultra application DFU
cd ../objects
nrfutil nrf5sdk-tools pkg generate \
  --hw-version 0 \
  --key-file ../../resource/dfu_key/chameleon.pem \
  --application application.hex \
  --application-version 1 \
  --sd-req 0x0100 \
  ultra-dfu-app.zip
unzip -t ultra-dfu-app.zip
shasum -a 256 ultra-dfu-app.zip

# Flash the application DFU
cd ..
bash flash-dfu-app.sh

# Python CLI environment
cd ../software
uv sync --dev
uv run ruff check .
uv run pyrefly check
```

## Directory layout

| Path | Responsibility |
| --- | --- |
| `firmware/application/` | nRF52840 application, protocols, drivers, sleep/wake logic, and command handling |
| `firmware/bootloader/` | Nordic secure DFU bootloader |
| `firmware/common/` | Shared board mapping, linker support, and common utilities |
| `firmware/nrf52_sdk/` | Vendored Nordic nRF5 SDK; avoid incidental edits |
| `firmware/objects/` | Generated build artifacts; ignored and replaceable |
| `software/` | Python CLI, tests, locked dependencies, and native recovery tools |
| `hardware/` | Ultra, Lite, and development hardware reference files |
| `resource/` | DFU development key, USB rules, and helper scripts |
| `docs/` | Tracked technical documentation and images |
| `.github/` | Existing issue templates and GitHub Actions workflows |

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for component relationships and
runtime sequences.

## Current Bag Mode implementation status

There are three distinct states that must not be conflated:

| Layer | Status |
| --- | --- |
| Analysis | Complete. RF wake sources and correct teardown paths are documented. |
| Committed proof of concept | Complete and hardware-verified. Commit `e72c329` always calls `tag_emulation_sense_end()` before System OFF and skips the LF-present reset workaround. |
| Uncommitted runtime toggle | Implemented around existing debounced short-release dispatch: non-overlapping A-B-A must complete within two seconds. GPREGRET2 bit 1 retains the resulting mode across System OFF resets without FDS writes. Hardware validation remains outstanding. |
| Persistent/product integration | Intentionally not implemented. No setting, migration, command, CLI, BLE, or mobile-app control exists. |

The current source diff, not stale build artifacts or older session summaries, is
the authority for the in-progress toggle. Detailed implementation flow is in
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#current-bag-mode-implementation).
