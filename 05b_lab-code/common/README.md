# Shared KestrelSAT helper files

These files are used by every lab. This folder holds the master copies, and each lab folder
has its own copy, so a lab still opens and builds by itself.

**To change one:** edit it here, then run this from the top of the repository:

```
python 09_tools/sync_lab_common.py
```

`python 09_tools/sync_lab_common.py --check` lists any lab copy that differs from its master.

| File | What it does |
| --- | --- |
| `include/kestrelsat_pins.h` | Every pin number, for both boards |
| `include/link.h`, `src/link.cpp` | Sends text and data lines to USB and the XBee, and reads commands from both |
| `include/status_led.h`, `src/status_led.cpp` | Sets the color of the RGB status LED |

The format of the lines is described in [PROTOCOL.md](../PROTOCOL.md).
