import io
import json
import subprocess
import sys
import unittest
from pathlib import Path
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit

import lookup


class LookupTest(unittest.TestCase):
    def setUp(self):
        self.https = self.enterContext(patch("lookup.HTTPSConnection"))
        self.connection = self.https.return_value
        self.response = self.connection.getresponse.return_value.__enter__.return_value
        self.response.status = 200

    def search(self, args, rows):
        self.response.read.return_value = json.dumps({"hydra:member": rows}).encode()
        return lookup.read_lookup(io.BytesIO(json.dumps(args, ensure_ascii=False).encode()))

    def test_city_and_street(self):
        for args, resource in [(["city", "Львів"], "pw_cities"),
                               (["street", "А & Б", "101"], "pw_streets")]:
            result = self.search(args, [{"id": 23, "name": args[1]}])
            self.assertEqual(result["options"][0]["id"], 23)
            target = urlsplit(self.connection.request.call_args.args[1])
            self.assertEqual(target.path, "/api/" + resource)
            self.assertEqual(parse_qs(target.query)["name"], [args[1]])

    def test_building(self):
        number = "12/Б & 3"
        result = self.search(["building", number, "101", "202"],
                             [{"buildingName": number, "chergGpv": "2.1"}])
        self.assertEqual(result, {"options": ["2.1"], "limited": False})
        self.https.assert_called_once_with("power-api.loe.lviv.ua", timeout=10)
        method, path = self.connection.request.call_args.args
        self.assertEqual(method, "GET")
        self.assertEqual(urlsplit(path).path, "/api/pw_accounts")
        self.assertEqual(parse_qs(urlsplit(path).query), {
            "city.id": ["101"], "street.id": ["202"], "buildingName": [number], "pagination": ["false"],
        })

    def test_no_redirect(self):
        self.response.status = 307
        with self.assertRaises(ValueError):
            self.search(["city", "Example"], [])
        self.connection.request.assert_called_once()
        self.response.read.assert_not_called()

    def test_size_limits(self):
        with self.assertRaises(ValueError):
            lookup.read_lookup(io.BytesIO(b"x" * 4097))
        self.https.assert_not_called()
        with self.assertRaises(ValueError):
            self.search(["city", "Example"], ["x" * lookup.MAX_BYTES])
        self.response.read.assert_called_once_with(lookup.MAX_BYTES + 1)

    def test_invalid_input_does_not_echo_address(self):
        result = subprocess.run([sys.executable, "-B", str(Path(lookup.__file__))],
                                input=b'["building","private-number","invalid","123"]',
                                capture_output=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(result.stdout, b"")
        self.assertNotIn(b"private-number", result.stderr)
        self.assertNotIn(b"Traceback", result.stderr)
