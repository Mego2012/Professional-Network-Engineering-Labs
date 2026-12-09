"""Offline unit tests for scripts/intent.py - run with: python3 -m unittest discover -s tests"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "scripts"))

from intent import diff, load_intent, render, validate_intent  # noqa: E402

INTENT = HERE.parent / "intent"


class IntentTests(unittest.TestCase):
    def test_good_intent_is_valid(self):
        self.assertEqual(validate_intent(load_intent(INTENT / "R1.yaml")), [])

    def test_invalid_intent_is_rejected(self):
        errors = validate_intent(load_intent(INTENT / "R1-invalid.yaml"))
        text = "\n".join(errors)
        self.assertIn("listed twice", text)
        self.assertIn("'enabled' must be true or false", text)
        self.assertIn("loopbacks must use a /32", text)
        self.assertIn("invalid ipv4", text)

    def test_render_loopback(self):
        body = render({"name": "Loopback100", "ipv4": "10.0.0.100/32"})["ietf-interfaces:interface"]
        self.assertEqual(body["type"], "iana-if-type:softwareLoopback")
        self.assertEqual(body["ietf-ip:ipv4"]["address"][0]["netmask"], "255.255.255.255")

    def test_diff_create_update_none(self):
        desired = render({"name": "Loopback100", "description": "a", "ipv4": "10.0.0.100/32"})
        self.assertEqual(diff(None, desired)["action"], "create")
        self.assertEqual(diff(desired, desired)["action"], "none")
        changed = render({"name": "Loopback100", "description": "b", "ipv4": "10.0.0.100/32"})
        result = diff(changed, desired)
        self.assertEqual(result["action"], "update")
        self.assertEqual(set(result["changes"]), {"description"})


if __name__ == "__main__":
    unittest.main()
