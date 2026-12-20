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
    assert meta["resolution"] == "(1920, 1080)"
    assert meta["vsync"] == int(name.startswith("default"))
    paired = "_on_" in name or "_off_" in name
    if "_b_" in name or "_c_" in name or paired:
        extreme = "_c_" in name or paired
        goal = 240 if extreme else 80
        assert meta["enemies"] == (60 if extreme else 24)
        assert abs(meta["casts"] - (400 if extreme else 120)) <= 1, (name, meta["casts"])
        assert meta["low"] >= goal-15 and goal <= meta["peak_beads"] <= goal+30
        assert meta["hits"] > 0
        if "festivals" in meta:
            # Queued half-second echoes are intentional. Check deadlines separately.
            assert 0 <= meta["pending"] <= meta["queue_peak"]
            assert meta["overdue"] == meta["denied"] == 0
            assert meta["oldest"] == (30 if extreme else 0)
            assert bool(meta["festivals"]) == (extreme and "_off_" not in name)
            assert meta["queue_peak"] <= (36 if extreme else 0)
        else:
            assert meta["pending"] <= 6
        if extreme:
            assert min(meta[k] for k in ("echoes", "splits", "blasts")) > 0
        else:
            assert not any(meta[k] for k in ("echoes", "splits", "blasts"))
    elif "_fire_" in name:
        assert not meta["hits"]
        assert 119 <= meta["casts"] <= 121 and 1 <= meta["peak_beads"] <= 3
    else:
        assert not meta["casts"] and not meta["peak_beads"] and not meta["hits"]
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
    parser.add_argument("--stress", action="store_true")
    parser.add_argument("--paired", action="store_true")
    args = parser.parse_args()
    modes = ["free_b","free_c","default_b","default_c"] if args.stress else [
        "free_idle", "free_fire", "default_idle", "default_fire"]
    if args.paired:
        modes = ["free_off","free_on","default_off","default_on"]
    rounds = []
    for i in range(3):
        for mode in modes:
            row = read_round(args.directory, f"{mode}_{i+1}")
            # Skip round boundaries, including load time and warm-up.
            if args.process_csv:
                start = 70 * len(rounds)
                row.update(process_data(args.process_csv, start+15, start+67, args.threads))
            rounds.append(row)
            print(row["name"], row["fps"], row["p95"], row["p99"], row["over_33"])
    print("Samples:", sum(row["samples"] for row in rounds))
    failures = []
    for mode in modes:
        results = [row for row in rounds if row["name"].startswith(mode + "_")]
        p95 = max(row["p95"] for row in results)
        p99 = max(row["p99"] for row in results)
        longest = max(row["max"] for row in results)
        over = sum(row["over_33"] for row in results)
        print(f"{mode}: worst P95={p95} P99={p99} longest={longest} ms, over 33.33 ms={over}")
        if args.stress or args.paired:
            limits = (20, 33.33) if mode.endswith("_c") or args.paired else (16.67, 25)
            if p95 > limits[0] or p99 > limits[1]:
                failures.append(f"{mode}: expected P95 <= {limits[0]} and P99 <= {limits[1]} ms")
    if args.output:
        with args.output.open("w", encoding="utf8", newline="") as target:
            writer = csv.DictWriter(target, fieldnames=rounds[0], lineterminator="\n")
            writer.writeheader()
            writer.writerows(rounds)
    if failures:
        raise SystemExit("\n".join(failures))


if __name__ == "__main__":
    main()
