#!/usr/bin/env python3
"""Lab 04-16: compare an identity/mail tenant snapshot with the target baseline and list the control gaps.

  tenant_posture.py data/tenant-config.json configs/final/tenant-baseline.json
"""
import json
import sys


def flat(d, prefix=""):
    for k, v in d.items():
        if k.startswith("_"):
            continue
        if isinstance(v, dict):
            yield from flat(v, f"{prefix}{k}.")
        else:
            yield f"{prefix}{k}", v


def main():
    cur, base = (dict(flat(json.load(open(p, encoding="utf-8")))) for p in sys.argv[1:3])
    gaps = 0
    for key, want in base.items():
        if key == "privileged_roles.global_admin_standing_max":
            have = len(cur.get("privileged_roles.global_admin_standing", []))
            ok = have <= want
            have = f"{have} standing Global Admins"
        elif key == "password_policy.min_length":
            have = cur.get(key)
            ok = have >= want
        else:
            have = cur.get(key)
            ok = have == want
        gaps += not ok
        print(f"{'OK ' if ok else 'GAP'}  {key:45} current={have!s:28} target={want}")
    print(f"{gaps} control gap(s)")


if __name__ == "__main__":
    main()
