#!/usr/bin/env bash
# Checks the live site without side effects: no visit is counted and no CV is sent.
# Run by .github/workflows/live-check.yml every day; run it by hand with: bash scripts/live-check.sh
set -uo pipefail

SITE="${1:-https://jayveecelestial.com}"
UA="jayveecelestial-live-check"
failed=0

check() { # name, expected, actual
  if [ "$2" = "$3" ]; then
    echo "ok   $1"
  else
    echo "FAIL $1: expected $2, got $3"
    failed=1
  fi
}

status() { curl -s -o /dev/null -w '%{http_code}' -A "$UA" --max-time 20 "$@"; }

# Download fully, then search. Piping curl into grep -q races: GNU grep stops at the first
# match, curl then fails writing the rest, and pipefail turns that into a failed check.
home="$(curl -s -A "$UA" --max-time 20 "$SITE/")"
headers="$(curl -sI -A "$UA" --max-time 20 "$SITE/")"
check "home page" 200 "$(status "$SITE/")"
check "home page names Jayvee" yes "$(grep -q 'Jayvee Celestial' <<<"$home" && echo yes || echo "no (${#home} bytes)")"
check "CSP header sent" yes "$(grep -qi '^content-security-policy:.*script-src' <<<"$headers" && echo yes || echo no)"
check "plain view" 200 "$(status "$SITE/?view=plain")"
check "RSS feed" 200 "$(status "$SITE/rss.xml")"
check "unknown page is 404" 404 "$(status "$SITE/live-check-no-such-page")"

# CV: a made-up token must be rejected by Cloudflare (403). 503 means the Turnstile
# secret or the PDF source is missing; 400 means the route changed.
check "CV route verifies with Turnstile" 403 "$(status -X POST -F 'cf-turnstile-response=live-check-invalid-token' "$SITE/api/cv")"

# Visitor counter: a foreign origin is refused (403) before Redis is touched, so no
# visit is counted. 204 means the counter is switched off (Redis credentials missing).
check "visitor counter is on" 403 "$(status -X POST -H 'Origin: https://example.invalid' -H 'Content-Type: application/json' -d '{}' "$SITE/api/visit")"

exit "$failed"
