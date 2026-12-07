# Security and privacy policy

## This repository is public

Never commit any of the following, in code, history, issues, pull requests or CI logs:

- signing keys, keystores, certificates, provisioning profiles
- passwords, tokens, API keys
- Apple ID, Google account or any other account details
- personal data of any kind, including real children's names, images, voices or creations
- assets we do not have the rights to ship

Any secret CI needs lives only in GitHub encrypted secrets. Secret scanning with push protection is turned on for this repository. If a secret is ever committed, treat it as leaked: revoke and replace it first, then remove it from history.

## Privacy by construction

KaToonT has no backend, accounts, analytics, ads or crash-reporting SDK, and makes no network requests at runtime (KAT-003 sections 2 and 13). The Android release build has no `INTERNET` permission, and CI fails any change that adds one or adds network symbols.

## Reporting a problem

Open a private security advisory on this repository (Security tab, "Report a vulnerability"). Please do not open a public issue for security problems.
