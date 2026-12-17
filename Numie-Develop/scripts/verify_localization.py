#!/usr/bin/env python3
"""Validate interface catalogs, format arguments and untranslated data boundaries."""
import collections
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / 'Numie-App/Numie'
ENTRY = re.compile(r'("(?:\\.|[^"\\])*")\s*=\s*("(?:\\.|[^"\\])*")\s*;')
FORMAT = re.compile(r'%(?:\d+\$)?[-+ #0]*\d*(?:\.\d+)?(?:hh|ll|h|l|z|t|j)?[@diuoxXfFeEgGaAcCsSp]')


def catalog(language):
    rows = [(json.loads(a), json.loads(b)) for a, b in ENTRY.findall(
        (APP / f'{language}.lproj/Localizable.strings').read_text())]
    assert len(rows) == len(dict(rows)), f'{language}: duplicate keys'
    return dict(rows)


def main():
    tables = {language: catalog(language) for language in ('en', 'es', 'zh-Hans')}
    for language, table in tables.items():
        assert table.keys() == tables['en'].keys(), f'{language}: missing keys'
        for key, value in table.items():
            assert value.strip(), (language, key, 'empty translation')
            assert collections.Counter(FORMAT.findall(key)) == collections.Counter(FORMAT.findall(value)), (language, key, 'format argument mismatch')
    used = set()
    for path in APP.rglob('*.m'):
        source = path.read_text()
        used.update(json.loads(value) for value in re.findall(r'NML\(\s*@("(?:\\.|[^"\\])*")\s*\)', source))
    assert used <= tables['en'].keys(), 'Missing translations: ' + repr(used - tables['en'].keys())
    # User content must not be fed through the interface translator.
    for path in APP.rglob('*.m'):
        source = path.read_text()
        assert not re.search(r'NML\(\s*(?:NMString\([^\n]*(?:name|bio|body|text|description)|(?:person|event|group|profile)\.(?:name|title|bio|eventDescription))', source), path
    assert 'return @"es";' in (APP / 'Core/Localization/NMLocalization.m').read_text()
    for parser in ('Features/Auth/NMAuthViewModel.m', 'Models/NMProfileOptions.m'):
        assert 'NML(' not in (APP / parser).read_text(), parser
    for language in tables:
        if language == 'en':
            continue
        for document in ('privacy-policy', 'terms-of-service'):
            assert (APP / f'NativeResources/Legal/{document}.{language}.txt').is_file()
    print(f'PASS: {len(tables["en"])} interface keys in three languages; Spanish default; format arguments and content boundaries checked')


if __name__ == '__main__':
    main()
