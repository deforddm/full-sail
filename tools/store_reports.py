#!/usr/bin/env python3
"""Used by the report collector: saves each locked report from the relay as one file.
Usage: store_reports.py messages.jsonl out_dir"""
import json, os, re, sys, time

src, out = sys.argv[1], sys.argv[2]
os.makedirs(os.path.join(out, "reports"), exist_ok=True)
added = 0
for line in open(src, encoding="utf-8", errors="replace"):
    line = line.strip()
    if not line:
        continue
    try:
        m = json.loads(line)
    except ValueError:
        continue
    if m.get("event") != "message":
        continue
    body = str(m.get("message", ""))
    ident = re.sub(r"[^A-Za-z0-9]", "", str(m.get("id", "")))[:24]
    # only the game's locked reports, of sane size
    if not ident or not re.fullmatch(r"FS[12]:[A-Za-z0-9+/=]{300,400}:[A-Za-z0-9+/=]{20,28}:[A-Za-z0-9+/=]{20,4000}", body):
        continue
    when = time.strftime("%Y-%m-%d_%H-%M-%S", time.gmtime(int(m.get("time", 0))))
    path = os.path.join(out, "reports", when + "_" + ident + ".txt")
    if os.path.exists(path) or added >= 40:
        continue
    title = re.sub(r"[^A-Za-z0-9 .]", "", str(m.get("title", "")))[:60]
    with open(path, "w", encoding="utf-8") as f:
        f.write(title + "\n" + body + "\n")
    added += 1
print("stored", added)
