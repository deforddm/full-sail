#!/usr/bin/env python3
"""Opens locked bug reports. Usage: read_reports.py private_key.pem report_file_or_dir ..."""
import base64, os, sys, zlib
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import padding
from cryptography.hazmat.primitives.ciphers import Cipher, algorithms, modes

key = serialization.load_pem_private_key(open(sys.argv[1], "rb").read(), None)


def unlock(body):
    tag, k, iv, data = body.strip().split(":")
    aes = key.decrypt(base64.b64decode(k), padding.PKCS1v15())
    d = Cipher(algorithms.AES(aes), modes.CBC(base64.b64decode(iv))).decryptor()
    raw = d.update(base64.b64decode(data)) + d.finalize()
    raw = raw[:-raw[-1]]
    if tag == "FS2":
        raw = zlib.decompress(raw)
    return raw.decode("utf-8", "replace")


files = []
for p in sys.argv[2:]:
    if os.path.isdir(p):
        files += sorted(os.path.join(p, n) for n in os.listdir(p))
    else:
        files.append(p)
for p in files:
    lines = open(p, encoding="utf-8").read().split("\n")
    body = [l for l in lines if l.startswith("FS")]
    print("=====", os.path.basename(p), "|", lines[0])
    try:
        print(unlock(body[0]))
    except Exception as e:
        print("could not open:", e)
