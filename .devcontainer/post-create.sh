#!/usr/bin/env bash
# Runs once when the codespace is created (spec section 9.3). Tools that a
# later milestone needs (kind, Terraform and so on) are added with their units.
set -euo pipefail

sudo apt-get update --quiet
sudo apt-get install --yes --no-install-recommends shellcheck

welcome='Welcome to Learn DevOps.

  ./start --list     see the labs
  ./start <unit>     start a lab, for example: ./start a1
  ./check <unit>     test your work
  ./cleanup <unit>   remove what a lab created

Stop this codespace when you take a break: https://github.com/codespaces
'

# Shown the first time a terminal opens in the codespace.
notice=/usr/local/etc/vscode-dev-containers/first-run-notice.txt
if [ -d "$(dirname "$notice")" ]; then
	printf '%s\n' "$welcome" | sudo tee "$notice" >/dev/null
fi
printf '%s\n' "$welcome"
