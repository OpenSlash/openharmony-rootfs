#!/usr/bin/env python3
"""Writes the product OpenHarmony builds the root filesystem from.

usage: product.py OHOS_ROOT PRODUCT

It is the release's own rk3568 product for arm64, without the board's
firmware and drivers, which exist for 32-bit arm only.
"""
import json
import pathlib
import sys

root, name = pathlib.Path(sys.argv[1]), sys.argv[2]
config = json.loads((root / "vendor/hihope/rk3568/config.json").read_text())
config.update(product_name=name, target_cpu="arm64", target_os="ohos")
kept = [s for s in config["subsystems"] if s["subsystem"] != "rockchip_products"]
if len(kept) == len(config["subsystems"]):
    sys.exit("rockchip_products is not in the rk3568 product any more, check product.py")
config["subsystems"] = kept

# The build expects every product to define a component named after it.
component = f"product_{name}"
bundle = {
    "name": f"@openslash/{name}",
    "description": "OpenHarmony root filesystem for containers",
    "version": "1.0",
    "component": {
        "name": component,
        "subsystem": component,
        "adapted_system_type": ["standard"],
        "deps": {"components": [], "third_party": []},
        "build": {"sub_component": []},
    },
}

out = root / "vendor/openslash" / name
out.mkdir(parents=True, exist_ok=True)
(out / "config.json").write_text(json.dumps(config, indent=2) + "\n")
(out / "bundle.json").write_text(json.dumps(bundle, indent=2) + "\n")
