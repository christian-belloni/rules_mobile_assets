# Security policy

## Reporting a vulnerability

Please do not open a public issue. Report privately via GitHub's
"Report a vulnerability" form on
https://github.com/christian-belloni/rules_mobile_assets/security/advisories
or by email to the maintainer.

Include the affected version, a minimal reproduction and the impact.

## Supported versions

Only the latest release receives fixes.

## Supply chain

Release archives are published with `.sha256` sidecars and the prebuilt
toolchain verifies them when they are present. The source archive integrity is
advertised in the release notes and can be checked with
`python3 ci/verify_release.py <tag>`.
