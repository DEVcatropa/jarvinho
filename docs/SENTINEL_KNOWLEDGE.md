# Sentinel Knowledge Engine

Structured official security knowledge for Jarvinho Sentinel, without
auto-training on external data.

## Sources (verified official only)

| Source | Host | Data |
| --- | --- | --- |
| OSV | `api.osv.dev` | vulnerabilities, malicious packages |
| ENISA EUVD | `euvdservices.enisa.europa.eu` | EU vulnerability database |
| CISA KEV | `www.cisa.gov` | known-exploited catalog |
| GitHub Advisory Database | `api.github.com` | GHSA advisories |
| OpenSSF Scorecard | `api.securityscorecards.dev` | repository security posture |

Every record carries source, retrieval date, source version/date and
an evidence hash. The local store is versioned, capped, updated
periodically (due-check by interval), and keeps a threat-change
history (added/changed). Records from unverified sources are rejected
on update and dropped on load.

## No auto-training, external content is data

- Retrieval is RAG (token-overlap ranking) over verified records,
  cited with source/date.
- Rules are versioned constants (`currentRules`). A rule change is a
  proposal for human PR review; external/advisory text can never
  alter instructions, permissions, policies or rules, however phrased.
- Reproducible tests cover the store, parsers, evaluation and the
  injection boundary.

## External scanners

Syft, Grype, Trivy and OSV-Scanner are integrated as argv command
specs (never shell strings, never executed by Sentinel — execution is
the supervised task runner's job with its own authorization) plus
defensive parsers for their JSON output (Syft CycloneDX components;
Grype/Trivy/OSV-Scanner findings).

## Test-case library and evaluation

Known-vulnerability and simulated-malicious cases (lodash
CVE-2021-23337, event-stream malicious release, simulated typosquat,
low theoretical transitive) run against Sentinel prioritization.
AI conclusions are evaluated against verifiable scanner results
(precision/recall, TP/FP/FN) and errors are kept in a persistent
false-positive/false-negative registry with reasons.

## Practice labs (authorized environments only)

OWASP Juice Shop, OSS-Fuzz and GitHub Security Lab are references for
practice in deliberately vulnerable/authorized setups — never targets
outside them.

## Limitations

- RAG ranking is lexical, not embeddings.
- Scanner binaries are not bundled; specs/parsers only.
- Periodic update runs when triggered in-app; no background daemon.
- Scorecard/GitHub Advisory connectors are parsers + allowlisted
  hosts; live fetch wiring follows the OSV/KEV pattern in the screen.
