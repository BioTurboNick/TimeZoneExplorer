#!/bin/bash
# Wraps src/fragment.html (the body-only source: <style>, markup, <script>) into
# index.html with the page's <head> (title, viewport, favicon). Run from
# anywhere; paths are resolved relative to this script's own location, so it
# works from a fresh checkout without edits.
set -e
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FRAG="$DIR/src/fragment.html"
OUT="$DIR/index.html"

{
cat <<'EOF'
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Daylight Explorer</title>
<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'%3E%3Ccircle cx='16' cy='16' r='13' fill='%23f5a742' stroke='%238a5608' stroke-width='1.5'/%3E%3C/svg%3E">
</head>
<body>
EOF
cat "$FRAG"
printf '\n</body>\n</html>\n'
} > "$OUT"

echo "built: $OUT"
