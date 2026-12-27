#!/usr/bin/env python3
"""Generate lib/core/icons/raqim_icons.dart from assets/icons/*.svg.

Run from anywhere (paths are resolved from this file):

    python tool/gen_raqim_icons.py           # rewrite the Dart file
    python tool/gen_raqim_icons.py --check   # exit 1 if the file is stale

Rules:
- one `static const String <camelCase>` per `assets/icons/<kebab-name>.svg`;
- entries are sorted alphabetically by asset name;
- Dart reserved words / built-in identifiers / contextual keywords get an
  `Icon` suffix (`switch` -> `switchIcon`, `external` -> `externalIcon`);
- `all` lists every constant in the same order (no duplicates, no `.svg`).
"""

import argparse
import sys
from pathlib import Path

# Dart reserved words, built-in identifiers and contextual keywords that must
# not be used bare as a generated member name.
RESERVED = frozenset(
    {
        # Reserved words
        'assert', 'break', 'case', 'catch', 'class', 'const', 'continue',
        'default', 'do', 'else', 'enum', 'extends', 'false', 'final',
        'finally', 'for', 'if', 'in', 'is', 'new', 'null', 'rethrow',
        'return', 'super', 'switch', 'this', 'throw', 'true', 'try', 'var',
        'void', 'while', 'with',
        # Built-in identifiers
        'abstract', 'as', 'covariant', 'deferred', 'dynamic', 'export',
        'extension', 'external', 'factory', 'get', 'implements', 'import',
        'interface', 'late', 'library', 'mixin', 'operator', 'part',
        'required', 'set', 'static', 'typedef',
        # Contextual keywords
        'async', 'await', 'hide', 'on', 'of', 'show', 'sync', 'yield',
    }
)


def identifier(asset_name: str) -> str:
    """`id-card` -> `idCard`; reserved words get an `Icon` suffix."""
    parts = [part for part in asset_name.split('-') if part]
    if not parts:
        raise ValueError(f'empty icon name: {asset_name!r}')
    name = parts[0] + ''.join(p[:1].upper() + p[1:] for p in parts[1:])
    if name in RESERVED:
        name += 'Icon'
    return name


def render(names: list[str]) -> str:
    """The full Dart source for the given sorted asset names."""
    idents = [identifier(n) for n in names]
    lines = [
        f'/// The {len(names)} Raqim identity icons (round 6 ???), generated from',
        '/// `assets/icons/*.svg` (24?24 grid, stroke 2.3, currentColor).',
        '///',
        '/// Use a constant with [RaqimIcon] instead of raw strings:',
        '/// `RaqimIcon(RaqimIcons.home, color: RaqimSurface.teal.on)`.',
        "/// Reserved words get an `Icon` suffix (`RaqimIcons.switchIcon`).",
        'abstract final class RaqimIcons {',
        "  static const String assetDir = 'assets/icons/';",
        '',
    ]
    for name, ident in zip(names, idents):
        lines.append(f"  static const String {ident} = '{name}';")
    lines += [
        '',
        '  /// Every icon asset name (without `.svg`).',
        '  static const List<String> all = [',
    ]
    for ident in idents:
        lines.append(f'    {ident},')
    lines += [
        '  ];',
        '}',
        '',
    ]
    return '\n'.join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(
        description='Generate lib/core/icons/raqim_icons.dart from assets/icons/*.svg.',
    )
    parser.add_argument(
        '--check',
        action='store_true',
        help='do not write; exit 1 when the Dart file is out of date',
    )
    args = parser.parse_args()

    root = Path(__file__).resolve().parent.parent
    icons_dir = root / 'assets' / 'icons'
    names = sorted(path.stem for path in icons_dir.glob('*.svg'))
    if not names:
        print(f'no SVG icons found under {icons_dir}', file=sys.stderr)
        return 2

    idents = [identifier(n) for n in names]
    duplicates = sorted({i for i in idents if idents.count(i) > 1})
    if duplicates:
        print(f'duplicate identifiers: {", ".join(duplicates)}', file=sys.stderr)
        return 2

    source = render(names)
    target = root / 'lib' / 'core' / 'icons' / 'raqim_icons.dart'

    if args.check:
        current = target.read_text(encoding='utf-8') if target.exists() else ''
        if current != source:
            print(
                f'{target} is out of date; run: python tool/gen_raqim_icons.py',
                file=sys.stderr,
            )
            return 1
        print(f'{target} is up to date ({len(names)} icons).')
        return 0

    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(source, encoding='utf-8', newline='\n')
    print(f'wrote {target} ({len(names)} icons).')
    return 0


if __name__ == '__main__':
    sys.exit(main())
