#!/usr/bin/env bash
# Compute a Sealed Calls commitment offline.
# usage: scripts/seal.sh <question-id> <your-g1-address> <prob 0-100> <salt>
set -euo pipefail
if [ $# -ne 4 ]; then echo "usage: $0 <id> <g1address> <prob> <salt>" >&2; exit 1; fi
id=$1 addr=$2 p=$3 salt=$4
[[ "$p" =~ ^[0-9]+$ ]] && [ "$p" -le 100 ] || { echo "prob must be 0-100" >&2; exit 1; }
[ ${#salt} -ge 8 ] && [ ${#salt} -le 64 ] || { echo "salt must be 8-64 chars" >&2; exit 1; }
[[ "$salt" != *:* ]] || { echo "salt must not contain ':'" >&2; exit 1; }
printf 'sealedcalls:v1:%s:%s:%s:%s' "$id" "$addr" "$p" "$salt" | sha256sum | cut -d' ' -f1
