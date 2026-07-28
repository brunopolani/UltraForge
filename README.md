<div align="center">

# 🔨 UltraForge

**Community firmware for Chameleon Ultra, forged from the open-source ChameleonUltra firmware.**

[![Release](https://img.shields.io/github/v/release/brunopolani/UltraForge?label=release)](https://github.com/brunopolani/UltraForge/releases)
[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)
![Hardware](https://img.shields.io/badge/hardware-Chameleon%20Ultra-orange)
![Status](https://img.shields.io/badge/status-experimental%20%2F%20community-yellow)
![DFU](https://img.shields.io/badge/DFU-mobile--compatible%20ZIP-brightgreen)

</div>

> [!IMPORTANT]
> UltraForge is an independent community project. It is not an official
> firmware release of the RfidResearchGroup or the original ChameleonUltra
> creators.

## 🔨 What is UltraForge?

UltraForge extends the upstream
[ChameleonUltra](https://github.com/RfidResearchGroup/ChameleonUltra) firmware
with hardware-tested carry and lighting modes while preserving normal Chameleon
Ultra operation. Version `v0.1.0` targets tested **Chameleon Ultra** hardware.

## ✨ Features

| Feature | Behavior |
| --- | --- |
| 🎒 Retained Bag Mode | Disables or restores HF/LF wake without changing button or USB wake |
| 🔦 Flashlight Mode | Uses LEDs 1–8 with five brightness levels |
| 🎨 Mode feedback | Orange/yellow sparkle, then red or green state confirmation |
| 📲 Mobile DFU | Standard application-only Nordic DFU ZIP |
| 🔄 Upstream-ready | Reviewed merge workflow for official upstream updates |

## 🎒 Bag Mode

Press and fully release **A → B → A** within two seconds.

- **Enabled:** orange/yellow sparkle, then LEDs 1 and 8 flash red. HF/LF fields
  cannot wake the device from System OFF.
- **Disabled:** the same sparkle, then LEDs 1 and 8 flash green. HF/LF wake is
  restored immediately.
- State is retained through System OFF resets using GPREGRET2. It may be lost
  after complete loss of retained power.

## 🔦 Flashlight Mode

Press and fully release **B → A → B** within two seconds. Flashlight Mode starts
at level 99 and illuminates all eight main LEDs.

- Short **A** increases brightness.
- Short **B** decreases brightness.
- Levels are `20`, `40`, `60`, `80`, and `99`.
- **A+B** performs the device's existing hardware reset and exits.
- The separate RF/status LED intentionally remains off.
- Flashlight Mode is runtime-only and does not generate an RFID field.

## 🎮 Gesture reference

| Gesture | Result |
| --- | --- |
| A → B → A | Toggle Bag Mode |
| B → A → B | Enter Flashlight Mode |
| A in Flashlight Mode | Increase brightness |
| B in Flashlight Mode | Decrease brightness |
| A + B | Hardware reset / exit Flashlight Mode |

Gesture buttons are sequential: press and **fully release** each button before
the next. The three-button sequence must finish within two seconds. Never
overlap A and B while entering a sequence—A+B is the hardware reset gesture.

```mermaid
stateDiagram-v2
    [*] --> Normal
    Normal --> BagMode: A → B → A
    BagMode --> Normal: A → B → A
    Normal --> Flashlight: B → A → B
    BagMode --> Flashlight: B → A → B
    Flashlight --> Normal: A + B hardware reset
```

## 📲 Installation through mobile DFU

1. Download `UltraForge-v0.1.0-DFU.zip` from
   [GitHub Releases](https://github.com/brunopolani/UltraForge/releases).
2. Put the Chameleon Ultra into DFU mode.
3. Open a compatible Chameleon Ultra mobile application.
4. Select the firmware update / **Flash .zip via DFU** option.
5. Select the downloaded ZIP.
6. Keep the device nearby and powered until flashing completes.

> [!WARNING]
> Select the provided DFU ZIP directly. Do not extract it and do not substitute
> GitHub's automatically generated source-code ZIP.

## 💻 Installation through nrfutil

With the device in Nordic DFU mode:

```sh
cd firmware
nrfutil device program \
  --firmware objects/ultra-dfu-app.zip \
  --traits nordicDfu
```

## 🧪 Tested hardware behavior

The `v0.1.0` acceptance cycle verified normal operation, retained Bag Mode,
HF/LF wake disable and restoration, both confirmation colors, Flashlight entry,
all five brightness levels, A+B exit, RF inactivity in Flashlight Mode, RF wake
after Flashlight exit, USB processing, and watchdog service.

## ⚠️ Important safety notes

- This is experimental community firmware for tested Chameleon Ultra hardware.
- Keep a known-good DFU recovery path available.
- Flashlight Mode intentionally excludes the RF/status LED.
- Do not use the device for unauthorized RFID access or testing.
- Chameleon Lite support is not claimed for UltraForge `v0.1.0`.

## 🔄 Updating from upstream

UltraForge uses an `upstream` remote for the official project. Updates are
merged into a dated review branch and are never force-pushed or automatically
merged:

```sh
bash scripts/sync-upstream.sh
```

Conflicts must be resolved and tested manually. See
[ULTRAFORGE_CONTEXT.md](ULTRAFORGE_CONTEXT.md) and
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

For the scheduled workflow to open pull requests with `GITHUB_TOKEN`, enable:
**Settings → Actions → General → Allow GitHub Actions to create and approve pull
requests**. The workflow never approves or merges its own pull request.

<details>
<summary>Expected remotes</summary>

```text
origin   https://github.com/brunopolani/UltraForge.git
upstream https://github.com/RfidResearchGroup/ChameleonUltra.git
```

</details>

## 🛠️ Building locally

On the documented macOS toolchain:

```sh
cd firmware
GNU_INSTALL_ROOT=/opt/arm/arm-gnu-toolchain-15.2.rel1-darwin-arm64-arm-none-eabi/bin/ \
  bash build.sh
```

The application-only DFU package is
`firmware/objects/ultra-dfu-app.zip`. The optional merged-image stage requires
`mergehex`; its absence does not invalidate a successfully generated
application DFU ZIP.

## 🗺️ Roadmap

Current and future work is tracked in
[ULTRAFORGE_ROADMAP.md](ULTRAFORGE_ROADMAP.md). Version `v0.1.0` intentionally
does not add settings, protocol commands, persistence in flash, or mobile UI.

## 🤝 Contributing

Read [AGENTS.md](AGENTS.md), [CODING_GUIDELINES.md](CODING_GUIDELINES.md), and
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). Keep patches focused, preserve
upstream behavior, build firmware changes, and include hardware evidence for
RF, wake, power, button, or LED behavior.

## 🙏 Credits and attribution

UltraForge is derived from ChameleonUltra and would not exist without its
hardware and firmware creators, RfidResearchGroup, Proxgrind, and the wider
contributor community. See [CREDITS.md](CREDITS.md) for authoritative links and
attribution.

## 📜 License

UltraForge and its modifications are distributed under the
[GNU General Public License v3.0](LICENSE). Upstream copyrights remain with
their respective authors.
