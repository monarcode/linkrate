# Security policy

## Supported versions

Security fixes ship in the latest release. Update to it from the
[releases page](https://github.com/monarcode/linkrate/releases).

## Reporting a vulnerability

Please don't open a public issue for a vulnerability. Report it privately
on GitHub instead: open the repository's **Security** tab and choose
[**Report a vulnerability**](https://github.com/monarcode/linkrate/security/advisories/new).

Include what an attacker can do, the steps that show it, and the Linkrate
and macOS versions you used. The report stays private between you and the
maintainer until a fix is released.

A confirmed vulnerability is fixed in a new release. The fix is announced in
a GitHub security advisory and in the
[changelog](https://github.com/monarcode/linkrate/blob/main/CHANGELOG.md),
with credit to you unless you'd rather not have it.

Linkrate reads the traffic counters macOS keeps for each network interface.
It doesn't capture packets, doesn't need administrator rights, and sends
nothing anywhere.
