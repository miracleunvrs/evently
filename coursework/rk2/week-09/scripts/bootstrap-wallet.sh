#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
WALLET_DIR="$(cd ../../.. && pwd)/work/evently-devnet"
mkdir -p "$WALLET_DIR"
if [ ! -f "$WALLET_DIR/payer.json" ]; then
  solana-keygen new --silent --no-bip39-passphrase --outfile "$WALLET_DIR/payer.json"
fi
chmod 600 "$WALLET_DIR/payer.json"
echo "Public devnet address:"
solana-keygen pubkey "$WALLET_DIR/payer.json"
echo "Set for the current terminal:"
printf 'export ANCHOR_WALLET="%s/payer.json"\n' "$WALLET_DIR"
echo "Get free devnet SOL at https://faucet.solana.com"
