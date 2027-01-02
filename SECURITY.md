# Security Policy

## Supported versions

Jarvinho is in early development. Only the latest release on `main` gets security fixes.

| Version | Supported |
|---|---|
| latest release | ✅ |
| older releases | ❌ |

## Reporting a vulnerability

**Please do not open a public issue for security problems.**

Report it privately through GitHub:

1. Go to the repository's **Security** tab.
2. Click **Report a vulnerability**.
3. Describe the problem, how to reproduce it, and what an attacker could do with it.

Things we especially want to hear about:

- any way an API key or GitHub token could leave the device, be logged, or be read by another app;
- the app talking to a host it should not;
- malicious code or a suspicious dependency in the repository or a release.

## What happens next

- We reply within **7 days** to confirm we received the report.
- We aim to ship a fix within **30 days** for confirmed issues, sooner for serious ones.
- We publish a GitHub Security Advisory once a fix is out, and credit you if you want.

Jarvinho is a volunteer project with no bug bounty. Thank you for helping keep its users safe.

## Defensive security lab

Running a training lab of your own? See [docs/SECURITY_LAB.md](docs/SECURITY_LAB.md) for the defensive, authorized-only architecture: one HTTPS edge, an isolated internal network with no egress, OAuth2/OIDC + MFA, acceptable-use acceptance, synthetic data only and a persistent audit trail.
