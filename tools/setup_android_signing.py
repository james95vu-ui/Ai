#!/usr/bin/env python3
"""One-time signing setup. Run locally, never in CI or from an untrusted machine.
Requires Python 3, Java keytool, GitHub CLI authenticated as the repository owner.
Never prints the signing password or private key.
"""
import base64
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import sys

REPO = "james95vu-ui/Ai"
ALIAS = "vozrozhdenie"
NAMES = {"ANDROID_SIGNING_KEY_B64", "ANDROID_SIGNING_PASSWORD", "ANDROID_SIGNING_CERT_SHA256"}

def run(args, **kw):
    return subprocess.run(args, check=True, **kw)

def main():
    for tool in ("gh", "keytool"):
        if not shutil.which(tool):
            raise SystemExit(f"Install {tool} first.")
    run(["gh", "auth", "status"])
    listed = run(["gh", "secret", "list", "--repo", REPO, "--json", "name"], capture_output=True, text=True)
    existing = {v["name"] for v in json.loads(listed.stdout)} & NAMES
    if existing:
        raise SystemExit("Signing secrets already exist (or setup was partial). Do not overwrite them with a new key. Use the original private backup.")
    dest = Path.home() / "Vozrozhdenie-private-signing"
    dest.mkdir(mode=0o700, exist_ok=True)
    key = dest / "vozrozhdenie-release.p12"
    pwfile = dest / "password.txt"
    if key.exists() or pwfile.exists():
        raise SystemExit(f"Existing key material at {dest}; do not overwrite. Use your existing backup.")
    password = secrets.token_urlsafe(36)
    env = dict(os.environ, VOZ_KEY_PASSWORD=password)
    fd = os.open(pwfile, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(password)
    run(["keytool", "-genkeypair", "-keystore", str(key), "-storetype", "PKCS12",
         "-alias", ALIAS, "-keyalg", "RSA", "-keysize", "3072", "-validity", "10000",
         "-dname", "CN=Vozrozhdenie ChR, O=Vozrozhdenie",
         "-storepass:env", "VOZ_KEY_PASSWORD", "-keypass:env", "VOZ_KEY_PASSWORD"], env=env)
    if os.name != "nt":
        key.chmod(0o600)
    cert = run(["keytool", "-exportcert", "-keystore", str(key), "-alias", ALIAS,
                "-storepass:env", "VOZ_KEY_PASSWORD"], env=env, capture_output=True).stdout
    fingerprint = hashlib.sha256(cert).hexdigest()
    values = {
        "ANDROID_SIGNING_KEY_B64": base64.b64encode(key.read_bytes()),
        "ANDROID_SIGNING_PASSWORD": password.encode(),
        "ANDROID_SIGNING_CERT_SHA256": fingerprint.encode(),
    }
    for name,value in values.items():
        run(["gh", "secret", "set", name, "--repo", REPO], input=value)
    print("Signing configured. Back up the private key and password securely:", dest)
    print("Public certificate SHA-256:", fingerprint)
    print("Do not commit, email, or post these private files. Never create a replacement key for the same app.")

if __name__ == "__main__":
    main()
