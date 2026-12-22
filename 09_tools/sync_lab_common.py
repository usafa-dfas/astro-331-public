"""Copy the shared helper files into every lab that uses them.

    python 09_tools/sync_lab_common.py            copy the master files into each lab
    python 09_tools/sync_lab_common.py --check    only report copies that differ

The masters are in 05b_lab-code/common/. Add a lab to LABS when it moves to them.
"""
import sys
from pathlib import Path

LABS = ["Astro331_Lab4_Code"]

LAB_CODE = Path(__file__).resolve().parent.parent / "05b_lab-code"
COMMON = LAB_CODE / "common"


def content(path):
    """File content, ignoring whether git gave it Windows or Unix line endings."""
    return path.read_bytes().replace(b"\r\n", b"\n") if path.exists() else None


check_only = "--check" in sys.argv
different = 0
for master in sorted(COMMON.glob("*/*.*")):          # include/*.h and src/*.cpp
    for lab in LABS:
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
