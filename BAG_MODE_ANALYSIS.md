# Bag Mode Analysis

## Scope and conclusion

This document describes the sleep and wake behavior of the Chameleon Ultra
firmware at commit `f349dbe` (`v2.2.0` / `main`) and proposes a minimal Bag
Mode. No firmware behavior is changed by this document.

The firmware has two sleep levels:

1. System ON idle, entered through `nrf_pwr_mgmt_run()`. The CPU sleeps but
   enabled peripheral interrupts can resume execution.
2. System OFF, entered through `sd_power_system_off()`. A supported hardware
   wake source resets the nRF52840 and the application boots from its reset
   vector.

The unwanted wake behavior is intentional in the current design. HF wake uses
the nRF52840 NFCT field detector. LF wake uses the nRF52840 LPCOMP connected to
the board's analog LF RSSI/peak-detector node. Neither path uses the MFRC522
interrupt or LF reader GPIOTE input.

## Wake source table

### System OFF wake/reset sources

| Source | Hardware mechanism | Firmware setup | Reset indication | Behavior after wake |
|---|---|---|---|---|
| Button B | GPIO `SENSE`/PORT event, configured by low-power GPIOTE | `button_init()`; `BUTTON_1`, Ultra P1.02, active high with pulldown | `RESETREAS.OFF` | Full reset; `check_wakeup_src()` starts BLE advertising and the button-wake timeout |
| Button A | GPIO `SENSE`/PORT event, configured by low-power GPIOTE | `button_init()`; `BUTTON_2`, Ultra P0.26, active high with pulldown | `RESETREAS.OFF` | Same as Button B |
| HF 13.56 MHz field | nRF52840 integrated NFCT analog field detector | `nfc_tag_14a_sense_switch(true)` calls `nrfx_nfct_init()` and `nrfx_nfct_enable()` | `RESETREAS.NFC` | Full reset; field-wake indication; NFCT is reinitialized after boot |
| LF 125 kHz field | nRF52840 LPCOMP on `LF_RSSI`, Ultra P0.02/AIN0 | `lpcomp_init()` with `VDD/16`, `UP`, 50 mV hysteresis | `RESETREAS.LPCOMP` | Full reset; field-wake indication; LPCOMP and LF PWM are reinitialized after boot |
| LF field already present while entering off | Software workaround, not a hardware edge wake | `system_off_enter()` samples LPCOMP, sets `GPREGRET1` bit 0 and requests reset | Software reset plus `GPREGRET1` bit 0 | Treated as an LF field wake |
| USB insertion | POWER peripheral VBUS detector | Hardware VBUS detection; USB power events are enabled after application initialization | `RESETREAS.VBUS` | Full reset; BLE advertising remains enabled and deep sleep is suppressed while USB is present |

`RESETREAS.OFF` identifies a GPIO/System OFF wake but does not identify which
button caused it. The current firmware labels every `OFF` reset as a button
wake because the two buttons are the only GPIO sense sources deliberately left
armed in normal tag-mode System OFF.

### System ON interrupt wake sources

While the main loop calls `nrf_pwr_mgmt_run()`, any enabled interrupt can
resume the CPU. Application-visible sources include:

| Category | Events capable of resuming System ON idle |
|---|---|
| GPIO/GPIOTE | Button A/B PORT events; `LF_OA_OUT` edges during active LF reader capture |
| Timers/RTC | Sleep timer, button debounce, BSP timer, battery timer, delayed reset, BLE advertising and connection-parameter timers, SoftDevice timers |
| USB | Power detected/removed/ready, suspend/resume, USBD start/stop, CDC port and transfer events |
| BLE/SoftDevice | Advertising radio work, connect/disconnect, NUS RX, GATT, pairing/security, PHY and timeout events, SOC/timeslot notifications |
| HF tag emulation | NFCT field detected/lost, RX/TX frame start/end, NFCT errors and timeouts |
| LF tag emulation | LPCOMP `UP`; PWM stopped/end-of-burst events used to check field loss |
| Reader operations | Operation-specific SPIM, PWM, SAADC, timer and GPIOTE completions while reader mode is active |
| Other | SAADC completion and FDS/SoftDevice flash-operation notifications |

These System ON events are not direct System OFF wake sources. A watchdog
timeout causes a reset, rather than an ordinary CPU resume.

## Exact files and functions

### Central power and wake logic

- `firmware/application/src/app_main.c`
  - `main()` initializes hardware, FDS, settings, USB, BLE, buttons, sleep
    handling and tag emulation, then calls `check_wakeup_src()` and
    `tag_mode_enter()`.
  - `button_init()` configures both buttons using
    `NRFX_GPIOTE_CONFIG_IN_SENSE_TOGGLE(false)`.
  - `button_pin_handler()` starts the debounce timer for either button.
  - `timer_button_event_handle()` handles debounced input and cancels an
    in-progress shutdown animation.
  - `system_off_enter()` saves state, runs shutdown feedback, configures
    low-leakage GPIO states, handles an already-present LF field and calls
    `sd_power_system_off()`.
  - `check_wakeup_src()` reads and clears `RESETREAS` and `GPREGRET1`, selects
    the wake feedback, controls BLE advertising and starts the appropriate
    sleep timer.
- `firmware/application/src/utils/syssleep.c`
  - `sleep_timer_init()` creates the one-shot deep-sleep timer.
  - `sleep_timer_start()` starts it only when USB is absent, BLE is
    disconnected, tag emulation is inactive and the reader field generator is
    off.
  - `sleep_timer_stop()` cancels the pending transition.
  - `sleep_system_run()` selects `system_off_enter()` or
    `nrf_pwr_mgmt_run()`.
- `firmware/application/src/utils/syssleep.h`
  - Defines button, field, USB, BLE and first-power sleep delays.

### HF wake and emulation

- `firmware/application/src/rfid/nfctag/hf/nfc_14a.c`
  - `nfc_tag_14a_sense_switch()` initializes/enables or uninitializes NFCT.
  - `nfc_tag_14a_event_callback()` handles field detection/loss and NFCT
    receive/transmit events. On field detection it stops the sleep timer, sets
    `g_is_tag_emulating`, updates LEDs, disables automatic collision
    resolution, forces NFCT activated and enables receive.
- `firmware/application/src/rfid/nfctag/tag_emulation.c`
  - `tag_emulation_sense_switch_all()` enables HF only when the active slot has
    a defined, enabled HF tag.
  - `tag_emulation_sense_run()` enables the eligible HF and LF sensing paths.
  - `tag_emulation_sense_end()` uninitializes both paths and explicitly blocks
    RF wake.

HF wake is provided by the nRF52840 NFCT peripheral. The MFRC522 is not involved
in tag-mode wake.

### LF wake and emulation

- `firmware/application/src/rfid/nfctag/lf/lf_tag_em.c`
  - `lpcomp_init()` selects `LF_RSSI`, `NRF_LPCOMP_REF_SUPPLY_1_16`,
    `NRF_LPCOMP_DETECT_UP` and 50 mV hysteresis.
  - `is_lf_field_exists()` enables and samples LPCOMP.
  - `lpcomp_event_handler()` starts LF emulation when an `UP` event occurs.
  - `lf_sense_enable()` requests the crystal HF clock, initializes LPCOMP and
    PWM, and handles a field that is already present.
  - `lf_sense_disable()` uninitializes PWM and LPCOMP and releases the HF
    clock.
  - `lf_tag_125khz_sense_switch()` controls the complete LF sense path.
- `firmware/common/hw_connect.c`
  - `hw_connect_init()` maps Ultra `LF_RSSI_PIN` to P0.02 and
    `LF_RSSI` to `NRF_LPCOMP_INPUT_0`.
- `firmware/application/src/rfid/reader/lf/lf_125khz_radio.c`
  - `lf_125khz_gpio_handler()` and the GPIOTE setup on `LF_OA_OUT` are for
    active LF reader decoding, not System OFF field wake.

The LF path is:

```text
125 kHz reader field
  -> LF antenna and analog envelope/peak detector
  -> voltage rise on LF_RSSI (P0.02/AIN0)
  -> LPCOMP crosses VDD/16
  -> LPCOMP System OFF wake/reset
```

### Buttons and board mapping

- `firmware/common/hw_connect.c`
  - Ultra hardware revision 1: `BUTTON_1` is P1.02 and `BUTTON_2` is P0.26.
- `firmware/common/hw_connect.h`
  - `BUTTON_PULL` is `NRF_GPIO_PIN_PULLDOWN`.
- `firmware/application/src/settings.h`
  - Notes that disabling a button's application function does not disable its
    ability to wake the device.

### USB and BLE

- `firmware/application/src/usb_main.c`
  - `usb_cdc_init()` registers `usbd_user_ev_handler()`.
  - `usbd_user_ev_handler()` stops the sleep timer on USB power detection and
    starts a delayed sleep after removal.
  - `cdc_acm_user_ev_handler()` handles port and transfer events.
- `firmware/application/src/ble_main.c`
  - `ble_evt_handler()` tracks connection state and starts a delayed sleep
    after disconnection.
  - BLE advertising is started by `check_wakeup_src()` for button and USB
    wakes, but not RF wakes.

### Persistent storage

- `firmware/application/src/settings.c`
  - `settings_load_config()` reads the settings record through FDS.
  - `settings_save_config()` writes only when its CRC comparison detects a
    change.
  - `settings_migrate()` initializes fields added by newer settings versions.
- `firmware/application/src/settings.h`
  - `settings_data_t` is the persisted settings layout. Version 6 currently
    has five unused `reserved0` bits.
- `firmware/application/src/utils/fds_ids.h`
  - Settings use file ID `0x1001`, record key `0x0001`.
  - Slot configuration uses file ID `0x1000`, record key `0x0001`.
- `firmware/application/src/utils/fds_util.c`
  - Provides synchronous FDS reads, writes and event completion handling.
- `firmware/application/src/rfid/nfctag/tag_emulation.c`
  - `tag_emulation_load_config()`, `tag_emulation_save_config()` and
    `tag_emulation_save()` persist slot state and tag data.
- `firmware/application/src/data_cmd.h` and
  `firmware/application/src/app_cmd.c`
  - Define and dispatch existing get/set/save/reset settings commands.

## Complete sleep-to-wake call flow

### Normal runtime to System ON idle

```text
main()
  -> application initialization
  -> check_wakeup_src()
  -> tag_mode_enter()
       -> tag_emulation_sense_run()
  -> main loop
       -> sleep_system_run(system_off_enter, nrf_pwr_mgmt_run)
            -> no deep-sleep timeout pending
                 -> nrf_pwr_mgmt_run()
                      -> CPU System ON sleep
                      -> any enabled interrupt resumes execution
```

### Runtime to System OFF

```text
An inactivity condition calls sleep_timer_start(delay)
  -> USB must be disconnected
  -> BLE must be disconnected
  -> g_is_tag_emulating must be false
  -> reader HF field generator must be off
  -> app_timer_start(m_app_sleep_timer)

timer_sleep_event_handle()
  -> m_system_off_enter = true

main loop
  -> sleep_system_run()
       -> system_off_enter()
            -> m_system_off_processing = true
            -> tag_emulation_save()
                 -> save slot configuration if changed
                 -> save modified tag data
            -> shutdown LED animation
                 -> a button GPIOTE/PORT event can cancel shutdown
            -> clear NFCT and LPCOMP interrupt-enable bits
            -> configure RAM retention
            -> configure low-leakage GPIO states
            -> wait 50 ms
            -> app_timer_stop_all()
            -> is_lf_field_exists()
                 -> if high:
                      set GPREGRET1 bit 0
                      nrf_pwr_mgmt_shutdown(RESET)
                 -> if low:
                      sd_power_system_off()
```

Clearing NFCT/LPCOMP interrupt bits does not remove their configured System OFF
wake function. NFCT remains enabled for field sensing and LPCOMP remains
configured as a wake source.

### Button wake

```text
A or B rises while in System OFF
  -> GPIO DETECT from PIN_CNF.SENSE
  -> System OFF reset; RESETREAS.OFF
  -> reset vector and main()
  -> initialize hardware, FDS/settings, USB, BLE, buttons and tag data
  -> check_wakeup_src()
       -> recognize OFF
       -> advertising_start(false)
       -> button-wake animation
       -> sleep_timer_start(button wake delay)
  -> tag_mode_enter()
       -> select emulation antenna
       -> 60 ms settling delay on Ultra
       -> tag_emulation_sense_run()
  -> main loop
```

### HF field wake

```text
13.56 MHz field appears while NFCT sense is enabled in System OFF
  -> NFCT field detector
  -> System OFF reset; RESETREAS.NFC
  -> reset vector and main()
  -> load settings, active slot and tag data
  -> check_wakeup_src()
       -> recognize NFC
       -> green/RF field feedback
       -> do not start BLE advertising
       -> start field-wake sleep delay
  -> tag_mode_enter()
       -> 60 ms Ultra antenna settling delay
       -> tag_emulation_sense_run()
            -> nfc_tag_14a_sense_switch(true)
                 -> nrfx_nfct_init()
                 -> nrfx_nfct_enable()
                 -> field-detected event
                      -> nfc_tag_14a_event_callback()
                      -> g_is_tag_emulating = true
                      -> activate NFCT and enable RX
  -> normal ISO 14443A emulation
```

### LF field wake

```text
125 kHz field raises LF_RSSI above VDD/16 in System OFF
  -> LPCOMP UP condition
  -> System OFF reset; RESETREAS.LPCOMP
  -> reset vector and main()
  -> load settings, active slot and tag data/PWM sequence
  -> check_wakeup_src()
       -> recognize LPCOMP
       -> blue/RF field feedback
       -> do not start BLE advertising
       -> start field-wake sleep delay
  -> tag_mode_enter()
       -> tag_emulation_sense_run()
            -> lf_tag_125khz_sense_switch(true)
                 -> lf_sense_enable()
                 -> initialize LPCOMP and PWM
                 -> sample already-present field
                 -> lpcomp_event_handler(UP)
                      -> g_is_tag_emulating = true
                      -> start finite PWM modulation bursts
  -> pwm_handler() periodically releases modulation and samples field
       -> field remains: start another burst
       -> field lost: lf_field_lost() and start sleep delay
```

RF emulation does not operate while the MCU is still in System OFF. It begins
after a reset and after most application initialization, persistent-data loads
and wake feedback. It begins before entry into the infinite main loop because
`tag_mode_enter()` re-enables sensing immediately before that loop.

## Existing controls and prior art

No pocket mode, bag mode, transport mode, travel mode, global RF-wake toggle or
disabled implementation of one was found in source comments or local Git
history.

Per-slot `enabled_hf` and `enabled_lf` flags already determine whether the
corresponding sensor is initialized. They are not a suitable Bag Mode because
they also disable ordinary emulation for that slot.

`tag_emulation_sense_end()` is explicitly documented as blocking both
RF-related events and MCU wake. This is the appropriate existing abstraction
for removing the RF wake sources before System OFF.

## Proposed minimal implementation

### Persistent setting

Add one `bag_mode` bit to `settings_data_t`, consuming one bit currently in
`reserved0`. Increment `SETTINGS_CURRENT_VERSION` from 6 to 7 and add a
migration step that initializes `bag_mode` to `false`.

Required properties:

- Default is `false`, retaining existing behavior.
- `settings_get_bag_mode()` and `settings_set_bag_mode()` expose it.
- Existing FDS settings storage and `settings_save_config()` persist it.
- Settings reset returns it to `false`.

Using an existing reserved bit limits flash-layout changes, but the compiled
layout and migration must still be verified explicitly because C bit-field
layout is implementation-defined.

### Command interface

Add get/set commands adjacent to the existing settings commands in
`data_cmd.h` and `app_cmd.c`. The setter should validate a one-byte Boolean.
Persistence should follow the established pattern: update the in-RAM setting,
then use the existing save-settings command, unless the API contract
deliberately specifies immediate persistence.

This allows normal wake to be restored without reflashing:

1. Press either button.
2. Connect over BLE or USB.
3. Clear Bag Mode and save settings.
4. On the next sleep transition, normal NFCT/LPCOMP wake remains armed.

### System OFF behavior

When Bag Mode is active, `system_off_enter()` should fully disable the RF sense
paths before committing to System OFF:

```c
if (settings_get_bag_mode()) {
    tag_emulation_sense_end();
}
```

The Bag Mode branch must also skip the existing `is_lf_field_exists()` /
`GPREGRET1` reset workaround. Otherwise an already-present LF field can still
force a reset rather than permitting System OFF.

The intended high-level branch is:

```text
if Bag Mode:
    tag_emulation_sense_end()
    do not execute the LF-present reset workaround
else:
    retain the current LF-present workaround

enter sd_power_system_off()
```

Do not rely only on `NRF_NFCT->INTENCLR` or `NRF_LPCOMP->INTENCLR`; interrupt
masks and System OFF wake configuration are different concerns. Reuse
`tag_emulation_sense_end()` so HF is uninitialized through NRFX and LF PWM,
LPCOMP and its HF clock request are released consistently.

Do not uninitialize GPIOTE globally. Both button pin sense configurations must
remain armed. USB VBUS wake may also remain enabled.

### Awake behavior

Bag Mode should suppress RF wake only at the final System OFF transition. A
button wake still performs the normal boot and `tag_mode_enter()`, so HF and LF
emulation work normally while awake. At the next transition to System OFF,
the sensors are removed again.

This behavior satisfies both requirements:

- An RF field cannot wake an already-off device.
- A button-woken device can still emulate a card normally.

### LED feedback

Recommended feedback:

- Bag Mode enabled: three short red flashes, then restore the current slot
  display while awake.
- Bag Mode disabled: three short green flashes, then restore the current slot
  display.
- During a Bag Mode shutdown: one short red pulse before LEDs are cleared.

Do not use the white RF field LED as the primary mode indication because it
already means that an external field is present. Feedback routines must not
leave the sleep timer stopped or set `g_is_tag_emulating`.

## Possible risks

1. **LF field already present.** The current reset workaround is deliberately
   designed for a high comparator level at shutdown. Bag Mode must bypass it,
   but only after LPCOMP is completely disabled.
2. **Shutdown while RF emulation is active.** `sleep_timer_start()` refuses to
   start while `g_is_tag_emulating` is true. Bag Mode cannot force off in the
   middle of a legitimate transaction unless its enable command explicitly
   requests a controlled shutdown. A continuous field can therefore delay
   entry into Bag Mode until the field is lost.
3. **NRFX state consistency.** Direct register changes without updating the
   NRFX state machines could make the next initialization fail. The existing
   `tag_emulation_sense_end()` path should be used instead.
4. **LF HFCLK reference balance.** `lf_sense_enable()` requests HFCLK and
   `lf_sense_disable()` releases it. Repeated or out-of-order calls must not
   underflow or leak the SoftDevice reference count.
5. **Partial initialization.** Active slots may contain only HF, only LF,
   neither, or both. Disable operations must remain valid in every state.
6. **Bit-field migration and ABI.** Adding a settings bit requires a version
   migration and compile-time/runtime confirmation that `sizeof(settings_data_t)`
   remains compatible with the intended record layout.
7. **Older/newer firmware interchange.** Downgrading after writing a version 7
   settings record will cause version handling in older firmware to load
   defaults. This should be documented.
8. **Button wake classification.** `RESETREAS.OFF` cannot distinguish A from B.
   Bag Mode recovery should not depend on knowing which button caused reset.
9. **Button state during entry.** Existing shutdown cancellation behavior must
   remain intact. RF teardown should occur only after the cancellable feedback
   phase, or it must be reinitialized if shutdown is cancelled.
10. **Short-reader-field compatibility.** Normal mode is optimized for RF
    wake and rapid emulation. Bag Mode must default off and must not add delay
    to the normal field-wake path.
11. **USB semantics.** Bag Mode as proposed blocks RF wake, not VBUS wake. If a
    stricter transport mode is later desired, USB behavior must be specified
    separately.
12. **Settings command compatibility.** Clients that parse the fixed
    `GET_DEVICE_SETTINGS` payload must not receive an incompatible payload
    without coordinated client changes or a version-aware extension.
13. **Power consumption.** Verify current in actual System OFF. A peripheral
    that is interrupt-masked but still enabled may consume power even if it no
    longer wakes the device.
14. **LED polarity and timing.** LED pins have board-specific active levels.
    Feedback should reuse existing RGB/marquee helpers and be tested on both
    Ultra and Lite if the feature is shared.

## Recovery strategy

The primary recovery path should require no reflashing:

1. Press either A or B; GPIO sense remains available in Bag Mode.
2. Wait for button-wake initialization and BLE advertising, or attach USB.
3. Connect with a client that supports the Bag Mode setting.
4. Send `SET_BAG_MODE(false)`.
5. Save settings.
6. Confirm the green disable indication.
7. Let the device enter System OFF and verify that HF and LF field wake work
   again.

Additional safeguards:

- `RESET_SETTINGS` and factory reset must clear Bag Mode because its default is
  false.
- USB VBUS wake should remain available, providing a second recovery path if
  both buttons have a hardware fault.
- A future physical recovery gesture may use a simultaneous A+B long hold.
  It should be independent of configurable individual button actions and
  should not be required by the minimal implementation.
- Nordic DFU remains the last-resort recovery path, but ordinary Bag Mode use
  must never require it.

## Recommended build and test procedure

### Before implementation

1. Record the current commit and confirm a clean worktree.
2. Build the unmodified Ultra and, if supported by the change, Lite targets.
3. Record baseline binary sizes and `sizeof(settings_data_t)`.
4. On hardware, record baseline System OFF current and verify wake from:
   Button A, Button B, HF field, LF field and USB insertion.
5. Verify that only enabled tag types in the active slot arm their matching RF
   wake path.

### Static review after implementation

1. Confirm the setting defaults to false and has a version 6-to-7 migration.
2. Confirm no existing setting bits, button assignments or BLE PIN bytes move
   unexpectedly.
3. Confirm Bag Mode calls the complete RF teardown path before System OFF.
4. Confirm the LF-present reset workaround is skipped only in Bag Mode.
5. Confirm neither button is uninitialized and their GPIO sense configuration
   remains active.
6. Confirm normal-mode control flow is unchanged.
7. Confirm new command IDs do not collide with existing protocol commands.
8. Confirm all setter lengths and Boolean values are validated.

### Build checks

From `firmware/application`, use the repository's normal toolchain and targets,
for example the same target-specific `make` invocation used by CI/release
builds. Recommended checks are:

1. Clean Ultra application build.
2. Clean Lite application build if Bag Mode is compiled for Lite.
3. Bootloader/full-image packaging build as used for release artifacts.
4. Treat warnings as failures where the build supports it.
5. Compare map files, flash/RAM use and settings structure size with baseline.
6. Run existing software/CLI lint and unit tests for any command/client
   additions.

Do not flash a production device until the settings migration, default value
and button recovery paths have been reviewed.

### Hardware test matrix

| Bag Mode | Awake source/state | Test | Expected |
|---|---|---|---|
| Off/default | System OFF | Present HF field with enabled HF slot | Device wakes and HF emulates normally |
| Off/default | System OFF | Present LF field with enabled LF slot | Device wakes and LF emulates normally |
| Off/default | System OFF | Press A | Device wakes, advertises BLE and emulates normally |
| Off/default | System OFF | Press B | Same as A |
| On | System OFF | Present HF field repeatedly/continuously | No reset, LEDs or measurable active-current wake |
| On | System OFF | Present LF field repeatedly/continuously | No reset, LEDs or measurable active-current wake |
| On | System OFF | Place in simultaneous HF and LF fields | No RF wake |
| On | System OFF | Press A | Device wakes and both enabled emulation paths initialize |
| On | System OFF | Press B | Same as A |
| On | Button awake | Perform HF card transaction | Normal HF response |
| On | Button awake | Perform LF card transaction | Normal LF modulation |
| On | System OFF | Insert USB | Device wakes; configuration can be recovered |
| On then Off | Next System OFF | Present HF and LF separately | Normal field wake restored without reflashing |
| On | LF held high during attempted shutdown | Enter/settle into System OFF without reset loop |
| On | Button pressed during shutdown feedback | Shutdown cancellation remains safe and RF sensing is usable |

Repeat the relevant matrix for:

- HF-only, LF-only, dual-frequency and disabled/empty active slots.
- Full, minimal, symmetric and disabled animation settings.
- BLE connected/disconnected and USB connected/disconnected.
- Several rapid Bag Mode enable/disable cycles.
- Cold boot, warm reset, settings migration and settings reset.

### Power and reset-reason validation

1. Instrument or log `RESETREAS` and `GPREGRET1` during development.
2. In normal mode, verify HF produces `NFC`, LF produces `LPCOMP`, buttons
   produce `OFF`, and USB produces `VBUS`.
3. In Bag Mode, expose the device to HF/LF fields for an extended period and
   verify no reset reason is generated.
4. Measure System OFF current in normal and Bag modes. Bag Mode should be no
   worse and may be lower because NFCT/LPCOMP are disabled.
5. Verify LF field removal and PWM stop events correctly clear
   `g_is_tag_emulating` before the next sleep attempt.

## Expected Bag Mode sequence

```text
Bag Mode enabled and saved
  -> inactivity timeout
  -> system_off_enter()
  -> save tag/configuration changes
  -> cancellable shutdown feedback
  -> Bag Mode red shutdown indication
  -> tag_emulation_sense_end()
       -> NFCT uninitialized
       -> LPCOMP/PWM uninitialized
       -> LF HFCLK request released
  -> skip LF-present reset workaround
  -> sd_power_system_off()

HF or LF field appears
  -> no armed RF wake source
  -> device remains in System OFF

Either button is pressed
  -> GPIO sense/DETECT
  -> RESETREAS.OFF reset
  -> normal initialization and persistent settings load
  -> button-wake feedback and BLE advertising
  -> tag_mode_enter()
  -> HF/LF sensing and emulation initialized while awake
  -> normal card emulation available

Bag Mode disabled and saved
  -> green feedback
  -> next normal sleep leaves eligible NFCT/LPCOMP sensing armed
  -> normal RF field wake restored without reflashing
```
