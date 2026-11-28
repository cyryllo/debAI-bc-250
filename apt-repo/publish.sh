#!/usr/bin/env bash
# Build the flat apt repository and publish it as the GitHub release "apt".
#
#   apt-repo/publish.sh            # build + sign in $REPO_DIR, show what would go up
#   apt-repo/publish.sh --upload   # ...and upload to github.com/cyryllo/debAI-bc-250
#
# Why a release: GitHub refuses files over 100 MB in git and on Pages, and the
# kernel image is 124 MB; release assets may be 2 GB. apt reads a "flat"
# repository (Packages, InRelease and the .debs in one directory) from any
# URL, and the release download URL is one directory:
#   https://github.com/cyryllo/debAI-bc-250/releases/download/apt/
# The kernel is in the signed index like every other package: no wrapper
# package downloading things in postinst.
# When our own server exists, the same directory goes there and debai-archive
# gets the new URL.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GH_REPO=cyryllo/debAI-bc-250
TAG=apt
DEBS="${DEBS:-$HOME/debai-250-build/debs}"
KDEBS="${KDEBS:-$HOME/debai-250-kernel-build/out}"
REPO_DIR="${REPO_DIR:-$HOME/debai-250-build/repo}"
export GNUPGHOME="${DEBAI_GNUPG:-$HOME/.local/share/debai-apt/gnupg}"
UID_NAME="debAI-bc-250 APT archive"
UPLOAD=0; [ "${1:-}" = --upload ] && UPLOAD=1

die() { printf '!!! %s\n' "$*" >&2; exit 1; }
command -v apt-ftparchive >/dev/null || die "apt-ftparchive missing (apt install apt-utils)"
gpg --list-secret-keys "$UID_NAME" >/dev/null 2>&1 || die "no signing key, run apt-repo/keygen.sh"
cmp -s <(gpg --export "$UID_NAME") "$HERE/../packaging/apt/debai-archive-keyring.gpg" \
    || die "packaging/apt/debai-archive-keyring.gpg is not the signing key's public key"

rm -rf "$REPO_DIR"; mkdir -p "$REPO_DIR"
cp "$DEBS"/*.deb "$REPO_DIR"/
# kernel: image + headers only (not -dbg: 1.1 GB; not linux-libc-dev: would
# replace Debian's userspace headers)
cp "$KDEBS"/linux-image-*-debai_*.deb "$KDEBS"/linux-headers-*-debai_*.deb "$REPO_DIR"/
cd "$REPO_DIR"
# GitHub rewrites some characters in asset names; the index must match them.
for f in *.deb; do [[ "$f" =~ ^[A-Za-z0-9._-]+$ ]] || die "asset name GitHub would change: $f"; done

apt-ftparchive packages . > Packages
xz -k9 Packages
apt-ftparchive \
    -o APT::FTPArchive::Release::Origin=debAI-bc-250 \
    -o APT::FTPArchive::Release::Label=debAI-bc-250 \
    -o APT::FTPArchive::Release::Description="AMD BC-250 on Debian 13" \
    release . > Release
gpg --batch --yes --local-user "$UID_NAME" --clearsign -o InRelease Release
gpg --batch --yes --local-user "$UID_NAME" -abs -o Release.gpg Release
cp "$HERE/../packaging/apt/debai-archive-keyring.gpg" .
# a stable name for the first download, the one the install guide uses
cp debai-archive_*_all.deb debai-archive.deb

echo "repository in $REPO_DIR:"
ls -la "$REPO_DIR" | tail -n +2
grep -E '^(Package|Version):' Packages | paste - - | column -t

[ "$UPLOAD" = 1 ] || { echo; echo "not uploaded; run with --upload to publish to $GH_REPO release '$TAG'"; exit 0; }

if ! gh release view "$TAG" -R "$GH_REPO" >/dev/null 2>&1; then
    gh release create "$TAG" -R "$GH_REPO" --title "APT repository" --latest=false --notes \
"debAI-bc-250 apt repository (flat). Do not download files from here by hand; see the install guide:
https://github.com/$GH_REPO/blob/main/docs/INSTALACJA.md"
fi
# Packages first, index last: apt never sees an index naming a file that is not there yet.
gh release upload "$TAG" -R "$GH_REPO" --clobber ./*.deb debai-archive-keyring.gpg
gh release upload "$TAG" -R "$GH_REPO" --clobber Packages Packages.xz Release Release.gpg InRelease
# Remove assets that are no longer in this repository (old versions).
keep=$(ls)
gh release view "$TAG" -R "$GH_REPO" --json assets -q '.assets[].name' | while read -r a; do
    grep -qxF "$a" <<<"$keep" || { echo "delete old asset $a"; gh release delete-asset "$TAG" "$a" -R "$GH_REPO" -y; }
done
echo "published: https://github.com/$GH_REPO/releases/tag/$TAG"
