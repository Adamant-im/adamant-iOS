#!/usr/bin/env python3
"""Checks that every language has the same strings and format specifiers as English,
and that its plural forms are translated.

Usage: python3 scripts/check_localizations.py
"""

import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TABLES = [
    ("CommonKit/Sources/CommonKit/Assets/Localization", "Localizable.strings"),
    ("CommonKit/Sources/CommonKit/Assets/Localization", "Localizable.stringsdict"),
    ("NotificationsShared/Localization", "Localizable.strings"),
    ("NotificationsShared/Localization", "Localizable.stringsdict"),
    ("Adamant", "InfoPlist.strings"),
]
ENTRY = re.compile(r'^\s*"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;', re.MULTILINE)
COMMENT = re.compile(r"/\*.*?\*/", re.DOTALL)
SPECIFIER = re.compile(r"%(?:\d+\$)?(?:@|lld|ld|d)")
PLURAL_FORMS = {
    "ar": {"zero", "one", "two", "few", "many", "other"},
    "ru": {"one", "few", "many", "other"},
    "ja": {"other"},
    "zh": {"other"},
}


def read(path, errors):
    if path.suffix == ".stringsdict":
        return plistlib.loads(path.read_bytes())

    strings = {}
    for key, value in ENTRY.findall(COMMENT.sub("", path.read_text(encoding="utf-8"))):
        if key in strings:
            errors.append(f"{path.relative_to(ROOT)}: duplicated key {key}")
        strings[key] = value
    return strings


def check_plural(name, language, key, source, entry, errors):
    for variable, rule in entry.items():
        if variable == "NSStringLocalizedFormatKey":
            continue
        for form in PLURAL_FORMS.get(language, {"one", "other"}) - rule.keys():
            errors.append(f"{name}: {key} has no plural form '{form}'")
        english = source.get(variable, {})
        for form, text in rule.items():
            if language != "en" and not form.startswith("NSString") and text == english.get(form):
                errors.append(f"{name}: plural form '{form}' of {key} is not translated")


def main():
    errors = []

    for folder, file_name in TABLES:
        source = read(ROOT / folder / "en.lproj" / file_name, errors)

        for path in sorted((ROOT / folder).glob(f"*.lproj/{file_name}")):
            name = path.relative_to(ROOT)
            strings = read(path, errors)
            errors += [f"{name}: missing key {key}" for key in source.keys() - strings.keys()]
            errors += [f"{name}: unknown key {key}" for key in strings.keys() - source.keys()]

            for key in source.keys() & strings.keys():
                if path.suffix == ".stringsdict":
                    check_plural(name, path.parent.stem, key, source[key], strings[key], errors)
                elif sorted(SPECIFIER.findall(source[key])) != sorted(SPECIFIER.findall(strings[key])):
                    errors.append(f"{name}: different format specifiers in {key}")

    languages = {
        (folder, file_name): {path.parent.stem for path in (ROOT / folder).glob(f"*.lproj/{file_name}")}
        for folder, file_name in TABLES
    }
    expected = set().union(*languages.values())
    for (folder, file_name), available in languages.items():
        errors += [f"{folder}: no {language}.lproj/{file_name}" for language in expected - available]

    print("\n".join(sorted(errors)) or f"Localizations are complete: {', '.join(sorted(expected))}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
