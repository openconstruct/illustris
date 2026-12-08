#!/bin/sh
# List Recommends of every package in the built image that are NOT installed.
# The build runs with apt-recommends off, so run this after each build and
# review the output (needed items go into illustris.list.chroot).
# Usage: tools/audit-recommends.sh [build/illustris-dogfood-amd64.packages]
set -e
root=$(cd "$(dirname "$0")/.." && pwd)
P=${1:-$root/build/illustris-dogfood-amd64.packages}
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
awk '{sub(/:amd64$/,"",$1); print $1}' "$P" | sort -u > "$t/installed"
xargs apt-cache show --no-all-versions 2>/dev/null < "$t/installed" > "$t/show"
awk '/^Provides:/{sub(/^Provides: /,""); n=split($0,a,", "); for(i=1;i<=n;i++){split(a[i],b," "); print b[1]}}' "$t/show" | cat - "$t/installed" | sort -u > "$t/have"
{ awk '/^Package:/{p=$2} /^Recommends:/{sub(/^Recommends: /,""); print p"|"$0}' "$t/show"
  for d in "$root"/build/config/packages.chroot/*.deb; do r=$(dpkg-deb -f "$d" Recommends); [ -n "$r" ] && echo "$(dpkg-deb -f "$d" Package)|$r"; done; } > "$t/recs"
python3 -I - "$t/have" "$t/recs" <<'PY'
import sys
have=set(open(sys.argv[1]).read().split()); out={}
for line in open(sys.argv[2]):
    pkg,recs=line.rstrip('\n').split('|',1)
    for alt in recs.split(','):
        opts=[o.strip().split(' ')[0].split(':')[0] for o in alt.split('|')]
        if not any(o in have for o in opts): out.setdefault(' | '.join(opts),set()).add(pkg)
for k in sorted(out): print(f"{k:45s} <- {', '.join(sorted(out[k]))}")
PY
