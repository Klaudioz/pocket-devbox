import unittest
from unittest.mock import patch

import usage


class Quotas(unittest.TestCase):
    @patch("usage.read_json")
    def test_offline_is_not_zero(self, read):
        read.return_value = [{"source": "offline", "usage": {"primary": {"usedPercent": 0}}}]
        self.assertFalse(usage.quota("Antigravity")[0])

    @patch("usage.read_json")
    def test_opencode_local_estimate(self, read):
        read.return_value = [{"source": "cli", "usage": {
            "primary": {"usedPercent": 0, "windowMinutes": 300},
            "secondary": None, "tertiary": {"usedPercent": 33, "windowMinutes": 43200}}}]
        rows, source, _ = usage.quota("OpenCode Go")
        self.assertEqual(source, "estimate")
        self.assertEqual(rows, [("5h", 0, None), ("month", 33, None)])

    @patch("usage.read_json")
    def test_claude_cache(self, read):
        read.return_value = [{"name": "default", "usage": {"weekly": {"percent": 24}}}]
        self.assertEqual(usage.quota("Claude")[0], [("week", 24, None)])
        self.assertNotIn("--all", read.call_args.args[0])
