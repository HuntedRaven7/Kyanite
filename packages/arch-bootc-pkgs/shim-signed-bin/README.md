# shim-signed-bin checksums

This is a binary recipe: do not run generic `updpkgsums` on it. The sums are
copied verbatim from the upstream signed release checksum manifest
(the `SHA256SUMS.txt` published with the release, where provided), never
computed from the locally extracted Fedora RPMs.

This directory is excluded in `scripts/packages/no-updpkgsums`.
