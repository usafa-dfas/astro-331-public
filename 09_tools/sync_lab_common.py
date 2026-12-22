"""Copy the shared helper files into every lab that uses them.

    python 09_tools/sync_lab_common.py            copy the master files into each lab
    python 09_tools/sync_lab_common.py --check    only report copies that differ

The masters are in 05b_lab-code/common/. LABS says which helpers each lab uses.
"""
import sys
from pathlib import Path

BASIC = ["kestrelsat_pins", "link", "status_led"]
LABS = {
    "Astro331_Lab3_Code": BASIC + ["sd_files"],
    "Astro331_Lab4_Code": BASIC,
    "Astro331_Lab6_Code": BASIC + ["sd_files", "power_sensors"],
    "Astro331_Lab7_Code": BASIC + ["sd_files", "power_sensors", "reaction_wheel"],
}

LAB_CODE = Path(__file__).resolve().parent.parent / "05b_lab-code"
COMMON = LAB_CODE / "common"


def content(path):
    """File content, ignoring whether git gave it Windows or Unix line endings."""
    return path.read_bytes().replace(b"\r\n", b"\n") if path.exists() else None


check_only = "--check" in sys.argv
different = 0
for master in sorted(COMMON.glob("*/*.*")):          # include/*.h and src/*.cpp
    for lab, helpers in LABS.items():
        if master.stem not in helpers:
            continue
        copy = LAB_CODE / lab / master.relative_to(COMMON)
        if content(copy) == content(master):
            continue
        different += 1
        print(("DIFFERENT  " if check_only else "copied     ")
              + str(copy.relative_to(LAB_CODE)))
        if not check_only:
            copy.write_bytes(master.read_bytes())

if different == 0:
    print("All lab copies match.")
sys.exit(1 if check_only and different else 0)
