"""Recompute all benchmark percentiles from Godot's packed microsecond data."""
import argparse
from array import array
import csv
import json
from math import ceil
from pathlib import Path
import sys


def read_round(directory, name):
    meta = json.loads((directory / (name + ".json")).read_text(encoding="utf8"))
    raw = array("i")
    raw.frombytes((directory / (name + ".bin")).read_bytes())
    assert raw.itemsize == 4
    if sys.byteorder != "little":
        raw.byteswap()
    assert len(raw) == meta["samples"] and meta["name"] == name
    assert 60_000_000 <= sum(raw) == meta["elapsed_us"] < 61_000_000
    assert meta["resolution"] == "(1920, 1080)" and not meta["hits"]
    assert meta["vsync"] == int(name.startswith("default"))
    if "_fire_" in name:
        assert 119 <= meta["casts"] <= 121 and 1 <= meta["peak_beads"] <= 3
    else:
        assert not meta["casts"] and not meta["peak_beads"]
    ordered = sorted(raw)
    for p in [50, 95, 99]:
        expect = ordered[ceil(len(raw)*p/100)-1] / 1000
        assert expect == meta["p" + str(p)], (name, p, expect)
    assert ordered[-1] / 1000 == meta["max"]
    assert sum(dt > 33330 for dt in raw) == meta["over_33"]
    assert abs(len(raw)*1e6/sum(raw) - meta["fps"]) < 0.006
    return meta


def process_data(path, begin, end, logical_processors):
    with path.open(encoding="utf-8-sig") as stream:
        rows = [r for r in csv.DictReader(stream) if begin <= float(r["sec"]) <= end]
    assert len(rows) >= 45
    secs = float(rows[-1]["sec"]) - float(rows[0]["sec"])
    cpu = (float(rows[-1]["cpu_ms"]) - float(rows[0]["cpu_ms"])) / 1000
    return {"cpu_pct": round(100 * cpu / secs / logical_processors, 2),
            "rss_mib": round(max(int(r["working_set"]) for r in rows) / 2**20, 2),
            "private_mib": round(max(int(r["private_bytes"]) for r in rows) / 2**20, 2)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--process-csv", type=Path)
    parser.add_argument("--threads", type=int, default=12)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    rounds = []
    for i in range(3):
        for mode in ["free_idle", "free_fire", "default_idle", "default_fire"]:
            row = read_round(args.directory, f"{mode}_{i+1}")
            # Skip round boundaries, including load time and warm-up.
            if args.process_csv:
                start = 70 * len(rounds)
                row.update(process_data(args.process_csv, start+15, start+67, args.threads))
            rounds.append(row)
            print(row["name"], row["fps"], row["p95"], row["p99"], row["over_33"])
    print("Samples:", sum(row["samples"] for row in rounds))
    if args.output:
        with args.output.open("w", encoding="utf8", newline="") as target:
            writer = csv.DictWriter(target, fieldnames=rounds[0], lineterminator="\n")
            writer.writeheader()
            writer.writerows(rounds)


if __name__ == "__main__":
    main()
