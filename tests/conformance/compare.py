#!/usr/bin/env python3
"""
Compares a conformance run with AIR's reference, scenario by scenario.

Both sides are normalised first: the server's host becomes HOST, and each line is filed under its
scenario, client lines and server lines apart. A server's `eof` line says when a connection ended,
which in the runs is often at the very end, when the client exits: those are compared as a count.

Scenarios where air-compat differs from AIR on purpose are listed in divergences.txt with the
reason; they are reported, not failed.

Usage: compare.py <reference prefix> <run prefix>  (reads <prefix>.client.log and <prefix>.server.log)
"""
import collections, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))


def normalise(line):
    line = re.sub(r"\b(?:\d{1,3}\.){3}\d{1,3}\b", "HOST", line)
    return line.strip()


def load(prefix):
    scenarios = collections.OrderedDict()
    for suffix in ("client", "server"):
        path = "%s.%s.log" % (prefix, suffix)
        for raw in open(path, encoding="utf-8", errors="replace"):
            line = normalise(raw)
            if not (line.startswith("CLI|") or line.startswith("SRV|")):
                continue
            side, name, text = line.split("|", 2)
            if name == "RUN":
                continue
            entry = scenarios.setdefault(name, {"CLI": [], "SRV": [], "eof": 0})
            if side == "SRV" and (text == "eof" or text.startswith("connect tls=") or text.startswith("headers ")):
                if text == "eof":
                    entry["eof"] += 1
                else:
                    entry["SRV"].append(text)
                continue
            entry[side].append(text)
    return scenarios


def divergences():
    found = {}
    path = os.path.join(HERE, "divergences.txt")
    if os.path.exists(path):
        for line in open(path, encoding="utf-8"):
            line = line.strip()
            if line and not line.startswith("#"):
                name, _, reason = line.partition(" ")
                found[name] = reason.strip()
    return found


def main():
    reference, run = load(sys.argv[1]), load(sys.argv[2])
    expected = divergences()
    failed = 0
    for name in reference:
        ref, got = reference[name], run.get(name)
        if got is None:
            print("MISSING  %s" % name)
            failed += 1
            continue
        same = ref["CLI"] == got["CLI"] and ref["SRV"] == got["SRV"] and ref["eof"] == got["eof"]
        if same:
            print("same     %s" % name)
            continue
        if name in expected:
            print("expected %s: %s" % (name, expected[name]))
        else:
            print("DIFFERS  %s" % name)
            failed += 1
        for side in ("CLI", "SRV"):
            for line in ref[side]:
                if line not in got[side]:
                    print("   AIR  %s %s" % (side, line))
            for line in got[side]:
                if line not in ref[side]:
                    print("   ours %s %s" % (side, line))
        if ref["eof"] != got["eof"]:
            print("   eof  AIR %d, ours %d" % (ref["eof"], got["eof"]))
    for name in run:
        if name not in reference:
            print("extra    %s" % name)
    print("%d scenario(s) differ without a listed reason" % failed)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
