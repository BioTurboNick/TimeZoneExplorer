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
<meta name="description" content="See sunlight, twilight and night across the whole year for any place, and what daylight saving time, your time zone and your work or school schedule do to it.">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Daylight Explorer">
<meta property="og:title" content="Daylight Explorer">
<meta property="og:description" content="See sunlight, twilight and night across the whole year for any place, and what daylight saving time, your time zone and your work or school schedule do to it.">
<meta property="og:url" content="https://bioturbonick.github.io/DaylightExplorer/">
<meta property="og:image" content="https://bioturbonick.github.io/DaylightExplorer/social-preview.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="Daylight Explorer: a year-long chart of daylight and twilight in Boston, with the shift from daylight saving time visible in March and November.">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'%3E%3Ccircle cx='16' cy='16' r='13' fill='%23f5a742' stroke='%238a5608' stroke-width='1.5'/%3E%3C/svg%3E">
</head>
<body>
EOF
cat "$FRAG"
printf '\n</body>\n</html>\n'
} > "$OUT"

echo "built: $OUT"
