# shellcheck shell=bash
# Helpers for a unit's check.sh. Each criterion prints one PASS or FAIL line.
#
#   check "What must be true" "What to try if it isn't" command [args...]
#   on web1 'test -f ~/hello.txt'        # run a command on a fleet server
#   on_root web1 'systemctl is-active nginx'

CHECK_PASSED=0
CHECK_FAILED=0

pass() {
	CHECK_PASSED=$((CHECK_PASSED + 1))
	printf '%sPASS%s  %s\n' "$C_GREEN" "$C_RESET" "$1"
}

fail() {
	CHECK_FAILED=$((CHECK_FAILED + 1))
	printf '%sFAIL%s  %s\n' "$C_RED" "$C_RESET" "$1"
	if [ -n "${2:-}" ]; then
		printf '      %s\n' "$2"
	fi
}

# Runs a command quietly and records PASS if it succeeds, FAIL if not.
check() {
	local description="$1" hint="$2"
	shift 2
	if "$@" >/dev/null 2>&1; then
		pass "$description"
	else
		fail "$description" "$hint"
	fi
}

# Prints the totals. Returns 0 only if every criterion passed.
check_summary() {
	local total=$((CHECK_PASSED + CHECK_FAILED))
	say ""
	if [ "$total" -eq 0 ]; then
		say "This unit's check script has no criteria yet."
		return 1
	fi
	say "$CHECK_PASSED of $total checks passed."
	if [ "$CHECK_FAILED" -gt 0 ]; then
		case "$LD_UNIT" in
			_*) ;;
			*) say "Help: $LD_SITE_URL/units/$LD_UNIT/#common-errors" ;;
		esac
		return 1
	fi
	return 0
}
