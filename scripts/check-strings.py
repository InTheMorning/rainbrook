#!/usr/bin/env python3
"""Examines the String Catalogs against the source. musicindex ADR 0162 R-LANG-2, R-LANG-3, R-LANG-4 and R-LANG-8.

Usage: scripts/check-strings.py [--update]
--update adds each absent key to Rainbrook/Localizable.xcstrings and removes each key that no source uses.
It does not write a translation and it does not write a plural form, except for `fr-CA`.

iOS shows the key when `fr-CA` has no text. It does not read `fr` (simulator test, iOS 27.2, 2026-12-24).
Each catalog thus has a complete `fr-CA`. --update makes it from `fr` and from the texts of Configuration/fr-CA.json,
which has only the texts that differ. A person does not edit `fr-CA` in a catalog.

An app text is one of these:
- A literal in a SwiftUI or App Intents call, for example `Text("Save")`. SwiftUI reads the catalog.
- A literal in `appText("Save")`, for each place that needs a `String`.
"""
import json
import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "Rainbrook/Localizable.xcstrings"
INFO_CATALOG = ROOT / "Rainbrook/InfoPlist.xcstrings"
SHORTCUTS_CATALOG = ROOT / "Rainbrook/AppShortcuts.xcstrings"
DIFFERENCES = {"fr-CA": ("fr", ROOT / "Configuration/fr-CA.json")}
# iOS reads these keys for push notifications (musicindex ADR 0172 R-PUSH-10 item 10).
PUSH_TEXTS = {
    "push.live.title": "%@ is live",
    "push.live.body": "%@",
    "push.live.body.untitled": "Live now",
    "push.code.body": "Open Rainbrook to finish the notification setup.",
}
SWIFTUI_CALLS = {
    "Text", "Button", "Label", "Toggle", "TextField", "SecureField", "Section", "LabeledContent", "Picker",
    "NavigationLink", "Menu", "Link", "ShareLink", "ContentUnavailableView", "Stepper", "ProgressView",
    "navigationTitle", "accessibilityLabel", "accessibilityValue", "accessibilityHint", "accessibilityAction",
    "confirmationDialog", "alert", "help", "IntentDescription",
}
# A person does not see these texts, or they are the text of the diagnostics report (R-LANG-7).
LOG_CALLS = {"notice", "error", "info", "debug", "fault", "warning", "logPosition", "record", "NSLog", "Logger"}
LOG_LINE = "// Log text"
SENTENCE = re.compile(r"[A-Z][a-z]+,? [\w\0]+")
COUNT = re.compile(r"%(?:\d+\$)?lld")
PLACE = re.compile(r"%(?:\d+\$)?(?:lld|@)|\$\{applicationName\}")


class Scan:
    """Reads the app texts of one Swift file."""

    def __init__(self, path, source):
        self.path, self.source = path, source
        self.keys, self.errors, self.phrases = [], [], []
        self.code(0, None)

    def error(self, position, text):
        line = self.source.count("\n", 0, position) + 1
        self.errors.append(f"{self.path.relative_to(ROOT)}:{line} {text}")

    def code(self, i, stop):
        """Reads code to the parenthesis that closes it. Each open call has its name and its argument start."""
        s, calls = self.source, [["", i]]
        while i < len(s):
            c = s[i]
            if s.startswith("//", i):
                end = s.find("\n", i)
                i = len(s) if end < 0 else end
            elif s.startswith("/*", i):
                i = s.index("*/", i) + 2
            elif c == '"' or (c == "#" and re.match(r'#+"', s[i:i + 5])):
                i = self.literal(i, calls[-1])
            elif c in "([{":
                name = re.search(r"(\w+)$", s[max(0, i - 60):i]) if c == "(" else None
                calls.append([name.group(1) if name else "", i + 1])
                i += 1
            elif c in ")]}":
                calls.pop()
                if not calls:
                    return i
                i += 1
            else:
                if c == ",":
                    calls[-1][1] = i + 1
                i += 1
        return i

    def literal(self, start, call):
        s, i = self.source, start
        hashes = re.match(r"#*", s[i:]).group()
        i += len(hashes)
        quote = '"""' if s.startswith('"""', i) else '"'
        i += len(quote)
        end, escape = quote + hashes, "\\" + hashes
        text, values = "", 0
        while not s.startswith(end, i):
            if s.startswith(escape, i):
                i += len(escape)
                if s[i] == "(":
                    inner = i + 1
                    i = self.code(inner, ")") + 1
                    name = s[inner:i - 1]
                    text += "${applicationName}" if name == ".applicationName" else "\0"
                    values += name != ".applicationName"
                else:
                    text += {"n": "\n", "t": "\t"}.get(s[i], s[i])
                    i += 1
            else:
                text += s[i]
                i += 1
        i += len(end)
        self.classify(start, i, call, text, values)
        return i

    def classify(self, start, end, call, text, values):
        s, (name, argument) = self.source, call
        before = s[argument:start].strip()
        declared = re.search(r":\s*LocalizedString(Resource|Key)\s*=\s*$", s[max(0, start - 80):start])
        if name == "appText":
            if before:
                return
            if values:
                self.error(start, "gives appText a text with \\(…). Write %@ in the text and give the value after it.")
            context = re.match(r'\s*,\s*context:\s*"([^"]+)"', s[end:])
            self.keys.append((start, f"{text}#{context.group(1)}" if context else text))
        elif "${applicationName}" in text:
            self.phrases.append((start, text))
        elif name in SWIFTUI_CALLS and before.endswith("??") and re.search(r"[A-Za-z]{2}", text):
            self.error(start, "gives a text that SwiftUI does not translate. Use appText.")
        elif declared or (name in SWIFTUI_CALLS and not re.match(r"\w+\s*:", before)) \
                or (name == "AppShortcut" and before.startswith("shortTitle:")):
            if not re.search(r"[^\W\d_]", text.replace("\0", "")):
                return
            if values:
                self.error(start, "has a value in a SwiftUI text. Use appText with %@ (R-LANG-4).")
            elif re.match(r"\s*\+", s[end:]) or re.search(r"\+\s*$", s[argument:start]):
                self.error(start, "joins the parts of a text. Use one appText message (R-LANG-4).")
            else:
                self.keys.append((start, text))
        elif name in SWIFTUI_CALLS and re.match(r"value\s*:", before) and re.search(r"[A-Za-z]{2}", text):
            self.error(start, "gives a text that SwiftUI does not translate. Use appText.")
        elif SENTENCE.match(text) and name not in LOG_CALLS and LOG_LINE not in s[start:].split("\n", 1)[0] and not re.match(r"verbatim\s*:", before):
            self.error(start, "has a sentence that no catalog has. Use appText. If a person does not see the text, "
                              f"end the line with `{LOG_LINE}`.")


def load(path):
    return json.loads(path.read_text()) if path.exists() else {"sourceLanguage": "en", "strings": {}, "version": "1.0"}


def forms(entry, language):
    """The texts of a language: one text, or each plural form."""
    unit = entry.get("localizations", {}).get(language, {})
    if "stringUnit" in unit:
        return {"": unit["stringUnit"]["value"]}
    plural = unit.get("variations", {}).get("plural", {})
    return {form: value["stringUnit"]["value"] for form, value in plural.items()}


def places(text):
    """The kind of each value, by its position."""
    found, following = {}, 0
    for place in PLACE.findall(text):
        if place[0] == "$":
            found[place] = place
            continue
        position = re.match(r"%(\d+)\$", place)
        following += position is None
        found[int(position.group(1)) if position else following] = place[-1]
    return found


def derive(catalog, base, texts):
    """The localizations of a language that has only its differences from `base`."""
    made = {}
    for key, entry in catalog["strings"].items():
        unit = entry.get("localizations", {}).get(base)
        text = texts.get(key)
        if text is None or unit is None:
            made[key] = unit
        elif isinstance(text, str):
            made[key] = {"stringUnit": {"state": "translated", "value": text}}
        else:
            plural = {form: {"stringUnit": {"state": "translated", "value": value}} for form, value in text.items()}
            made[key] = {"variations": {"plural": plural}}
    return made


def differences(catalogs, update, errors):
    """musicindex ADR 0162: `fr-CA` is `fr` plus the texts of its differences file."""
    for language, (base, path) in DIFFERENCES.items():
        texts, name = json.loads(path.read_text()), path.relative_to(ROOT)
        for file, catalog in catalogs.items():
            own = texts.get(file.name, {})
            for key, text in own.items():
                unit = catalog["strings"].get(key)
                if unit is None:
                    errors.append(f"ADR 0162 R-LANG-8: {name} has `{key}`, and {file.name} does not. Remove the text.")
                elif text == forms(unit, base).get("", forms(unit, base)):
                    errors.append(f"ADR 0162: `{key}` in {name} is equal to the `{base}` text. Remove the text.")
            for key, unit in derive(catalog, base, own).items():
                places_of = catalog["strings"][key].setdefault("localizations", {})
                if update and unit is not None:
                    places_of[language] = unit
                elif places_of.get(language) != unit:
                    errors.append(f"ADR 0162 R-LANG-8: `{language}` of `{key}` in {file.name} is not `{base}` plus {name}. "
                                  "Run scripts/check-strings.py --update.")


def check_languages(path, catalog, known, errors):
    """R-LANG-8: each language that Rainbrook.xcodeproj declares must have each text."""
    entries = catalog["strings"]
    languages = {name for entry in entries.values() for name in entry.get("localizations", {})} - {"en"}
    languages |= known - {"en", "Base"}
    name = path.relative_to(ROOT)
    for language in sorted(languages):
        if language not in known:
            errors.append(f"ADR 0162 R-LANG-3: {name} has `{language}`, and Rainbrook.xcodeproj does not declare it. "
                          "Add the language to knownRegions.")
    for key, entry in sorted(entries.items()):
        english = next(iter(forms(entry, "en").values()), key)
        if COUNT.search(key) and set(forms(entry, "en")) != {"one", "other"}:
            errors.append(f"ADR 0162 R-LANG-4: `{key}` has a count and needs the English forms `one` and `other` "
                          f"in {name}.")
        for language in sorted(languages):
            texts = forms(entry, language)
            if not all(texts.values()) or not texts:
                errors.append(f"ADR 0162 R-LANG-8: `{language}` has no text for `{key}`. Add the text to {name}.")
            elif COUNT.search(key) and not {"one", "other"} <= set(texts):
                errors.append(f"ADR 0162 R-LANG-4: `{language}` needs the forms `one` and `other` for `{key}` in {name}.")
        for language in sorted(languages | {"en"}):
            for text in forms(entry, language).values():
                if places(text) != places(english):
                    errors.append(f"ADR 0162 R-LANG-4: the values of `{key}` in `{language}` are not the values of the "
                                  f"English text. Use the same places in {name}.")
    return languages


def main():
    update = "--update" in sys.argv[1:]
    errors, used, phrases = [], {}, {}
    for path in sorted((ROOT / "Rainbrook").rglob("*.swift")):
        if path.name.startswith("UITest"):
            continue
        scan = Scan(path, path.read_text())
        errors += [f"ADR 0162: {error}" for error in scan.errors]
        for target, found in ((used, scan.keys), (phrases, scan.phrases)):
            for position, key in found:
                line = scan.source.count("\n", 0, position) + 1
                target.setdefault(key, f"{path.relative_to(ROOT)}:{line}")

    used.update(dict.fromkeys(PUSH_TEXTS, "musicindex ADR 0172 R-PUSH-10 item 10"))
    catalog, info, shortcuts = load(CATALOG), load(INFO_CATALOG), load(SHORTCUTS_CATALOG)
    if update:
        for key in [key for key in catalog["strings"] if key not in used]:
            del catalog["strings"][key]
        for key in used:
            entry = catalog["strings"].setdefault(key, {})
            if "#" in key and not entry:
                text = {"state": "translated", "value": key.rsplit("#", 1)[0]}
                entry["localizations"] = {"en": {"stringUnit": text}}
        for key, text in PUSH_TEXTS.items():
            unit = catalog["strings"][key].setdefault("localizations", {})
            unit["en"] = {"stringUnit": {"state": "translated", "value": text}}
        catalog["strings"] = dict(sorted(catalog["strings"].items()))
    catalogs = {CATALOG: catalog, INFO_CATALOG: info, SHORTCUTS_CATALOG: shortcuts}
    differences(catalogs, update, errors)
    if update:
        for path, target in catalogs.items():
            path.write_text(json.dumps(target, ensure_ascii=False, indent=2) + "\n")

    for name, keys, target in ((CATALOG.name, used, catalog), (SHORTCUTS_CATALOG.name, phrases, shortcuts)):
        for key in sorted(set(keys) - set(target["strings"])):
            errors.append(f"ADR 0162 R-LANG-8: {keys[key]} uses `{key}`, and Rainbrook/{name} does not have it. "
                          "For Localizable.xcstrings, run scripts/check-strings.py --update.")
        for key in sorted(set(target["strings"]) - set(keys)):
            errors.append(f"ADR 0162 R-LANG-8: no source uses `{key}` of Rainbrook/{name}. Remove the key.")

    for key, text in PUSH_TEXTS.items():
        entry = catalog["strings"].get(key)
        if entry is not None and forms(entry, "en") != {"": text}:
            errors.append(f"ADR 0172 R-PUSH-10: `{key}` has a different English text. "
                          "Run scripts/check-strings.py --update.")

    for plist in ("Rainbrook/Info.plist", "Configuration/xtool-info.plist"):
        values = plistlib.loads((ROOT / plist).read_bytes())
        usage = {k: v for k, v in values.items() if k.endswith("UsageDescription")}
        english = {k: forms(e, "en").get("") for k, e in info["strings"].items()}
        if usage != english:
            errors.append(f"ADR 0162 R-LANG-8: the usage texts of {plist} are not the English texts of "
                          "Rainbrook/InfoPlist.xcstrings. Make the keys and the texts equal.")

    project = (ROOT / "Rainbrook.xcodeproj/project.pbxproj").read_text()
    known = set(re.findall(r"[\w-]+", re.search(r"knownRegions = \((.*?)\)", project, re.S).group(1)))
    for path, target in catalogs.items():
        check_languages(path, target, known, errors)

    for error in errors:
        print(error, file=sys.stderr)
    print(f"{len(used)} texts, {len(errors)} errors")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
