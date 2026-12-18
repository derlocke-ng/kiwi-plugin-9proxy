#!/usr/bin/env bash
# Compare the pinned Fedora base and 9proxy client with what upstream serves
# now. Downloads 9proxy's current RPM to a temporary folder (deleted after) to
# read its version and checksum. Changes nothing: a new client is pinned by hand
# after `make smoke` and a run on the dev VM, noted in the changelog.
#
#   tools/refresh-pins.sh            show both
#   tools/refresh-pins.sh --check    and exit 1 when either changed (the weekly CI job)
set -euo pipefail
changed=0
cd "$(dirname "${BASH_SOURCE[0]}")/.."
cf=module/containers/Containerfile
url=$(sed -n 's/^ARG NINEPROXY_RPM=//p' "$cf")
want=$(sed -n 's/^ARG NINEPROXY_SHA256=//p' "$cf")
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
curl -sSfL --max-filesize 100000000 -o "$tmp/c.rpm" "$url"
got=$(sha256sum "$tmp/c.rpm" | cut -d' ' -f1)
ver=$(rpm -qp --qf '%{VERSION}-%{RELEASE}' "$tmp/c.rpm" 2>/dev/null)
echo "9proxy client  pinned $want"
echo "               served $got ($ver)$([ "$got" = "$want" ] && echo ', the same')"
[ "$got" = "$want" ] || changed=1
base=$(grep -o 'fedora:[0-9]*@sha256:[0-9a-f]*' "$cf")
now=$(skopeo inspect --raw "docker://registry.fedoraproject.org/${base%@*}" | sha256sum | cut -d' ' -f1)
echo "base           pinned $base"
echo "               served sha256:$now$([ "sha256:$now" = "${base#*@}" ] && echo ', the same')"
[ "sha256:$now" = "${base#*@}" ] || changed=1
if [ "${1:-}" = --check ] && [ $changed = 1 ]; then
    echo "a pin is out of date: check the new client, pin it, release the module" >&2
    exit 1
fi
