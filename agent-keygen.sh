#!/bin/sh
# Makes the agent workspace's keys for Claude Code cloud sessions:
# - an age identity that only agents use (goes in the cloud environment as CZ_AGENT_AGE_KEY)
# - a signing-only SSH key, encrypted to that identity, committed here as
#   private_dot_ssh/agent_signing_key.age with its public half next to it.
# The main age key never leaves this machine. Run it again to rotate both keys.
set -eu

source_dir="$(cd -P -- "$(dirname -- "$0")" && pwd -P)"
work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT
umask 077

age-keygen -o "$work_dir/agent-age.txt" 2>/dev/null
recipient="$(age-keygen -y "$work_dir/agent-age.txt")"
ssh-keygen -q -t ed25519 -N "" -C "kholisrag agent signing $(date +%Y-%m-%d)" -f "$work_dir/agent_signing_key"

age --recipient "$recipient" --output "$source_dir/private_dot_ssh/agent_signing_key.age" "$work_dir/agent_signing_key"
cp "$work_dir/agent_signing_key.pub" "$source_dir/private_dot_ssh/agent_signing_key.pub"
chmod 644 "$source_dir/private_dot_ssh/agent_signing_key.age" "$source_dir/private_dot_ssh/agent_signing_key.pub"

identity="$(grep '^AGE-SECRET-KEY-' "$work_dir/agent-age.txt")"
if command -v pbcopy >/dev/null 2>&1; then
  printf 'CZ_AGENT_AGE_KEY=%s' "$identity" | pbcopy
  where="your clipboard"
else
  printf 'CZ_AGENT_AGE_KEY=%s\n' "$identity" >"$HOME/agent-age-key.env"
  where="$HOME/agent-age-key.env (delete it after pasting)"
fi

cat <<MSG

1. Paste the CZ_AGENT_AGE_KEY line now in $where into the cloud environment's
   Environment variables (claude.ai/code > environment settings), replacing any old one.
2. Add this public key on GitHub as a *Signing key* (https://github.com/settings/ssh/new),
   and delete the previous agent signing key there if you are rotating:

$(cat "$source_dir/private_dot_ssh/agent_signing_key.pub")

3. Commit private_dot_ssh/agent_signing_key.age and .pub and push.
MSG
