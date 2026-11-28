#!/usr/bin/env bash
# One-time: create the signing key of the debAI-bc-250 apt repository.
#
#   apt-repo/keygen.sh
#
# The private key stays OUT of the repo, in $DEBAI_GNUPG (default
# ~/.local/share/debai-apt/gnupg). Back it up offline: without it no new
# package can be published under the same key, and every installed system
# would need a new debai-archive by hand.
# The public key goes to packaging/apt/debai-archive-keyring.gpg (committed),
# from where debai-archive installs it.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export GNUPGHOME="${DEBAI_GNUPG:-$HOME/.local/share/debai-apt/gnupg}"
UID_NAME="debAI-bc-250 APT archive"
PUB="$HERE/../packaging/apt/debai-archive-keyring.gpg"

mkdir -p -m 700 "$GNUPGHOME"
if gpg --list-secret-keys "$UID_NAME" >/dev/null 2>&1; then
    echo "key already there:"; gpg --list-keys "$UID_NAME"
else
    # No passphrase: publishing is scripted. The key is only as safe as this
    # directory, which is why it lives outside the repo with mode 700.
    gpg --batch --pinentry-mode loopback --passphrase '' \
        --quick-generate-key "$UID_NAME" ed25519 sign never
    gpg --list-keys "$UID_NAME"
fi
gpg --export "$UID_NAME" > "$PUB"
echo "public key -> $PUB"
echo "back up the private key OFFLINE:"
echo "  GNUPGHOME=$GNUPGHOME gpg --export-secret-keys --armor '$UID_NAME' > debai-apt-private.asc"
