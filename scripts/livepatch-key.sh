#!/bin/sh
# Checks the key that signs kernel live patches, before a build gets it: that
# it is there, can be read, and belongs to the certificate the kernels trust.
# The recipe only uses it once there is a kernel to patch, so a wrong key would
# stay unnoticed until then.
#
# Prints which of these is wrong, and nothing of the key: what OpenSSL says
# is left out.
#
# Usage: livepatch-key.sh KEY CERTIFICATE
# Exits with 43 when the key cannot be used: GitLab builds again after a 1.
set -eu

wrong() {
	echo "LIVEPATCH KEY: $1" >&2
	echo "Nothing was built. The CI/CD variable LIVEPATCH_SIGNING_KEY has to be the output of" >&2
	echo "  base32 -w0 livepatch.key" >&2
	echo "for the unencrypted private key of $cert, and protected, as main is." >&2
	exit 43
}

key=$1
cert=$2

command -v openssl >/dev/null || wrong "openssl, which checks it, is not in this image."
[ -s "$key" ] || wrong "LIVEPATCH_SIGNING_KEY is not set in this job, or is not base32."
trusted=$(openssl x509 -in "$cert" -noout -pubkey 2>/dev/null) || wrong "the certificate $cert cannot be read."
# An empty passphrase: for an encrypted key it fails instead of asking.
own=$(openssl pkey -in "$key" -passin pass: -pubout 2>/dev/null) || wrong "it is not a private key OpenSSL can read (damaged, encrypted, or something else)."
[ "$own" = "$trusted" ] || wrong "it is a private key, but not the one of $cert, which the kernels trust."
echo "The live patch key belongs to $cert."
