# UltraForge Architecture

## Scope

This document describes the architecture present in the current UltraForge
repository and the current Bag Mode worktree. It does not turn roadmap ideas
into implemented components. Sections labeled **Future boundary** describe where
an accepted feature should integrate, based on existing ownership; they are not
current architecture.

For current environment, validation, and known issues, see
[ULTRAFORGE_CONTEXT.md](../ULTRAFORGE_CONTEXT.md). For planned work, see
[ULTRAFORGE_ROADMAP.md](../ULTRAFORGE_ROADMAP.md). Engineering constraints are
in [CODING_GUIDELINES.md](../CODING_GUIDELINES.md).

## System overview

UltraForge inherits the Chameleon Ultra nRF52840 firmware, secure DFU bootloader,
Python CLI, native recovery tools, hardware references, and Nordic nRF5 SDK.

```mermaid
flowchart TB
    Host[Host tools and clients]
    USB[USB CDC / USB DFU]
    BLE[BLE NUS / BLE DFU]
    App[nRF52840 application]
    Boot[Secure DFU bootloader]
    Storage[FDS settings, slots, tag data]
    HF[HF tag and reader hardware]
    LF[LF tag and reader hardware]
    UI[Buttons and RGB LEDs]
    Power[Sleep, wake, and power management]

    Host --> USB
    Host --> BLE
    USB --> App
    BLE --> App
    USB --> Boot
    BLE --> Boot
    Boot --> App
    App <--> Storage
    App <--> HF
    App <--> LF
    App <--> UI
    App <--> Power
```

## Repository layout

| Path | Architecture role |
| --- | --- |
| `firmware/application/` | Main application image and linker configuration |
| `firmware/application/src/app_main.c` | Initialization, buttons, wake classification, shutdown, and cooperative main loop |
| `firmware/application/src/rfid_main.c` | Reader/tag mode transition boundary |
| `firmware/application/src/rfid/` | HF/LF reader and tag-emulation implementations |
| `firmware/application/src/ble_main.c` | SoftDevice BLE initialization, NUS transport, pairing, and connection state |
| `firmware/application/src/usb_main.c` | USB CDC transport and power/event handling |
| `firmware/application/src/app_cmd.c` | Command dispatch and command handlers |
| `firmware/application/src/utils/` | Data frames, FDS helpers, sleep timer, delayed reset, and timeslot utilities |
| `firmware/bootloader/` | Nordic secure DFU bootloader image |
| `firmware/common/` | Board mapping, shared utilities, and linker support |
| `firmware/nrf52_sdk/` | Vendored Nordic nRF5 SDK and SoftDevice support |
| `firmware/objects/` | Generated ELF/HEX/BIN/ZIP artifacts |
| `software/script/` | Python CLI, communication, protocol commands, and tests |
| `software/src/` | Native key-recovery and cryptographic tools |
| `hardware/` | Ultra, Lite, and development-board reference files |
| `resource/` | DFU development material, drivers, and helper scripts |
| `.github/` | Existing CI workflows and issue templates |

## Firmware layout

The application is built as a single C firmware image. Modules communicate
through direct function calls and a small number of shared global state flags.
Nordic `app_timer`, NRFX drivers, the SoftDevice, and a cooperative main loop
provide asynchronous behavior.

UltraForge v0.1.0 also contains a runtime-only Flashlight Mode. It is local
application state and intentionally has no settings, protocol, or bootloader
integration.

```mermaid
flowchart LR
    Main[app_main.c]
    Commands[app_cmd.c + dataframe]
    BLE[ble_main.c]
    USB[usb_main.c]
    RFID[rfid_main.c]
    Tag[tag_emulation.c]
    Reader[HF/LF reader modules]
    Settings[settings.c + FDS]
    Sleep[syssleep.c]
    RGB[rgb_marquee.c]
    HW[hw_connect.c]

    Main --> BLE
    Main --> USB
    Main --> RFID
    Main --> Settings
    Main --> Sleep
    Main --> RGB
    BLE --> Commands
    USB --> Commands
    Commands --> Settings
    Commands --> RFID
    RFID --> Tag
    RFID --> Reader
    Tag --> Settings
    Main --> HW
    Tag --> HW
    Reader --> HW
    RGB --> HW
```

This is not an event-bus architecture. New work should not introduce one merely
to support a single feature.

## Bootloader

`firmware/bootloader/` is a Nordic nRF5 secure DFU bootloader configured for the
nRF52840 and S140 SoftDevice. Its build includes:

- USB serial DFU transport;
- BLE DFU support inherited from the Nordic SDK configuration;
- signed package validation using the public key compiled from
  `src/dfu_public_key.c`;
- application validation and activation;
- bootloader settings and watchdog handling.

The application DFU path updates only the application. Full packages can contain
bootloader, application, and SoftDevice. Bag Mode does not require a bootloader
change, and current Bag Mode work must not modify it.

## Application

`app_main.c` owns the top-level lifecycle:

1. board and persistent-storage initialization;
2. settings load;
3. LED, logging, GPIOTE, timers, power, USB, BLE, RNG, buttons, sleep, tag data,
   and RGB initialization;
4. wake-source classification;
5. entry into tag-emulation mode;
6. cooperative main-loop processing;
7. transition to System OFF after the sleep timer expires.

Application behavior is configured for Ultra or Lite through
`CURRENT_DEVICE_TYPE` and Makefile conditionals.

## BLE

`ble_main.c` initializes the S140 SoftDevice BLE stack, GAP/GATT, Nordic UART
Service (NUS), queued writes, advertising, pairing/security, and connection
parameters.

BLE NUS carries the same framed command protocol used by USB. Connection state
feeds the sleep policy:

- while BLE is connected, `sleep_timer_start()` refuses to schedule System OFF;
- after disconnect, BLE handling starts a delayed sleep;
- button and USB wakes can start advertising;
- RF wakes avoid unnecessary advertising in the current wake policy.

BLE is not a direct System OFF packet wake source. Radio activity can resume
System ON idle while the SoftDevice is active.

## USB

`usb_main.c` implements USB CDC ACM and USB power events.

- CDC RX bytes feed the data-frame parser.
- CDC TX sends command responses.
- USB power detection stops the sleep timer.
- USB removal schedules delayed sleep.
- VBUS insertion can reset/wake the device from System OFF.

Application flashing uses Nordic USB DFU through the bootloader, not the
application CDC protocol.

## Command and transport flow

```mermaid
sequenceDiagram
    participant Client
    participant Transport as USB CDC or BLE NUS
    participant Frame as dataframe.c
    participant Command as app_cmd.c
    participant Module as Settings/RFID/Device module

    Client->>Transport: framed command bytes
    Transport->>Frame: receive bytes
    Frame->>Command: validated frame callback
    Command->>Module: command-specific operation
    Module-->>Command: result/status/data
    Command-->>Frame: response frame
    Frame-->>Transport: encoded response
    Transport-->>Client: response bytes
```

Bag Mode currently has no command ID or protocol handler.

## RFID

`rfid_main.c` defines the principal reader/tag mode boundary.

### Tag mode

`tag_mode_enter()`:

- ends active reader mode if necessary;
- configures Ultra antenna selection;
- waits for the hardware path to settle;
- loads/uses the active slot configuration;
- calls `tag_emulation_sense_run()`.

### Reader mode

`reader_mode_enter()`:

- calls `tag_emulation_sense_end()` to stop tag sensing;
- configures reader power and antenna selection;
- initializes reader hardware.

The MFRC522 is used for active HF reader operations. It is not the tag-mode HF
System OFF wake source.

## HF architecture

### HF tag emulation

HF tag sensing/emulation is under:

- `rfid/nfctag/hf/nfc_14a.c`
- `rfid/nfctag/hf/nfc_14a_4.c`
- `rfid/nfctag/hf/nfc_mf1.c`
- `rfid/nfctag/hf/nfc_mf0_ntag.c`

The nRF52840 integrated NFCT peripheral detects a 13.56 MHz field and implements
tag communication. `nfc_tag_14a_sense_switch(true)` initializes and enables
NFCT. The event callback handles field detection/loss, activation, RX/TX, and
protocol dispatch.

`nfc_tag_14a_sense_switch(false)` uninitializes NFCT through NRFX. The NRFX
disable path clears interrupts and triggers the hardware NFCT `DISABLE` task.

### HF reader

Active HF reader operations are under `rfid/reader/hf/` and use the MFRC522
interface. Reader operations are application activities, not System OFF wake
sources.

## LF architecture

### LF tag emulation

LF tag sensing/emulation is under `rfid/nfctag/lf/`.

The sensing path is:

```mermaid
flowchart LR
    Field[125 kHz reader field]
    Antenna[LF antenna and analog envelope path]
    RSSI[LF_RSSI P0.02 / AIN0]
    LPCOMP[nRF52840 LPCOMP]
    PWM[PWM LF modulation]
    App[LF emulation state]

    Field --> Antenna --> RSSI --> LPCOMP --> App --> PWM
```

`lf_sense_enable()`:

- requests HFCLK through the SoftDevice;
- initializes LPCOMP;
- initializes PWM for tag modulation;
- checks for a field already present.

`lf_sense_disable()`:

- uninitializes PWM;
- uninitializes LPCOMP;
- clears LF emulation state;
- releases the HFCLK request.

This symmetry must be preserved.

### LF reader

`rfid/reader/lf/` contains active LF acquisition, demodulation, and protocol
support. `LF_OA_OUT` GPIOTE edges are reader data, not the LF System OFF wake
source.

## Sleep system

The firmware uses two different sleep states:

| State | Entry | Resume behavior |
| --- | --- | --- |
| System ON idle | `nrf_pwr_mgmt_run()` | An enabled interrupt resumes execution |
| System OFF | `sd_power_system_off()` | A supported wake source resets and boots the MCU |

`utils/syssleep.c` owns one one-shot application timer and a flag:

```mermaid
stateDiagram-v2
    [*] --> Awake
    Awake --> SleepPending: sleep_timer_start(delay)
    SleepPending --> Awake: sleep_timer_stop()
    SleepPending --> OffRequested: timer expires
    OffRequested --> SystemOff: main loop calls system_off_enter()
    Awake --> SystemOnIdle: no off request
    SystemOnIdle --> Awake: interrupt
    SystemOff --> [*]: wake source causes reset
```

`sleep_timer_start()` arms the timer only when:

- USB is disconnected;
- BLE is not connected;
- tag emulation is not active;
- the reader HF field generator is off.

These gates explain why a continuous RF field can delay shutdown.

## Wake system

There is no standalone Wake Manager today. Wake configuration is distributed
across peripheral owners and `app_main.c`.

### System OFF wake sources

| Source | Owner/mechanism | Reset indication |
| --- | --- | --- |
| Button B | GPIOTE low-power GPIO sense, `BUTTON_1`, Ultra P1.02 | `RESETREAS.OFF` |
| Button A | GPIOTE low-power GPIO sense, `BUTTON_2`, Ultra P0.26 | `RESETREAS.OFF` |
| HF field | Integrated NFCT field detector | `RESETREAS.NFC` |
| LF field | LPCOMP on `LF_RSSI`, P0.02/AIN0 | `RESETREAS.LPCOMP` |
| LF already high at shutdown | Software reset plus retained marker | Software reset and GPREGRET2 bit 0 |
| USB insertion | POWER/VBUS detector | `RESETREAS.VBUS` |

After SoftDevice initialization, `bag_mode_retained_state_init()` snapshots
GPREGRET2, restores Bag Mode from bit 1, and clears only the bit-0 LF marker.
`check_wakeup_src()` consumes that snapshot with `RESETREAS`, chooses LED
feedback, decides whether to advertise BLE, and schedules the next sleep timeout.

`RESETREAS.OFF` does not identify which button woke the device.

## Power management

Nordic power management provides System ON idle and the final System OFF call.
UltraForge application policy remains in the existing sleep timer and
`system_off_enter()`.

`system_off_enter()` currently:

1. marks shutdown in progress;
2. saves tag state;
3. runs low-battery or configured shutdown LED feedback;
4. allows a physical button event to cancel shutdown during feedback;
5. configures RF wake behavior;
6. configures RAM retention and low-leakage GPIO states;
7. waits briefly for GPIO settling;
8. stops app timers and flushes logs;
9. handles the normal-mode LF-already-present workaround;
10. enters System OFF.

Direct interrupt masks in the upstream normal path do not disable NFCT/LPCOMP
System OFF sensing. Complete Bag Mode teardown uses the peripheral-owner
functions described below.

## Settings

`settings.c` owns one `settings_data_t` record:

- current version: 6;
- animation mode;
- BLE pairing enable and six-byte key;
- short/long functions for Buttons A and B;
- button-wake sleep timeout;
- five reserved bits in the current layout.

`settings_load_config()` reads the FDS record, validates/migrates versions, and
loads defaults when necessary. `settings_save_config()` writes only when the
settings CRC changes.

Bag Mode is not currently part of `settings_data_t`.

Bag Mode retention is deliberately not stored in FDS. System OFF wake resets the
MCU, so GPREGRET2 bit 1 (`0x02`) is the authoritative retained flag. It survives
System OFF and ordinary reset but defaults off after complete power loss.
GPREGRET0 remains owned by the bootloader DFU magic; GPREGRET2 bit 0 remains the
application's LF-present reset marker. The bootloader's GPREGRET2 CRC-skip magic
masks lower bits 1–2, so bit 1 does not collide with it.

## Storage

Nordic Flash Data Storage (FDS) is wrapped by `utils/fds_util.c`.

| Data | File ID | Record key |
| --- | --- | --- |
| Slot configuration | `0x1000` | `0x0001` |
| Settings | `0x1001` | `0x0001` |
| Slot tag dumps | `0x1100`–`0x1107` | LF/HF sense type |
| Slot nicknames | `0x1200`–`0x1207` | LF/HF sense type |

Tag configuration and data are loaded during startup and saved before System
OFF. Storage-format changes require migration, downgrade, reset, and power-loss
analysis.

## LED engine

Board LED pins and RGB selection live in `firmware/common/hw_connect.c`.
`set_slot_light_color()` selects:

- red;
- green;
- blue;
- magenta;
- yellow;
- cyan;
- white.

There is no dedicated orange constant. The Bag Mode prototype uses
`RGB_YELLOW` as the closest available representation.

`rgb_marquee.c` owns a PWM instance, a BSP timer, shared PWM configuration, and
several effects:

- USB open sweep/symmetric effects;
- USB idle breathing;
- slot switching;
- startup/shutdown sweeps and fades;
- symmetric animations;
- the UltraForge Bag Mode blink/sparkle state machine.

Several inherited effects use blocking delays. The Bag Mode effect is called
from the main loop and advances through timer-checked steps so normal event
processing can continue. Its v0.1.0 interaction with normal operation, RF wake,
USB processing, and watchdog servicing passed the hardware acceptance cycle.

After the orange/yellow sparkle-fade, the same state machine shows the resulting
RF-wake policy for 400 ms: only LEDs 1 and 8 are red when Bag Mode is on and RF
wake is disabled, or green when Bag Mode is off and RF wake is enabled. It then
restores the active slot color and LED.

Flashlight Mode holds all eight LED-select pins active and uses PWM1 on the three
shared active-low R/G/B control pins at fixed 20/40/60/80/99 perceptual levels.
Level 99 is the existing safe maximum. Sequence bit 15 supplies active-low PWM
polarity; the NRFX inverted-pin flag supplies the safe high/off idle level but
does not invert playback.

PWM0 remains reserved for LF reader/tag modulation and is shut down before
Flashlight starts. PWM1 is already owned by the RGB marquee engine, which
Flashlight stops and then reconfigures before playback. All eight LED-select
pins are activated before PWM playback begins.

Ultra P1.01 is the independently driven, active-low `LED_FIELD` indicator in the
board mapping and schematic; it is not an NFCT/LPCOMP input, antenna selector,
or RF frontend enable. It is nevertheless left high/off during Flashlight Mode.
HF and LF code both write this status pin, so excluding it from PWM avoids
cross-ownership and keeps RF lifecycle cleanup unambiguous.

## Button handling

Ultra button mapping:

| Logical button | Macro | Pin | Electrical behavior |
| --- | --- | --- | --- |
| B | `BUTTON_1` | P1.02 | Pulldown, active high |
| A | `BUTTON_2` | P0.26 | Pulldown, active high |

`button_init()` configures both pins with low-power GPIOTE toggle sensing and a
pulldown. `button_pin_handler()` starts a 50 ms one-shot debounce timer.
`timer_button_event_handle()`:

- treats GPIO `1` as pressed and `0` as released;
- records press/release state;
- classifies a release as long after one second;
- can cancel shutdown feedback.

`button_press_process()` runs configured short/long actions in the main loop.
Disabling a button's application action does not remove its hardware wake
capability.

On the tested Chameleon Ultra, simultaneous A+B causes an immediate forced
restart while awake or sleeping. This is hardware behavior, not an application
gesture, and is reserved. The startup swoosh seen afterward comes from
`check_wakeup_src()`.

Long-hold A is also unavailable: its configured behavior controls the RFID/NFC
field generator and is visibly associated with the field LED and two quick red
sweeps. Bag Mode therefore extends the existing debounced short-release dispatch
with a non-overlapping A-B-A sequence:

```mermaid
flowchart TD
    Edge[GPIOTE edge]
    PinHandler[button_pin_handler()]
    Debounce[m_button_check_timer: 50 ms]
    TimerHandler[timer_button_event_handle()]
    Press[Record per-button pressed state and timestamp]
    Release[On release: elapsed time greater than 1 second?]
    Flags[Set per-button release flag and shared long flag]
    Main[button_press_process()]
    Long{Long press?}
    Sequence[A-B-A short sequence state]
    Timer[m_bag_mode_sequence_timer: two-second deadline]
    Success[Toggle RAM state and start animation]
    Cancel[Replay buffered short actions in order]
    Getter[settings_get_long_button_press_config A or B]
    Dispatch[run_button_function_by_settings()]

    Edge --> PinHandler --> Debounce --> TimerHandler
    TimerHandler --> Press
    Press --> Edge
    TimerHandler --> Release
    Release --> Flags --> Main --> Long
    Long -->|yes| Cancel --> Getter --> Dispatch
    Long -->|no| Sequence
    Sequence -->|first A| Timer
    Sequence -->|A-B-A before deadline| Success
    Sequence -->|wrong input or timeout| Cancel
```

Default long actions are `SettingsButtonCloneIcUid` for A and
`SettingsButtonShowBattery` for B, subject to the stored configuration; the
tested long-A configuration controls the field generator. The normal code stores
the shared press tick in `m_last_btn_press` and classifies a long action on
release after one second.

The shared recognizer processes only debounced short releases. First A selects
the A-B-A Bag Mode branch; first B selects the B-A-B Flashlight branch. Both use
the same two-second one-shot deadline. Completion consumes all three actions.
Timeout, wrong input, or long press resets the branch and dispatches buffered
actions in their original order. Because progress advances only on releases,
each accepted press is complete before the next. There is no GPIO polling or
blocking delay.

## Timers

The application uses:

- Nordic `app_timer` for sleep, button debounce, BLE, battery, delayed reset,
  and other asynchronous work;
- `bsp_time.c`, which updates a small pool of `autotimer` counters every 10 ms;
- protocol-specific timers/PWM callbacks;
- SoftDevice timers and radio scheduling;
- the watchdog, fed from the main loop.

New runtime behavior should use existing asynchronous timing and avoid delaying
the cooperative loop.

## Main loop

The application main loop is cooperative:

```mermaid
flowchart TD
    Loop[Main loop]
    Flash{Flashlight active?}
    FlashService[Process brightness buttons; drain USB/logs; feed watchdog; System ON idle]
    LESC[Process BLE LESC]
    Buttons[Dispatch debounced button releases]
    BagLED[Advance Bag Mode animation - current worktree]
    FieldLED[Advance reader field rainbow on Ultra]
    USBLED[Advance USB LED effect]
    Frames[Process data frames]
    Logs[Drain logs]
    USBEvents[Drain USB event queue]
    WDT[Feed watchdog]
    Sleep[System ON idle or System OFF transition]

    Loop --> Flash
    Flash -->|yes| FlashService --> Loop
    Flash -->|no| LESC --> Buttons --> BagLED --> FieldLED
    FieldLED --> USBLED --> Frames --> Logs --> USBEvents --> WDT --> Sleep --> Loop
```

Interrupts and SoftDevice callbacks set state or queue work; the loop performs
ordinary processing. Long blocking work delays every later stage.

### Flashlight runtime suspension

Successful B-A-B stops the sleep timer and RGB engine, disables USB-status and
slot effects, ends tag sensing, and safely uninitializes eligible HF/LF reader
hardware with reader power and antenna selection returned inactive. BLE
advertising is stopped and an active connection is requested to disconnect.
Only USB event draining, log draining, watchdog feeding, brightness-button handling,
and System ON idle continue.

All eight main LEDs start at maximum white brightness while P1.01 remains off.
Flashlight continues using the normal GPIOTE and 50 ms debounce path. On a short
release, A increases and B decreases a single fixed brightness step; boundary
presses stay at the nearest limit, long releases are consumed, and configured
actions do not run. Individual buttons do not exit the mode.
Simultaneous A+B remains the tested hardware-level forced reset, which restores
normal startup and the previously retained Bag Mode bit.

Complete Flashlight RF teardown exposed a wake-preparation assumption: the
normal Bag-OFF System OFF path masked runtime interrupts but did not explicitly
restore a previously stopped sense stack. The final Bag-OFF boundary now calls
the state-guarded `tag_emulation_sense_run()` before retaining the original
NFCT/LPCOMP interrupt and LF-present workaround behavior. Bag Mode ON still
calls `tag_emulation_sense_end()` and skips that workaround.

## Startup sequence

```mermaid
sequenceDiagram
    participant Reset
    participant Main as main()
    participant FDS
    participant BLEUSB as BLE/USB
    participant Wake as check_wakeup_src()
    participant RFID as tag_mode_enter()
    participant Loop as main loop

    Reset->>Main: reset vector
    Main->>FDS: initialize and load settings/tag data
    Main->>BLEUSB: initialize transports and power events
    Main->>Main: initialize SoftDevice and restore Bag Mode from GPREGRET2 bit 1
    Main->>Main: initialize GPIO, timers, power, RNG, buttons, LEDs, watchdog
    Main->>Wake: read RESETREAS and saved GPREGRET2 snapshot
    Wake-->>Main: feedback, advertising, sleep delay
    Main->>RFID: select tag path and enable eligible HF/LF sensing
    Main->>Loop: enter cooperative processing
```

RF wake from System OFF therefore causes a full reboot. Tag emulation begins
only after application initialization and `tag_mode_enter()`, while the external
field is still present.

## Shutdown sequence

### Normal upstream behavior

```mermaid
sequenceDiagram
    participant Sleep as sleep timer
    participant Main as main loop
    participant Off as system_off_enter()
    participant RF as NFCT/LPCOMP
    participant Power as SoftDevice power

    Sleep->>Main: mark System OFF requested
    Main->>Off: invoke shutdown
    Off->>Off: save tag/config state
    Off->>Off: cancellable LED feedback
    Off->>RF: clear ordinary interrupt enables
    Off->>Off: retention and low-leakage GPIO setup
    Off->>RF: sample LF already present
    alt LF is high
        Off->>Power: set retained marker and reset
    else LF is low
        Off->>Power: sd_power_system_off()
    end
```

Eligible NFCT and LPCOMP sensing remains able to wake the MCU.

### Bag Mode proof-of-concept behavior

```mermaid
sequenceDiagram
    participant Off as system_off_enter()
    participant Tag as tag_emulation_sense_end()
    participant HF as NFCT
    participant LF as LPCOMP/PWM/HFCLK
    participant Power as SoftDevice power

    Off->>Tag: end all tag sensing
    Tag->>HF: nrfx_nfct_uninit() / hardware DISABLE
    Tag->>LF: uninit PWM and LPCOMP; release HFCLK
    Off->>Off: skip LF-present reset workaround
    Off->>Power: sd_power_system_off()
```

Button GPIO sense and VBUS wake are not removed.

## Current Bag Mode implementation

### Committed proof-of-concept history

Commit `e72c329` replaced the upstream final shutdown interrupt masking with an
unconditional `tag_emulation_sense_end()` and removed the LF-present reset
workaround. This made Bag Mode effectively always enabled. That proof of concept
was reported successful on real Chameleon Ultra hardware.

The reason it works is architectural:

- HF ends through `nrfx_nfct_uninit()`, which reaches `nrfx_nfct_disable()` and
  triggers the NFCT `DISABLE` task.
- LF ends through `nrfx_lpcomp_uninit()` and PWM uninitialization, stops/disables
  LPCOMP, and releases the LF HFCLK request.
- The code removes actual peripheral wake sensing rather than only masking CPU
  interrupts.

### UltraForge v0.1.0 runtime implementation

UltraForge adds:

- `static bool m_bag_mode`, initialized from retained state before policy use;
- GPREGRET2 bit 1 as retained authority, restored before wake/runtime policy and
  updated immediately on every successful A-B-A toggle;
- a conditional shutdown branch:
  - true: call `tag_emulation_sense_end()` and skip the LF-present workaround;
  - false: preserve upstream interrupt masks and LF-present workaround;
- an OFF transition that immediately calls `tag_emulation_sense_run()` to
  restore slot-eligible HF/LF sensing stopped by an earlier shutdown;
- a non-overlapping A-B-A short-release sequence integrated into
  `button_press_process()`;
- `m_button_check_timer` retained exclusively for 50 ms debounce;
- a dedicated single-shot two-second sequence deadline;
- buffering and ordered replay of intermediate actions on timeout, wrong input,
  or long press;
- suppression of all three normal actions only when the sequence completes;
- a nonblocking yellow blink/sparkle animation followed by a 400 ms LEDs 1/8
  confirmation (red for RF wake disabled, green for RF wake enabled);
- a main-loop call for the animation;
- suppression of the USB LED effect while Bag Mode feedback is active.

The corrected source builds, packages, and passed the v0.1.0 hardware acceptance
cycle.

### RF-sense restoration

Hardware testing exposed a transition bug: after Bag Mode had called
`tag_emulation_sense_end()`, changing only `m_bag_mode` back to false did not
reinitialize NFCT or LPCOMP/PWM, so normal System OFF RF wake remained broken
until reboot.

`tag_emulation_sense_run()` is the correct inverse. Both functions route through
`tag_emulation_sense_switch_all()`, which respects the active slot's enabled and
defined HF/LF types. The HF and LF owners accept enable only from their
`NONE`/`DISABLE` states, preventing double initialization and keeping LF HFCLK
request/release ownership balanced. The A-B-A OFF transition calls this inverse
immediately; the next normal System OFF entry therefore retains functional RF
wake sources.

### Retained mode state

Hardware testing also confirmed that a button wake from System OFF resets the
MCU. Ordinary initialized RAM therefore lost `m_bag_mode`, making the next A-B-A
enable Bag Mode again instead of disabling it.

The application now uses GPREGRET2 bit 1. Startup restores `m_bag_mode` after
SoftDevice initialization and before wake handling. A successful toggle sets or
clears that bit immediately. The LF-already-present reset path and startup clear
only GPREGRET2 bit 0, so they preserve the Bag Mode flag. No flash write,
settings migration, protocol change, or bootloader modification is involved.

### Investigation of the observed A+B swoosh

Hardware testing established that simultaneous A+B is a forced restart gesture
both while awake and while sleeping. Application code does not intercept it:

```mermaid
flowchart TD
    Buttons[Press A+B simultaneously]
    Reset[Hardware forces restart]
    Startup[main() initializes application]
    Wake[check_wakeup_src()]
    Config[settings_get_animation_config()]
    Swoosh[rgb_marquee_sweep_to() or symmetric alternative]
    Slot[light_up_by_slot()]
    Loop[Enter runtime main loop]

    Buttons --> Reset --> Startup --> Wake --> Config --> Swoosh --> Slot --> Loop
```

For the default full animation, `check_wakeup_src()` calls
`rgb_marquee_sweep_to()` three times. `rgb_marquee_sweep_to()` implements the
visible swoosh with a local loop and 40 ms `bsp_delay_ms()` steps. No long-hold
timer or A+B state machine starts this boot animation.

The existing button timer is `m_button_check_timer`, a 50 ms one-shot debounce
timer. It does not expire after a long hold. On a release event,
`timer_button_event_handle()` compares the app-timer counter with the shared
`m_last_btn_press` and classifies the release as long when it exceeds one second.
The main loop later calls `button_press_process()`, which looks up the configured
long action and dispatches it through `run_button_function_by_settings()`.

Therefore, simultaneous A+B and overlapping presses are not available to Bag
Mode. Long presses are also reserved for existing behavior. The replacement
gesture consumes only sequential debounced short releases and uses a one-shot
deadline to resolve delayed actions without GPIO polling or blocking delays.

### Deliberately absent

There is no:

- persisted Bag Mode setting;
- settings migration;
- protocol command;
- CLI, BLE-specific, or mobile control;
- generalized Wake Manager.

## Implementation history

| Stage | Result |
| --- | --- |
| Read-only analysis | Identified NFCT and LPCOMP as RF wake sources and documented recovery/test requirements. |
| Initial persistent implementation experiment | A five-file settings/command implementation was built in an earlier session but intentionally reverted; it is not current source. |
| Minimal committed proof of concept | Always ended RF sensing before System OFF; hardware test succeeded. |
| UltraForge v0.1.0 | Adds the hardware-tested retained A-B-A Bag Mode, B-A-B Flashlight Mode, five brightness levels, RF restoration, and mobile-compatible application DFU. |

Older session artifacts or summaries must not be used to claim that persistence
or commands currently exist.

## DFU architecture

The build produces signed Nordic DFU ZIP packages:

- application-only package for ordinary firmware updates;
- full package containing bootloader, application, and SoftDevice.

`nrfutil nrf5sdk-tools pkg generate` creates packages using target hardware
version, application/bootloader versions, SoftDevice requirements, and the
development private key path.

The bootloader verifies package metadata/signature and activates the image.
`nrfutil device program --traits nordicDfu` transfers the package over the
detected Nordic DFU transport.

Production release signing is not defined. The tracked development key must not
be treated as a production security boundary.

For v0.1.0, the application-only package is copied byte-for-byte to
`dist/UltraForge-v0.1.0-DFU.zip`, checksummed, and attached to the GitHub
Release. `dist/` remains ignored; release binaries are not source-controlled.
The archive contains only `application.bin`, `application.dat`, and
`manifest.json`, whose sole manifest image is `application`.

The UltraForge build workflow builds and validates this application-only path
without requiring `mergehex`. The tag workflow publishes the renamed ZIP and
SHA-256 through `gh release`.

Official upstream changes are fetched into `upstream-sync/YYYY-MM-DD`. Local and
GitHub workflows attempt a normal merge of `upstream/main`, preserve conflicts
for manual resolution, and never force-push or automatically merge the review
pull request.

## Build pipeline

```mermaid
flowchart LR
    Source[Application and bootloader source]
    GCC[Arm GNU Toolchain]
    App[application.elf/hex/bin]
    Boot[bootloader.elf/hex/bin]
    SD[S140 7.2.0 SoftDevice]
    NRF[nrfutil nrf5sdk-tools]
    Merge[mergehex]
    AppDFU[ultra/lite-dfu-app.zip]
    FullDFU[ultra/lite-dfu-full.zip]
    FullHEX[fullimage.hex and binaries archive]

    Source --> GCC
    GCC --> App
    GCC --> Boot
    App --> NRF --> AppDFU
    App --> NRF
    Boot --> NRF
    SD --> NRF --> FullDFU
    App --> Merge
    Boot --> Merge
    SD --> Merge --> FullHEX
```

The application compile and application DFU path are locally validated with the
permanent toolchain. The full merge path currently lacks `mergehex` on the local
`PATH`.

## Flashing pipeline

```mermaid
flowchart TD
    Package[Target-specific DFU ZIP]
    Enter[enter_dfu.py]
    Manual[Manual: device off, hold B, connect USB]
    Detect[Wait for USB 1915:521f]
    Target[Detect Ultra or Lite]
    Program[nrfutil device program]
    Boot[Secure DFU bootloader validates and installs]
    App[Application boots]

    Package --> Enter
    Enter -->|failed| Manual
    Enter --> Detect
    Manual --> Detect
    Detect --> Target --> Program --> Boot --> App
```

Flashing changes external device state and should be performed only with an
explicit target, verified package, and recovery plan.

## Future Wake Manager architecture

**Future boundary — not implemented.**

A future Wake Manager should centralize policy, not peripheral mechanics. The
current ownership should remain:

| Concern | Existing owner to preserve |
| --- | --- |
| Sleep scheduling and System ON/OFF selection | `utils/syssleep.c` |
| Final shutdown ordering and reset-reason interpretation | `app_main.c` |
| HF sensing lifecycle | `nfc_14a.c` through tag-emulation APIs |
| LF sensing/PWM/HFCLK lifecycle | `lf_tag_em.c` through tag-emulation APIs |
| Button GPIO sense | `app_main.c` button/GPIOTE setup |
| USB power/wake behavior | `usb_main.c` and POWER/VBUS hardware |
| Persisted policy, if approved | `settings.c` and versioned FDS record |
| Commands, if approved | `data_cmd.h` and `app_cmd.c` |

The minimal future shape is a policy object or module that answers which wake
sources should remain armed at the final System OFF transition. It should call
existing owner APIs rather than manipulate every peripheral itself.

```mermaid
flowchart LR
    Mode[Normal / accepted future mode]
    Policy[Future wake policy]
    Shutdown[Existing system_off_enter ordering]
    HF[Existing HF owner API]
    LF[Existing LF owner API]
    Buttons[Existing button sense]
    USB[Existing VBUS behavior]

    Mode --> Policy --> Shutdown
    Shutdown --> HF
    Shutdown --> LF
    Shutdown --> Buttons
    Shutdown --> USB
```

Required properties:

- normal policy exactly matches upstream behavior;
- policy decisions are separable from hardware operations;
- teardown occurs only after cancellable shutdown feedback;
- partial HF/LF slot configurations are valid;
- NRFX state and HFCLK references stay balanced;
- wake recovery is always defined;
- persistence and commands remain optional layers;
- policy can be tested without inventing a replacement power manager.

## Where future features should live

These are integration boundaries, not commitments:

| Feature concern | Appropriate boundary |
| --- | --- |
| Wake-source policy | Future small wake-policy module plus existing `system_off_enter()` |
| Mode runtime state | A focused application policy module; persist only through `settings.c` if approved |
| Mode protocol commands | `data_cmd.h` IDs and validated `app_cmd.c` handlers |
| CLI support | `software/script/chameleon_cmd.py` and related enum/CLI modules after firmware protocol stabilizes |
| BLE behavior | Transport stays in `ble_main.c`; feature semantics should remain in command/application policy |
| USB behavior | Transport stays in `usb_main.c`; do not duplicate feature logic |
| LED effects | `rgb_marquee.c/.h`, with explicit ownership/cancellation |
| Button gestures | Existing GPIOTE/debounce flow in `app_main.c`, or a small focused input state machine if justified |
| Power-profile measurement/policy | Existing sleep/power boundary plus accepted Wake Manager policy |
| Settings migrations | `settings.c/.h` and FDS versioning |
| Storage format | Existing tag/settings persistence modules and IDs |
| DFU/release policy | Build/release tooling and bootloader only when the feature truly requires it |

Future features must begin with a scoped proposal, compatibility impact,
recovery path, and hardware acceptance tests. They should not be added merely
because a directory or reserved setting bit exists.
