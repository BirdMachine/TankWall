#!/usr/bin/env python3
"""Remove project resources from an existing same-engine private APK template.

This reuses an unchanged, previously source-built Android host/plugin while
Godot exports the current project. It does not copy the previous game's data.
The normal release/CI build continues to compile the host/plugin from source.
"""
import argparse, hashlib, zipfile
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('input', type=Path)
parser.add_argument('output', type=Path)
parser.add_argument('--strip-library', action='append', default=[], help='Project extension library basename to re-export, repeatable')
parser.add_argument('--strip-asset', action='append', default=[], help='Project asset path below assets/ to re-export, repeatable')
parser.add_argument('--stock-template', type=Path, help='Matching official Godot Android APK; repairs a missing C++ runtime only if the engine bytes match')
args = parser.parse_args()
assert args.input.resolve() != args.output.resolve()
engine = 'lib/arm64-v8a/libgodot_android.so'
runtime = 'lib/arm64-v8a/libc++_shared.so'
with zipfile.ZipFile(args.input) as source:
    assert engine in source.namelist()
    if 'libc++_shared.so' in args.strip_library:
        parser.error('The C++ runtime is required by the native host, not a project extension.')
    repair = None
    if runtime not in source.namelist():
        if not args.stock_template:
            parser.error('Native shell is missing libc++_shared.so; supply --stock-template with matching Godot engine.')
        with zipfile.ZipFile(args.stock_template) as stock:
            if engine not in stock.namelist() or runtime not in stock.namelist():
                parser.error('Stock template does not contain the ARM64 engine and runtime.')
            if hashlib.sha256(stock.read(engine)).digest() != hashlib.sha256(source.read(engine)).digest():
                parser.error('Stock engine bytes differ; refusing to mix native runtimes.')
            repair = (stock.getinfo(runtime), stock.read(runtime))
with zipfile.ZipFile(args.input) as source, zipfile.ZipFile(args.output, 'w') as target:
    for item in source.infolist():
        if item.filename.startswith('lib/') and Path(item.filename).name in args.strip_library:
            continue
        if item.filename.startswith('assets/') and (not item.filename.startswith('assets/licenses/') or item.filename.removeprefix('assets/') in args.strip_asset):
            continue
        if item.filename.startswith('META-INF/') and item.filename.upper().endswith(('.RSA', '.SF', '.MF')):
            continue
        target.writestr(item, source.read(item))
    if repair:
        target.writestr(*repair)
print('Native shell prepared; original project resources removed:', args.output)
