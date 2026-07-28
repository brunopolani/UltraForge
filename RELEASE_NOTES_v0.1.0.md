# UltraForge v0.1.0 — Bag Mode & Flashlight Mode

UltraForge is experimental community firmware for hardware-tested Chameleon
Ultra devices. It is not an official RfidResearchGroup or ChameleonUltra
release.

## Features

- Retained Bag Mode with HF/LF wake disable and immediate restoration.
- Orange/yellow sparkle plus red/green mode confirmation.
- Runtime Flashlight Mode using all eight main LEDs.
- Five brightness levels: 20, 40, 60, 80, and 99.
- Mobile-compatible Nordic application DFU archive.

| Gesture | Result |
| --- | --- |
| A → B → A | Toggle Bag Mode |
| B → A → B | Enter Flashlight Mode |
| A in Flashlight Mode | Increase brightness |
| B in Flashlight Mode | Decrease brightness |
| A + B | Hardware reset / exit Flashlight Mode |

Press and fully release each gesture button sequentially. Complete A-B-A or
B-A-B within two seconds. A+B overlap is the device's hardware reset.

## Mobile installation

1. Download `UltraForge-v0.1.0-DFU.zip`.
2. Put the Chameleon Ultra into DFU mode.
3. Open a compatible Chameleon Ultra mobile application.
4. Select firmware update / **Flash .zip via DFU**.
5. Select the downloaded ZIP.
6. Keep the device nearby and powered until flashing completes.

## Compatibility and safety

- Targets hardware-tested Chameleon Ultra devices; Chameleon Lite is not
  claimed.
- Flashlight Mode does not energize an RFID field.
- The separate RF/status LED intentionally remains off.
- Keep a known-good DFU recovery path available.

UltraForge is derived from
[RfidResearchGroup/ChameleonUltra](https://github.com/RfidResearchGroup/ChameleonUltra)
at upstream commit `f349dbeeaa315776b272ae8fb851cc4042d55f07`. Thanks to the
original hardware and firmware creators, RfidResearchGroup, Proxgrind, and the
wider contributor community.

Distributed under the [GNU GPL-3.0](LICENSE). Upstream copyrights remain with
their respective authors.
