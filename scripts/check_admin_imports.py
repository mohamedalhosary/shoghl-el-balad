#!/usr/bin/env python3
"""بوابة بناء: أي import/export نسبي في admin/assets/js لازم يشاور على ملف موجود.

بيتوقف بـ exit 1 لو فيه مسار ناقص. المسار الناقص مش تحذير — البناء بيفشل،
لأن المتصفح بيرمي الموديول كله واللوحة مش بتفتح خالص.
"""
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "admin")
SPEC = re.compile(r'(?:\bfrom\s*|\bimport\s*\(?\s*)["\']([^"\']+)["\']')


def main() -> int:
    js_files = []
    for base, _, files in os.walk(os.path.join(ROOT, "assets", "js")):
        for name in files:
            if name.endswith(".js"):
                js_files.append(os.path.join(base, name))
    missing, total = [], 0
    for path in js_files:
        src = open(path, encoding="utf-8").read()
        for m in SPEC.finditer(src):
            spec = m.group(1)
            if not (spec.startswith(".") or spec.startswith("/")):
                continue
            total += 1
            line = src[: m.start()].count("\n") + 1
            if spec.startswith("/"):
                target = os.path.normpath(os.path.join(ROOT, spec.lstrip("/")))
            else:
                target = os.path.normpath(os.path.join(os.path.dirname(path), spec))
            ok = os.path.isfile(target) or (
                os.path.splitext(target)[1] == "" and os.path.isfile(target + ".js")
            )
            if not ok:
                missing.append((os.path.relpath(path, ROOT), line, spec))
    index = os.path.join(ROOT, "index.html")
    if os.path.isfile(index):
        html = open(index, encoding="utf-8").read()
        for m in re.finditer(r'<script[^>]+src=["\']([^"\']+)["\']', html):
            src = m.group(1)
            if src.startswith("http"):
                continue
            target = os.path.normpath(os.path.join(ROOT, src.lstrip("./")))
            if not os.path.isfile(target):
                missing.append(("index.html", 0, src))
    print(f"admin import check: {len(js_files)} js files, {total} relative specifiers, {len(missing)} missing")
    for rel, line, spec in sorted(missing):
        where = f"{rel}:{line}" if line else rel
        print(f"  MISSING {where}  '{spec}'")
    if missing:
        print("FAIL: فيه مسار مش بيوصل لملف — اللوحة مش هتفتح.")
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
