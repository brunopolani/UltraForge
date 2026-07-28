# Repository Guidelines

## Project Structure & Module Organization

- `firmware/application/src/` contains the nRF52840 application, including BLE,
  USB, RFID, power, button, and RGB behavior.
- `firmware/bootloader/` contains the secure DFU bootloader. Do not modify it for
  application-only features.
- `firmware/common/` provides board mappings and shared hardware utilities;
  `firmware/nrf52_sdk/` is the vendored Nordic SDK.
- `software/script/` contains the Python CLI and `software/script/tests/` its
  `unittest`-based tests. Native helpers live under `software/src/`.
- `hardware/`, `resource/`, and `docs/` contain board files, DFU resources, and
  architecture/project documentation. Generated firmware goes in
  `firmware/objects/`.

## Build, Test, and Development Commands

Build the Ultra application from `firmware/application/`:

```sh
GNU_INSTALL_ROOT=/opt/arm/arm-gnu-toolchain-15.2.rel1-darwin-arm64-arm-none-eabi/bin/ make -j
```

Generate an application DFU package from `firmware/objects/`:

```sh
nrfutil nrf5sdk-tools pkg generate --hw-version 0 \
  --key-file ../../resource/dfu_key/chameleon.pem \
  --application application.hex --application-version 1 \
  --sd-req 0x0100 ultra-dfu-app.zip
```

For Python work, use the repository `.venv` or run `uv sync` in `software/`.
Run tests with `python -m unittest discover -s software/script/tests`, formatting
with `ruff format software`, linting with `ruff check software`, and type checks
with `pyrefly check` from `software/`.

## Coding Style & Naming Conventions

Match nearby code: four-space indentation, focused functions, and existing C
conventions (`snake_case`, `m_` module state, uppercase constants). Preserve
upstream behavior and portability; avoid speculative refactors, blocking delays,
and duplicate timers or state machines. Use existing drivers and lifecycle
hooks. Python must remain typed and Ruff-compatible.

## Testing Guidelines

Name Python tests `test_*.py` and test methods `test_*`. Add focused regression
tests where practical. Firmware changes require a clean build plus proportionate
hardware checks; document unverified behavior explicitly. Validate DFU archives
with `unzip -t firmware/objects/ultra-dfu-app.zip`.

## Commit & Pull Request Guidelines

Recent history favors concise imperative subjects with optional Conventional
Commit scopes, such as `power: disable RF wake` or `docs: update architecture`.
Do not commit automatically. PRs should explain behavior, compatibility and
hardware evidence, link relevant issues, list build/test commands, and include
screenshots or recordings for visible LED/CLI changes.

## Agent-Specific Instructions

Read `ULTRAFORGE_CONTEXT.md`, `CODING_GUIDELINES.md`, and
`docs/ARCHITECTURE.md` before firmware changes. Keep documentation synchronized,
preserve user changes in a dirty worktree, and never modify generated or
unrelated files without need.
