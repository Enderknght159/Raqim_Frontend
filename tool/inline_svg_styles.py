#!/usr/bin/env python3
"""Inline SVG <style> class rules as presentation attributes (idempotent).

flutter_svg 2.3.0 ignores <style> blocks, so `.cls-N{fill:#...}` classes paint
opaque black. Run: python tool/inline_svg_styles.py
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LOGOS = ("Raqim_Character_White.svg", "Raqim_Logo_DTBG.svg", "Raqim_Logo_LTBG.svg")
SUPPORTED = set(
    "fill stroke stroke-width stroke-linecap stroke-linejoin stroke-miterlimit opacity "
    "fill-opacity stroke-opacity fill-rule clip-rule stop-color stop-opacity".split()
)
STYLE_RE = re.compile(r"<style\b[^>]*>(.*?)</style>\s*", re.S)
RULE_RE = re.compile(r"([^{}]+)\{([^{}]*)\}")
SIMPLE_SEL_RE = re.compile(r"^\.([A-Za-z_][\w-]*)$")
OPEN_TAG_RE = re.compile(r"<([A-Za-z][\w:.-]*)((?:\s+[^<>]*?)?)(/?)>")
CLASS_ATTR_RE = re.compile(r"\s+class\s*=\s*([\"'])(.*?)\1")
ATTR_NAME_RE = re.compile(r"(?:^|\s)([A-Za-z_:][\w:.-]*)\s*=")

def targets():
    files = sorted((ROOT / "assets" / "character").glob("*.svg"))
    return files + [ROOT / "assets" / "logo" / name for name in LOGOS]

def parse_rules(css):
    """Return ({class_name: {prop: value}}, [problems])."""
    css = re.sub(r"/\*.*?\*/", "", css, flags=re.S)
    if "@" in css:
        return {}, ["at-rule (@...) is not supported"]
    rules, problems = {}, []
    for selector_group, body in RULE_RE.findall(css):
        group, decls = selector_group.strip(), {}
        for decl in (part.strip() for part in body.split(";")):
            if not decl:
                continue
            if ":" not in decl:
                problems.append(f"bad declaration in {group!r}")
                continue
            prop, value = (part.strip() for part in decl.split(":", 1))
            prop = prop.lower()
            if prop not in SUPPORTED or not value or "!important" in value:
                problems.append(f"{prop}:{value} on {group!r}")
                continue
            decls[prop] = value
        for selector in (s.strip() for s in selector_group.split(",")):
            match = SIMPLE_SEL_RE.match(selector)
            if not match or not decls:
                problems.append(f"selector {selector!r}")
                continue
            rules.setdefault(match.group(1), {}).update(decls)
    return rules, problems

def inline_tag(tag, attrs, closing, rules, missing):
    cls = CLASS_ATTR_RE.search(attrs)
    if not cls:
        return f"<{tag}{attrs}{closing}>"
    existing, additions = set(ATTR_NAME_RE.findall(attrs)), []
    for name in cls.group(2).split():
        if name not in rules:
            missing.add(name)
            continue
        for prop, value in rules[name].items():
            if prop not in existing:
                existing.add(prop)
                additions.append(f' {prop}="{value}"')
    kept = attrs[: cls.start()] + attrs[cls.end():]
    return f"<{tag}{kept}{''.join(additions)}{closing}>"

def process(path):
    with path.open("r", encoding="utf-8", newline="") as handle:
        text = handle.read()
    styles = STYLE_RE.findall(text)
    if not styles and "class=" not in text:
        return False, []
    rules, problems, missing = {}, [], set()
    for css in styles:
        parsed, issues = parse_rules(css)
        problems.extend(issues)
        for name, decls in parsed.items():
            rules.setdefault(name, {}).update(decls)
    out = OPEN_TAG_RE.sub(
        lambda m: inline_tag(m.group(1), m.group(2), m.group(3), rules, missing), text
    )
    if missing:
        problems.append("unknown class(es): " + ", ".join(sorted(missing)))
    if "class=" in out:
        problems.append("class attribute without a <style> rule")
    if problems:
        return False, problems
    out = re.sub(r"<defs>\s*</defs>", "", STYLE_RE.sub("", out))
    if out == text:
        return False, []
    with path.open("w", encoding="utf-8", newline="") as handle:
        handle.write(out)
    return True, []

def main():
    changed = unchanged = failed = 0
    for path in targets():
        ok, problems = process(path)
        rel = path.relative_to(ROOT).as_posix()
        if problems:
            failed, note = failed + 1, f"SKIP {rel}: {'; '.join(problems)}"
        elif ok:
            changed, note = changed + 1, f"changed {rel}"
        else:
            unchanged, note = unchanged + 1, None
        if note:
            print(note)
    print(f"summary: changed={changed} unchanged={unchanged} problems={failed}")
    return 1 if failed else 0

if __name__ == "__main__":
    sys.exit(main())
