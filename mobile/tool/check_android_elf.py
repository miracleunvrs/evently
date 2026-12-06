#!/usr/bin/env python3
"""Check 64-bit PT_LOAD alignment in APK/AAB native libraries (not a device test)."""
import argparse
import json
from pathlib import Path
import struct
import zipfile


def elf_alignment(data):
    if data[:4] != b'\x7fELF' or data[4] not in (1, 2) or data[5] not in (1, 2):
        raise ValueError('Invalid ELF header')
    is64 = data[4] == 2
    endian = '<' if data[5] == 1 else '>'
    phoff = struct.unpack_from(endian + ('Q' if is64 else 'I'), data, 32 if is64 else 28)[0]
    size, count = struct.unpack_from(endian + 'HH', data, 54 if is64 else 42)
    alignments = []
    for index in range(count):
        offset = phoff + index * size
        if struct.unpack_from(endian + 'I', data, offset)[0] == 1:
            alignments.append(struct.unpack_from(
                endian + ('Q' if is64 else 'I'), data, offset + (48 if is64 else 28))[0])
    if not alignments:
        raise ValueError('ELF has no PT_LOAD segments')
    return {'is_64_bit': is64, 'load_segment_alignment': alignments}


def inspect_archive(path):
    with zipfile.ZipFile(path) as archive:
        records = {name: elf_alignment(archive.read(name))
                   for name in archive.namelist() if name.endswith('.so') and '/lib/' in '/' + name}
    if not any(record['is_64_bit'] for record in records.values()):
        raise ValueError('No 64-bit native libraries found')
    failed = [name for name, record in records.items()
              if record['is_64_bit'] and any(a < 16384 for a in record['load_segment_alignment'])]
    return records, failed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archives', nargs='+', type=Path)
    parser.add_argument('--report', type=Path)
    args = parser.parse_args()
    report = {}
    failures = []
    for archive in args.archives:
        records, failed = inspect_archive(archive)
        report[str(archive)] = records
        failures.extend(f'{archive.name}: {name}' for name in failed)
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, indent=2) + '\n')
    if failures:
        raise SystemExit('64-bit ELF PT_LOAD alignment below 16 KiB:\n' + '\n'.join(failures))
    print(f'64-bit ELF PT_LOAD alignment >=16 KiB: {len(args.archives)} archive(s) passed.')


if __name__ == '__main__':
    main()
