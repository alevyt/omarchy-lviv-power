"""Look up an hourly outage group in Lvivoblenergo's public address directory."""

import json
import re
import sys
from contextlib import closing
from http.client import HTTPException, HTTPSConnection
from urllib.parse import urlencode

from fetch import GROUPS

HOST = "power-api.loe.lviv.ua"
MAX_BYTES = 1024 * 1024
MAX_MATCHES = 12


def request(resource, **filters):
    query = urlencode({"pagination": "false", **filters})
    # Connect directly to the directory and never follow redirects with address data.
    with closing(HTTPSConnection(HOST, timeout=10)) as connection:
        connection.request("GET", f"/api/{resource}?{query}", headers={"Accept": "application/json"})
        with connection.getresponse() as response:
            if response.status != 200:
                raise ValueError("Directory request failed")
            data = response.read(MAX_BYTES + 1)
            if len(data) > MAX_BYTES:
                raise ValueError("Directory response too large")
    payload = json.loads(data)
    rows = payload.get("hydra:member", payload.get("member")) if isinstance(payload, dict) else payload
    if not isinstance(rows, list) or any(not isinstance(row, dict) for row in rows):
        raise ValueError("Unexpected address directory response")
    return rows


def name(value):
    if not isinstance(value, str) or not 0 < len(value) <= 120 or any(not c.isprintable() for c in value):
        return ""
    return value.strip()


def matches(rows, query, include_municipality=False):
    options = {}
    for row in rows:
        identifier = row.get("id")
        label = name(row.get("name"))
        if type(identifier) is not int or not 0 < identifier <= 2147483647 or not label:
            continue
        municipality = row.get("otg")
        detail = name(municipality.get("name")) if include_municipality and isinstance(municipality, dict) else ""
        options[identifier] = {"id": identifier, "name": label,
                               "label": f"{label} · {detail}" if detail else label}
    ordered = sorted(options.values(), key=lambda option: (
        option["name"].casefold() != query.casefold(), option["label"].casefold(), option["id"],
    ))
    return {"options": ordered[:MAX_MATCHES], "limited": len(ordered) > MAX_MATCHES}


def identifier(value):
    if not re.fullmatch(r"[1-9][0-9]{0,9}", value) or int(value) > 2147483647:
        raise ValueError("Invalid address identifier")
    return value


def lookup(step, query, *ids):
    query = name(query)
    if not query:
        raise ValueError("Missing address query")
    if step == "city" and not ids:
        return matches(request("pw_cities", name=query), query, include_municipality=True)
    if step == "street" and len(ids) == 1:
        return matches(request("pw_streets", **{"city.id": identifier(ids[0]), "name": query}), query)
    if step == "building" and len(ids) == 2:
        if len(query) > 32:
            raise ValueError("Invalid building number")
        rows = request("pw_accounts", **{
            "city.id": identifier(ids[0]), "street.id": identifier(ids[1]), "buildingName": query,
        })
        groups = {row.get("chergGpv") for row in rows
                  if name(row.get("buildingName")).casefold() == query.casefold()
                  and isinstance(row.get("chergGpv"), str)}
        return {"options": [group for group in GROUPS if group in groups], "limited": False}
    raise ValueError("Invalid lookup step")


def read_lookup(stream):
    data = stream.read(4097)
    if len(data) > 4096:
        raise ValueError("Lookup input too large")
    args = json.loads(data.decode("utf-8"))
    if not isinstance(args, list) or not 2 <= len(args) <= 4 or not all(isinstance(arg, str) for arg in args):
        raise ValueError("Invalid lookup input")
    return lookup(*args)


if __name__ == "__main__":
    try:
        print(json.dumps(read_lookup(sys.stdin.buffer)))
    except (HTTPException, OSError, TypeError, ValueError, RecursionError):
        raise SystemExit("Could not read the Lvivoblenergo address directory") from None
