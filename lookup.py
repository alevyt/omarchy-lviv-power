"""Look up an hourly outage group in Lvivoblenergo's public address directory."""

import json
import re
import subprocess
import sys

from fetch import GROUPS

API = "https://power-api.loe.lviv.ua/api"
MAX_BYTES = 1024 * 1024
MAX_MATCHES = 12


def request(resource, **filters):
    command = [
        "curl", "-q", "--fail", "--silent", "--proto", "=https", "--max-time", "10",
        "--max-filesize", str(MAX_BYTES), "--header", "Accept: application/json",
        "--get", "--data", "pagination=false",
    ]
    for key, value in filters.items():
        command.extend(("--data-urlencode", f"{key}={value}"))
    payload = json.loads(subprocess.run(
        [*command, f"{API}/{resource}"], check=True, capture_output=True, timeout=12,
    ).stdout)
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


if __name__ == "__main__":
    try:
        print(json.dumps(lookup(*sys.argv[1:])))
    except (subprocess.SubprocessError, OSError, TypeError, ValueError):
        raise SystemExit("Could not read the Lvivoblenergo address directory")
