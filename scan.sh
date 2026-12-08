#!/usr/bin/env bash
# Submits SAC_URL to the public Site Access Check API, polls until done, prints a
# summary table and exits 1 if a failed rule has an impact >= SAC_FAIL_ON.
set -euo pipefail
API="${SAC_API:-https://siteaccesscheck.com}"
FAIL_ON="${SAC_FAIL_ON:-serious}"
LOCALE="${SAC_LOCALE:-en}"
TIMEOUT="${SAC_TIMEOUT:-180}"
: "${SAC_URL:?set the url input}"

body=$(jq -nc --arg u "$SAC_URL" --arg l "$LOCALE" '{url:$u, locale:$l}')
resp=$(curl -fsS -X POST "$API/api/scan" -H 'Content-Type: application/json' -d "$body")
id=$(jq -r '.id // empty' <<<"$resp")
if [ -z "$id" ]; then echo "::error::scan refused: $resp"; exit 1; fi
echo "Scan $id queued for $SAC_URL"

end=$(( $(date +%s) + TIMEOUT ))
while :; do
  rec=$(curl -fsS "$API/api/scan/$id")
  st=$(jq -r '.status' <<<"$rec")
  [ "$st" = "done" ] || [ "$st" = "error" ] && break
  if [ "$(date +%s)" -ge "$end" ]; then echo "::error::scan $id still $st after ${TIMEOUT}s"; exit 1; fi
  sleep 5
done

page="$API/scan/$id"
{ [ -n "${GITHUB_OUTPUT:-}" ] && echo "scan-id=$id" >> "$GITHUB_OUTPUT"; } || true
if [ "$st" = "error" ]; then
  echo "::error::scan failed: $(jq -r '.error // "unknown"' <<<"$rec") (pages behind a bot challenge or returning HTTP >= 400 are not scanned)"
  exit 1
fi

total=$(jq -r '.result.totalViolations' <<<"$rec")
{ [ -n "${GITHUB_OUTPUT:-}" ] && echo "total=$total" >> "$GITHUB_OUTPUT"; } || true
table=$(jq -r '.result.violations[] | "| \(.impact) | [\(.id)](\(.helpUrl)) | \(.nodes) | \(.description) |"' <<<"$rec")
summary="### Accessibility scan: $SAC_URL
$total failed rule(s), $(jq -r '.result.tool' <<<"$rec"), result: $page

| Impact | Rule | Elements | Description |
|---|---|---|---|
$table

Automated check: covers part of the WCAG 2.2 criteria only, not legal advice."
echo "$summary"
{ [ -n "${GITHUB_STEP_SUMMARY:-}" ] && echo "$summary" >> "$GITHUB_STEP_SUMMARY"; } || true

rank() { case "$1" in critical) echo 4;; serious) echo 3;; moderate) echo 2;; minor) echo 1;; *) echo 0;; esac; }
min=$(rank "$FAIL_ON")
[ "$min" -eq 0 ] && exit 0
worst=0
for imp in $(jq -r '.result.violations[].impact' <<<"$rec"); do
  r=$(rank "$imp"); [ "$r" -gt "$worst" ] && worst=$r
done
if [ "$worst" -ge "$min" ]; then
  echo "::error::failed rules at or above '$FAIL_ON' found, details: $page"
  exit 1
fi
