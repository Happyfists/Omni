#!/usr/bin/env python3
"""The same manifest.json as tools/release.ps1, for anyone not on Windows: python3 tools/make_manifest.py"""
import hashlib, json, os, re, sys
repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
oc = os.path.join(repo, 'omnicore')
version = re.search(r"addon\.version\s*=\s*'([^']+)'", open(os.path.join(oc, 'omnicore.lua'), encoding='latin-1').read()).group(1)
skip = re.compile(r'(^|/)(manifest\.json|report\.txt|updated\.txt|private\.txt|tdebuff\.txt|adeptus\.txt|adeptus_lines\.txt|roe_mine\.txt|jachat\.txt|loot\.txt|loot_seen\.txt|rollorder\.txt|ultimates_.*\.txt|.*\.new|.*\.old|training\.txt)$')
files = {}
for root, _, names in os.walk(oc):
    for n in sorted(names):
        full = os.path.join(root, n)
        rel = os.path.relpath(full, oc).replace(os.sep, '/')
        if skip.search(rel):
            continue
        data = open(full, 'rb').read()
        files[rel] = {'size': len(data), 'sha1': hashlib.sha1(data).hexdigest()}
files = dict(sorted(files.items()))
text = json.dumps({'name': 'omnicore', 'version': version, 'files': files}, indent=2)
for p in (os.path.join(repo, 'manifest.json'), os.path.join(oc, 'manifest.json')):
    open(p, 'w').write(text)
print(f'manifest.json: Omni Core {version}, {len(files)} files')
