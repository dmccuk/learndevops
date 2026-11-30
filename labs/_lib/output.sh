# shellcheck shell=bash
# shellcheck disable=SC2034 # the colours are used by the other lab scripts
# Messages for the lab commands. Colour is used only on a terminal, and never
# when NO_COLOR is set (https://no-color.org).

if [ -z "${NO_COLOR:-}" ] && [ -t 1 ]; then
	C_RED=$'\033[31m'
	C_GREEN=$'\033[32m'
	C_YELLOW=$'\033[33m'
	C_BOLD=$'\033[1m'
	C_RESET=$'\033[0m'
else
	C_RED=''
	C_GREEN=''
	C_YELLOW=''
	C_BOLD=''
	C_RESET=''
fi

say() {
	printf '%s\n' "$*"
}

heading() {
	printf '%s%s%s\n' "$C_BOLD" "$*" "$C_RESET"
}

warn() {
	printf '%sNote:%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2
}

# Prints a message and stops. Messages say what to do next.
die() {
	printf '%s\n' "$*" >&2
	exit 1
}
