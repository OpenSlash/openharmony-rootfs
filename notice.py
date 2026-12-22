#!/usr/bin/env python3
"""Prints the licenses of the software in the image.

usage: notice.py OHOS_ROOT

Each OpenHarmony component names its license files in README.OpenSource.
"""
import json
import pathlib
import sys

root = pathlib.Path(sys.argv[1]) / "third_party"
rule = "=" * 72
for component in ("musl", "mksh", "toybox", "openssl", "zlib", "selinux", "pcre2"):
    for entry in json.loads((root / component / "README.OpenSource").read_text()):
        print(f"{rule}\n{entry['Name']} {entry['Version Number']} ({entry['License']})\n{rule}\n")
        for file in dict.fromkeys(entry["License File"].split(";")):
            print((root / component / file.strip()).read_text(errors="replace"))
print(f"{rule}\nlibc++ (Apache-2.0 WITH LLVM-exception)\n{rule}\n")
print((pathlib.Path(__file__).parent / "licenses/libcxx.txt").read_text())
