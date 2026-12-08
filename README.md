# WCAG 2.2 accessibility scan action

A GitHub Action that scans a **live URL** with [axe-core](https://github.com/dequelabs/axe-core) (WCAG 2.2 AA rules) in a real headless Chrome, writes the failed rules to the job summary, and **fails the job** when a rule at or above your chosen impact is found.

No account, no API key, no npm install in your runner: the scan runs on the free public API of [Site Access Check](https://siteaccesscheck.com/), the action only needs `curl` and `jq` (present on GitHub-hosted runners).

## Usage

```yaml
name: accessibility
on:
  deployment_status:
  schedule:
    - cron: "0 6 * * 1"   # every Monday
  workflow_dispatch:

jobs:
  wcag:
    runs-on: ubuntu-latest
    steps:
      - uses: ricco020/wcag-scan-action@v1
        with:
          url: https://www.example.com/
          fail-on: serious   # critical | serious | moderate | minor | none
          locale: en         # en | fr | de | es | it | nl | sv
```

Run it after each production deploy (`deployment_status`) to catch regressions, or on a schedule to watch a page you do not deploy yourself.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| `url` | required | Public `https://` page to scan |
| `fail-on` | `serious` | Lowest axe impact that fails the job. `none` never fails (report only) |
| `locale` | `en` | Language of the rule descriptions |
| `timeout` | `180` | Seconds to wait for the result |

## Outputs

| Output | Meaning |
|---|---|
| `scan-id` | Result page: `https://siteaccesscheck.com/scan/<scan-id>` |
| `total` | Number of failed rules |

## Example output

Run on the W3C "inaccessible" demo page (`https://www.w3.org/WAI/demos/bad/before/home.html`) on 8 December 2026:

| Impact | Rule | Elements |
|---|---|---|
| critical | image-alt | 33 |
| serious | link-name | 7 |
| serious | color-contrast | 2 |
| serious | target-size | 2 |
| critical | select-name | 1 |
| serious | html-has-lang | 1 |

The job failed with `fail-on: serious`. On `https://example.com/` the same action finds no failed rule and passes.

## What it does not do

- Automated rules catch part of the WCAG 2.2 criteria only (keyboard flow, meaning of alt text, captions and most of the cognitive criteria need a human). A green job is not a conformance statement, and this is not legal advice.
- Pages behind a bot challenge (Cloudflare "Just a moment", HTTP 403) are reported as an **error**, never as "0 violations".
- Pages behind a login are not reachable: scan a public staging URL instead.
- The free API is rate limited per IP. For many pages, weekly monitoring with history or a report listing the exact CSS selector of every failing element, see [siteaccesscheck.com](https://siteaccesscheck.com/).

## Run it locally

```bash
SAC_URL=https://www.example.com/ SAC_FAIL_ON=serious bash scan.sh
```

## License

MIT
