# Shared KestrelSAT helper files

These files are shared by several labs. This folder holds the master copies, and each lab
folder has its own copy of the ones it uses, so a lab still opens and builds by itself.

**To change one:** edit it here, then run this from the top of the repository:

```
python 09_tools/sync_lab_common.py
```

`python 09_tools/sync_lab_common.py --check` lists any lab copy that differs from its master.

| File | What it does |
| --- | --- |
| `include/kestrelsat_pins.h` | Every pin number, for both boards, and the I2C addresses and wheel constants |
| `include/link.h`, `src/link.cpp` | Sends text and data lines to USB and the XBee, and reads commands from both |
| `include/status_led.h`, `src/status_led.cpp` | Sets the color of the RGB status LED |
| `include/sd_files.h`, `src/sd_files.cpp` | Saves data to numbered .csv files on the SD card |
| `include/power_sensors.h`, `src/power_sensors.cpp` | Solar panel and battery voltage and current |
| `include/reaction_wheel.h`, `src/reaction_wheel.cpp` | Wheel throttle, with a gradual start, and wheel speed |

The table `LABS` in the script says which lab uses which files.

The format of the lines is described in [PROTOCOL.md](../PROTOCOL.md).
