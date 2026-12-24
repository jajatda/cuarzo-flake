#!/usr/bin/env python3
"""Update prebuilt-arch.json from Cuarzo's OBS Arch repository metadata."""
import io
import json
import tarfile
import urllib.request
from pathlib import Path

BASE_URL = "https://download.opensuse.org/repositories/home:/cuarzo/Arch/x86_64"


def main() -> None:
    data = urllib.request.urlopen(f"{BASE_URL}/home_cuarzo_Arch.db").read()
    pkgs = {}
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tf:
        for member in tf.getmembers():
            if not member.name.endswith("/desc"):
                continue
            text = tf.extractfile(member).read().decode("utf-8")
            fields: dict[str, list[str]] = {}
            cur = None
            for line in text.splitlines():
                if line.startswith("%") and line.endswith("%"):
                    cur = line[1:-1]
                    fields[cur] = []
                elif cur and line.strip():
                    fields[cur].append(line.strip())
            name = fields["NAME"][0]
            if name.endswith("-debug"):
                continue
            pkgs[name] = {
                "filename": fields["FILENAME"][0],
                "version": fields["VERSION"][0],
                "sha256": fields["SHA256SUM"][0],
            }

    out = {"baseUrl": BASE_URL, "packages": dict(sorted(pkgs.items()))}
    out_path = Path(__file__).parent / "prebuilt-arch.json"
    out_path.write_text(json.dumps(out, indent=2) + "\n", encoding="utf-8")
    print(f"Updated {out_path} with {len(pkgs)} packages.")


if __name__ == "__main__":
    main()
