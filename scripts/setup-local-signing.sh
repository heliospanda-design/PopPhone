#!/bin/zsh
# Creates a local 10-year self-signed Code Signing certificate ("PopPhone Local Dev")
# in your macOS login keychain so macOS Accessibility permissions persist across app updates!
set -euo pipefail

CERT_NAME="PopPhone Local Dev"

if security find-identity -v -p codesigning | grep -q "\"$CERT_NAME\""; then
  echo "Certificate '$CERT_NAME' already exists in login keychain."
  exit 0
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

cat << 'EOF' > "$TMP_DIR/cert.cfg"
[ req ]
default_bits       = 2048
distinguished_name = req_dn
x509_extensions    = codesign_ext
prompt             = no

[ req_dn ]
CN = PopPhone Local Dev
O  = PopPhone Personal

[ codesign_ext ]
basicConstraints = critical, CA:false
keyUsage         = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF

openssl req -x509 -newkey rsa:2048 -nodes \
  -keyout "$TMP_DIR/key.pem" \
  -out "$TMP_DIR/cert.pem" \
  -days 3650 \
  -config "$TMP_DIR/cert.cfg" >/dev/null 2>&1

openssl pkcs12 -export \
  -inkey "$TMP_DIR/key.pem" \
  -in "$TMP_DIR/cert.pem" \
  -out "$TMP_DIR/cert.p12" \
  -passout pass:popphone >/dev/null 2>&1

KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
security import "$TMP_DIR/cert.p12" -k "$KEYCHAIN" -P popphone -T /usr/bin/codesign -T /usr/bin/security
security add-trusted-cert -p codeSign -k "$KEYCHAIN" "$TMP_DIR/cert.pem" 2>/dev/null || true

echo "Created and imported '$CERT_NAME' into login keychain."
security find-identity -v -p codesigning
