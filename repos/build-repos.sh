#!/bin/bash
# Build Illustris third-party APT source definitions (deb822, Enabled: no) and
# per-source keyrings from repos.tsv.
# Usage: build-repos.sh OUTROOT   (OUTROOT is a filesystem root, e.g. config/includes.chroot)
set -u
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?usage: build-repos.sh OUTROOT}
kdir=/usr/share/keyrings/illustris-thirdparty
mkdir -p "$out$kdir" "$out/etc/apt/sources.list.d"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export GNUPGHOME=$tmp/gnupg; mkdir -m700 "$GNUPGHOME"
fail=0
fetch_key() { # slug keyspec -> writes binary keyring
  local slug=$1 spec=$2 raw=$tmp/$slug.raw dst=$out$kdir/$slug.gpg
  case $spec in
    hkp:*) gpg -q --batch --keyserver hkps://keyserver.ubuntu.com --recv-keys "${spec#hkp:}" 2>/dev/null &&
           gpg -q --batch --export "${spec#hkp:}" > "$raw" ;;
    @host:*) cp "/usr/share/keyrings/${spec#@host:}-archive-keyring.gpg" "$raw" 2>/dev/null ;;
    @release) # no published key URL: take the issuer of the repo's signature, fetch from keyserver
           local base=${uris%/} rel=$tmp/$slug.inrel fp
           if [ "$suites" = "${suites%/}" ]; then base=$base/dists/$suites; else base=$base/${suites%/}; base=${base%/.}; fi
           curl -fsSL --max-time 30 "$base/Release.gpg" -o "$rel" || return 1
           fp=$(gpg --list-packets "$rel" 2>/dev/null | sed -n 's/.*issuer fpr v[0-9] \([0-9A-F]*\).*/\1/p;s/.*keyid \([0-9A-F]\{16\}\).*/\1/p' | head -1)
           [ -n "$fp" ] && gpg -q --batch --keyserver hkps://keyserver.ubuntu.com --recv-keys "$fp" 2>/dev/null &&
           gpg -q --batch --export "$fp" > "$raw" ;;
    *) : > "$raw"; for u in $spec; do curl -fsSL --max-time 30 "$u" -o "$raw.part" || return 1
           if grep -q -- '-----BEGIN PGP PUBLIC KEY BLOCK-----' "$raw.part"; then gpg -q --batch --yes --dearmor -o - "$raw.part" >> "$raw"; else cat "$raw.part" >> "$raw"; fi
         done ;;
  esac || return 1
  [ -s "$raw" ] || return 1
  if grep -q -- '-----BEGIN PGP PUBLIC KEY BLOCK-----' "$raw"; then
    gpg -q --batch --yes --dearmor -o "$dst" "$raw" || return 1
  else cp "$raw" "$dst"; fi
  # sanity: must contain at least one public key
  gpg -q --batch --show-keys "$dst" >/dev/null 2>&1
}
while IFS=$'\t' read -r slug name uris suites comps key arch; do
  case $slug in ''|'#'*) continue;; esac
  if ! fetch_key "$slug" "$key"; then echo "KEYFAIL $slug ($key)"; fail=$((fail+1)); rm -f "$out$kdir/$slug.gpg"; continue; fi
  {
    echo "# Illustris OS third-party source: $name"
    echo "# Opt-in only. Enable from LuxuryStore > Third-party, or set Enabled: yes."
    echo "X-Repolib-Name: $name"
    echo "Enabled: no"
    echo "Types: deb"
    echo "URIs: $uris"
    echo "Suites: $suites"
    [ -n "$comps" ] && [ "$comps" != - ] && echo "Components: $comps"
    echo "Architectures: $arch"
    echo "Signed-By: $kdir/$slug.gpg"
  } > "$out/etc/apt/sources.list.d/$slug.sources"
done < "$here/repos.tsv"
echo "done; key failures: $fail"
