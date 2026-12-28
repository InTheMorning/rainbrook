#!/usr/bin/env python3
"""Checks the signature of an App Store IPA (ADR 0059) and its push entitlement (musicindex ADR 0172). It needs codesign and security, so it runs on macOS.

Usage: check-release-signature.py <Rainbrook.ipa> <team ID>

The workflow log is public, so the script does not print the name in the signature.
"""
import plistlib
import re
import subprocess
import sys
import tempfile
from pathlib import Path

BUNDLE_ID = "org.musicindex.rainbrook"
INTERMEDIATE = "Apple Worldwide Developer Relations Certification Authority"


def run(*command):
    return subprocess.run(command, check=True, capture_output=True)


def permits(allowed, value):
    """A profile value permits an equal value. "TEAM.*" permits each value with that start."""
    if isinstance(value, list):
        return isinstance(allowed, list) and all(any(permits(item, one) for item in allowed) for one in value)
    if isinstance(allowed, str) and isinstance(value, str) and allowed.endswith("*"):
        return value.startswith(allowed[:-1])
    return allowed == value


def problems(team, authorities, entitlements, profile):
    if not authorities or not authorities[0].startswith("Apple Distribution: "):
        yield "the signature is not from an Apple Distribution certificate"
    if len(authorities) < 2 or authorities[1] != INTERMEDIATE:
        yield f"the second authority is not {INTERMEDIATE}"
    if entitlements.get("get-task-allow", False):
        yield "get-task-allow is true"
    if entitlements.get("beta-reports-active") is not True:
        yield "beta-reports-active is not true, so TestFlight cannot use the build"
    if entitlements.get("application-identifier") != f"{team}.{BUNDLE_ID}":
        yield f"application-identifier is not the team ID and {BUNDLE_ID}"
    if entitlements.get("aps-environment") != "production":
        yield ("musicindex ADR 0172 R-PUSH-10: aps-environment is not production, so the app cannot register for a push. "
               "Do the section \"The Push Notifications Capability\" of docs/runbooks/app-store/release-signing.md, and "
               "examine the workflow step \"Put the entitlements in the archive\"")
    for key in ("ProvisionedDevices", "ProvisionsAllDevices"):
        if key in profile:
            yield f"the profile has {key}, so it is not an App Store profile"
    allowed = profile.get("Entitlements", {})
    for key, value in entitlements.items():
        if key not in allowed or not permits(allowed[key], value):
            yield f"the profile does not permit the entitlement {key}"


def main():
    if len(sys.argv) != 3:
        raise SystemExit("usage: check-release-signature.py <Rainbrook.ipa> <team ID>")
    ipa, team = sys.argv[1:]
    with tempfile.TemporaryDirectory() as folder:
        run("unzip", "-q", ipa, "-d", folder)
        app = Path(folder, "Payload", "Rainbrook.app")
        try:
            run("codesign", "--verify", "--deep", "--strict", str(app))
            signature = run("codesign", "-dvv", str(app)).stderr.decode()
            entitlements = plistlib.loads(run("codesign", "-d", "--entitlements", "-", "--xml", str(app)).stdout)
            profile = plistlib.loads(run("security", "cms", "-D", "-i", str(app / "embedded.mobileprovision")).stdout)
        except subprocess.CalledProcessError as error:
            raise SystemExit(f"error: ADR 0059: {error.cmd[0]} {error.cmd[1]} failed. The app has no correct signature.")
        info = plistlib.loads((app / "Info.plist").read_bytes())
    found = list(problems(team, re.findall(r"^Authority=(.*)$", signature, re.MULTILINE), entitlements, profile))
    for problem in found:
        print(f"error: ADR 0059: {problem}.", file=sys.stderr)
    if found:
        raise SystemExit(1)
    print(f"The signature is correct. Version {info['CFBundleShortVersionString']}, build {info['CFBundleVersion']}, "
          f"SDK {info.get('DTSDKName')}.")


if __name__ == "__main__":
    main()
