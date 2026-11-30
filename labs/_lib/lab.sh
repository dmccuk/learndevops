# shellcheck shell=bash
# The lab commands: ./start, ./check and ./cleanup (spec section 9.1).
# Sourced by bin/ld-lab, which sets LD_ROOT to the repository root.

LD_SITE_URL="${LD_SITE_URL:-https://dmccuk.github.io/learndevops}"
LD_WORKSPACE_ROOT="${LD_WORKSPACE_ROOT:-$HOME/workspace}"
LD_STATE="${LD_STATE:-$HOME/.learndevops}"
LD_RESET=0
LD_ALL=0
FLEET_SSH_HINT=''

# shellcheck source=/dev/null
. "$LD_ROOT/labs/_lib/output.sh"
# shellcheck source=/dev/null
. "$LD_ROOT/labs/_lib/checks.sh"
# shellcheck source=/dev/null
. "$LD_ROOT/labs/_lib/fleet.sh"

lab_usage() {
	cat <<EOF
Usage:
  ./start <unit>      Build the starting state for a unit, for example: ./start a1
  ./check <unit>      Test your work. Prints PASS or FAIL for each criterion.
  ./cleanup <unit>    Remove what the unit created. Your files are kept.

Options:
  ./start --list      List the units that have a lab.
  ./start <unit> --reset     Start again. Your current files are moved aside first.
  ./cleanup <unit> --all     Also delete your files for the unit.
EOF
}

# Reads a value from the unit's lab.yaml. Keys are top-level and one per line.
lab_get() {
	awk -v key="$1" '
		index($0, key ":") == 1 {
			value = substr($0, length(key) + 2)
			sub(/[[:space:]]*#.*$/, "", value)
			gsub(/^[[:space:]]+|[[:space:]]+$/, "", value)
			gsub(/^"|"$/, "", value)
			print value
			exit
		}' "$LD_LAB_DIR/lab.yaml"
}

# Reads a list such as "fleet: [control, web1]" as words.
lab_get_list() {
	lab_get "$1" | tr -d '[]' | tr ',' ' ' | xargs
}

lab_load() {
	LD_UNIT="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
	case "$LD_UNIT" in
		'' | *[!a-z0-9_]*) die "'$1' isn't a unit ID. Unit IDs look like a1 or k2. Run ./start --list to see the labs." ;;
	esac
	LD_UNIT_ID="$(printf '%s' "$LD_UNIT" | tr '[:lower:]' '[:upper:]')"
	LD_LAB_DIR="$LD_ROOT/labs/$LD_UNIT"
	if [ ! -f "$LD_LAB_DIR/lab.yaml" ]; then
		die "There's no lab for unit $LD_UNIT_ID yet. Run ./start --list to see the labs."
	fi
	LD_WORKSPACE_DIR="$LD_WORKSPACE_ROOT/$LD_UNIT"
	LD_RUNS_IN="$(lab_get runsIn)"
	LD_FLEET="$(lab_get_list fleet)"
	export LD_UNIT LD_UNIT_ID LD_LAB_DIR LD_WORKSPACE_DIR LD_RUNS_IN LD_FLEET LD_SITE_URL LD_STATE
}

lab_list() {
	local file dir found=0 status
	printf '%-10s %-18s %s\n' 'UNIT' 'RUNS IN' 'STATUS'
	for file in "$LD_ROOT"/labs/*/lab.yaml; do
		[ -f "$file" ] || continue
		LD_LAB_DIR="$(dirname "$file")"
		dir="$(basename "$LD_LAB_DIR")"
		case "$dir" in
			_*) [ "$LD_ALL" = 1 ] || continue ;;
		esac
		status='not started'
		if [ -d "$LD_WORKSPACE_ROOT/$dir" ]; then
			status='started'
		fi
		printf '%-10s %-18s %s\n' "$dir" "$(lab_get runsIn)" "$status"
		found=1
	done
	if [ "$found" = 0 ]; then
		say "No labs yet. They arrive with each unit."
	fi
}

# Stops with a friendly message if the unit can't run here.
lab_guard() {
	local tool
	case "$LD_RUNS_IN" in
		browser)
			die "Unit $LD_UNIT_ID runs in the browser terminal on the course site, so there's nothing to start here. Open $LD_SITE_URL/units/$LD_UNIT/"
			;;
		laptop)
			if [ "${CODESPACES:-}" = "true" ]; then
				die "Unit $LD_UNIT_ID needs virtual machines on your own computer, so it can't run in Codespaces. See $LD_SITE_URL/start-here/environments/"
			fi
			;;
		fleet | codespaces | codespaces-4core | aws) ;;
		*)
			die "labs/$LD_UNIT/lab.yaml has runsIn: '$LD_RUNS_IN', which isn't a known environment."
			;;
	esac
	for tool in $(lab_get_list needs); do
		command -v "$tool" >/dev/null 2>&1 ||
			die "Unit $LD_UNIT_ID needs $tool, which isn't installed here. Open the course in GitHub Codespaces, where it's ready: $LD_SITE_URL/start-here/environments/"
	done
	if [ -n "$LD_FLEET" ]; then
		fleet_require_docker
	fi
}

# Runs one of the unit's own scripts, if it has it, from the workspace.
lab_hook() {
	local file="$LD_LAB_DIR/$1"
	[ -f "$file" ] || return 0
	(
		cd "$LD_WORKSPACE_DIR" || exit 1
		# shellcheck source=/dev/null
		. "$file"
	)
}

lab_workspace_has_files() {
	[ -d "$LD_WORKSPACE_DIR" ] && [ -n "$(ls -A "$LD_WORKSPACE_DIR")" ]
}

lab_start() {
	local aside
	lab_guard
	if lab_workspace_has_files && [ "$LD_RESET" = 1 ]; then
		aside="$LD_WORKSPACE_DIR.old-$(date +%Y%m%d-%H%M%S)"
		mv "$LD_WORKSPACE_DIR" "$aside"
		say "Moved your earlier files to $aside"
	fi
	if lab_workspace_has_files; then
		warn "Keeping your files in $LD_WORKSPACE_DIR. To start again from the beginning, run ./start $LD_UNIT --reset"
	else
		mkdir -p "$LD_WORKSPACE_DIR"
		if [ -d "$LD_LAB_DIR/starter" ]; then
			cp -R "$LD_LAB_DIR/starter/." "$LD_WORKSPACE_DIR/"
		fi
	fi
	if [ -n "$LD_FLEET" ]; then
		# shellcheck disable=SC2086 # the list is split into words on purpose
		fleet_up $LD_FLEET
	fi
	lab_hook start.sh

	say ""
	heading "Unit $LD_UNIT_ID is ready."
	say "Your files:      $LD_WORKSPACE_DIR"
	if [ -n "$LD_FLEET" ]; then
		# shellcheck disable=SC2086 # one name per server
		say "Your servers:    $(printf 'ld-%s ' $LD_FLEET)"
		say "Log in with:     $FLEET_SSH_HINT"
	fi
	say "When you finish: ./check $LD_UNIT"
}

lab_require_started() {
	if [ ! -d "$LD_WORKSPACE_DIR" ]; then
		die "Unit $LD_UNIT_ID hasn't been started. Run ./start $LD_UNIT first."
	fi
	if [ -n "$LD_FLEET" ]; then
		fleet_require_docker
		if [ "$(fleet_unit)" != "$LD_UNIT" ]; then
			die "The servers for unit $LD_UNIT_ID aren't running. Run ./start $LD_UNIT first. Your files are kept."
		fi
	fi
}

lab_check() {
	if [ ! -f "$LD_LAB_DIR/check.sh" ]; then
		die "Unit $LD_UNIT_ID has no check script yet."
	fi
	lab_require_started
	(
		set +e
		cd "$LD_WORKSPACE_DIR" || exit 1
		# shellcheck source=/dev/null
		. "$LD_LAB_DIR/check.sh"
		check_summary
	)
}

lab_cleanup() {
	if [ -d "$LD_WORKSPACE_DIR" ]; then
		lab_hook cleanup.sh || warn "The unit's own cleanup step didn't finish. Carrying on."
	fi
	if [ -n "$LD_FLEET" ]; then
		fleet_down
	fi
	if [ "$LD_ALL" = 1 ]; then
		rm -rf "$LD_WORKSPACE_DIR"
		say "Removed unit $LD_UNIT_ID and your files for it."
	elif [ -d "$LD_WORKSPACE_DIR" ]; then
		say "Removed what unit $LD_UNIT_ID created. Your files are still in $LD_WORKSPACE_DIR"
		say "To delete them too, run ./cleanup $LD_UNIT --all"
	else
		say "Nothing left to remove for unit $LD_UNIT_ID."
	fi
}

# For maintainers and CI: applies the unit's solution to the workspace.
lab_solve() {
	if [ ! -d "$LD_LAB_DIR/solution" ]; then
		die "Unit $LD_UNIT_ID has no solution folder."
	fi
	lab_require_started
	cp -R "$LD_LAB_DIR/solution/." "$LD_WORKSPACE_DIR/"
	rm -f "$LD_WORKSPACE_DIR/solve.sh"
	lab_hook solution/solve.sh
}

# For maintainers and CI: proves the lab works from start to cleanup.
lab_test() {
	heading "1. Start from the beginning"
	LD_RESET=1
	lab_start
	LD_RESET=0

	heading "2. The starter files must fail the check"
	if (lab_check); then
		die "TEST FAILED: ./check passed on the starter files. It must fail until the work is done."
	fi

	heading "3. The solution must pass the check"
	lab_solve
	if ! (lab_check); then
		die "TEST FAILED: ./check failed on the solution."
	fi

	heading "4. Starting again must keep the work"
	lab_start
	if ! (lab_check); then
		die "TEST FAILED: ./check failed after ./start was run a second time."
	fi

	heading "5. Cleanup must remove everything"
	LD_ALL=1
	lab_cleanup
	if [ -n "$LD_FLEET" ] && [ -n "$(docker ps -aq --filter 'name=^ld-')" ]; then
		die "TEST FAILED: lab servers are still there after ./cleanup."
	fi
	if [ -e "$LD_WORKSPACE_DIR" ]; then
		die "TEST FAILED: $LD_WORKSPACE_DIR is still there after ./cleanup --all."
	fi
	heading "Unit $LD_UNIT_ID: all lab tests passed."
}

lab_main() {
	local verb="${1:-}" unit='' list=0 arg
	shift || true
	case "$verb" in
		start | check | cleanup | solve | test) ;;
		*)
			lab_usage
			return 2
			;;
	esac
	for arg in "$@"; do
		case "$arg" in
			--list) list=1 ;;
			--reset) LD_RESET=1 ;;
			--all) LD_ALL=1 ;;
			-h | --help)
				lab_usage
				return 0
				;;
			-*) die "Unknown option: $arg. Run ./$verb --help to see the options." ;;
			*)
				if [ -n "$unit" ]; then
					die "Give one unit at a time, for example: ./$verb a1"
				fi
				unit="$arg"
				;;
		esac
	done
	if [ "$list" = 1 ]; then
		lab_list
		return 0
	fi
	if [ -z "$unit" ]; then
		lab_usage
		return 2
	fi
	lab_load "$unit"
	"lab_$verb"
}
