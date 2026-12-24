# KestrelSAT hardware bring-up

An instructor tool for Phase 0 of the XBee / RP2040 update. It checks every KestrelSAT
peripheral, one at a time, on the **Feather RP2040 Adalogger** (default) or the
**ESP32 Thing Plus**, and prints PASS / WARN / FAIL over USB.

## How to run it

1. Open this folder in VS Code with PlatformIO. `default_envs` in `platformio.ini` picks the
   board (`adalogger_rp2040` or `esp32thing_plus`).
2. Upload. On the Adalogger, hold BOOT, tap RESET, release BOOT if the upload can't find the board.
3. Open the Serial Monitor (or the KestrelSAT GCS, Direct Connection) at 115200 baud.
4. The quick checks run at start-up: I2C scan, both INA238s, IMU, SD card, sun sensors.
   The LED ends green (all passed), yellow (warnings) or red (a failure).
5. Then type a letter and press Enter:

| Key | Check |
| --- | --- |
| `a` | Run the quick checks again |
| `x` | Read the KestrelSAT XBee settings with `+++` / `AT` commands. Proves both XBee wires work, and shows whether the new profile (115200 baud) is loaded |
| `u` | Link test: sends `bring-up hello N` over XBee each second and prints anything the ground sends back |
| `m` | Spins the reaction wheel at +50 %, -50 % and +100 % (about 20 s, with gradual speed changes) and checks the encoder counts both ways |
| `s` | Sun sensor voltages until you press Enter, from the ADS1015, or from the MCU pins A0-A3 if no ADS1015 is found |
| `p` | Solar and battery voltage and current for 10 s |

## Wiring on the Adalogger (proposed)

All pins are 3.3 V. These pin choices are proposed; change them in
`include/bringup_pins.h` if the bring-up shows a better choice.

| Peripheral | Adalogger pin | ESP32 Thing Plus pin (today) |
| --- | --- | --- |
| XBee DOUT (radio transmit) | RX (GP1) | 16 |
| XBee DIN (radio receive) | TX (GP0) | 17 |
| I2C: INA238 solar `0x40`, INA238 battery `0x44`, ADS1015 `0x48`, IMU `0x69` | SDA / SCL | SDA / SCL |
| Sun sensors +X, +Y, -X, -Y on ADS1015 inputs A0, A1, A2, A3 (`0x48`) | SDA / SCL (without an ADS1015: A0, A1, A2, A3) | A0, A1, A2, A3 |
| Motor driver PWM1, PWM2 | 9, 10 | 33, 15 |
| Encoder A, B | 11, 12 | 14, 32 |
| SD card | built in (SPI1, CS GP23) | built in (CS 5) |
| Camera CS (Lab 5) | 25 | 12 |

**Encoder power (Pololu 4802 motor).** The encoder needs at least 3.5 V, and its A and B
outputs swing up to whatever voltage powers it. Power it from 5 V and put a 5 V to 3.3 V level
shifter between A / B and pins 11 / 12. Never connect 5 V encoder outputs straight to the
Adalogger. On the motor's own leads, green is encoder ground and blue is encoder power; the
extension cable used in the labs has different colors.

For a kit with the older Pololu 4758 motor, set `ENCODER_COUNTS_PER_WHEEL_REV` to 640 in
`include/bringup_pins.h`.

The battery INA238 needs its A1 address jumper soldered closed so it answers at `0x44`.

**INA238 current path.** Solar: array + to VIN+, VIN- to the power manager's solar input.
Battery: battery + to VIN+, VIN- to the power manager's battery input. The sketch flips the
battery sign so that + means charging and - means discharging.

## XBee profiles

Load these in XCTU before the `x` and `u` checks
(they are in `05a_lab-guidance/Lab4_Communication-Subsystem/`):

- `KestrelSAT_sat_profile_2014.xpro` on the KestrelSAT radio
- `KestrelSAT_ground_profile_2014.xpro` on the ground radio

Both start from `KestrelSAT_omni_profile_2014.xpro` (same firmware, "reset settings" on).
Changes from the factory defaults:

| Setting | Factory default | Old omni profile | Sat profile | Ground profile |
| --- | --- | --- | --- | --- |
| `ID` PAN ID | `3332` | `0007` | `0007` | `0007` |
| `DL` destination | `0` | `FFFF` | `FFFF` | `FFFF` |
| `BD` baud | `3` (9600) | default | `7` (115200) | `7` (115200) |
| `AP` mode | `0` (transparent) | default | default | `1` (API, no escapes) |

Everything else stays at the factory default, including `CH` (`C`), `AO` (`2`, legacy
0x80/0x81 receive frames that include RSSI), `PL` (`4`) and `EE` (encryption off).
Teams will change `ID` and `CH` after loading.

With the ground profile loaded the ground radio speaks API frames, so the `u` link test
shows framed binary in a plain serial terminal. Use XCTU's API console (or the sat profile
on the ground radio) to read the text during bring-up.
