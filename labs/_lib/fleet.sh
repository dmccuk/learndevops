# shellcheck shell=bash
# The multi-machine lab: a small fleet of Linux servers in Docker containers
# (spec section 9.6). See labs/_fleet/README.md for how it works.

FLEET_DIR="$LD_ROOT/labs/_fleet"
FLEET_STATE="$LD_STATE/fleet"
FLEET_SERVERS="control web1 web2 lb1 db1"

# The port on this computer that reaches a server's SSH port.
fleet_port() {
	case "$1" in
		control) echo 2200 ;;
		web1) echo 2201 ;;
		web2) echo 2202 ;;
		lb1) echo 2203 ;;
		db1) echo 2204 ;;
		*) return 1 ;;
	esac
}

# A tag that changes only when the image files do. An image is built once per
# tag, so running ./start again never rebuilds or replaces running servers.
fleet_tag() {
	{
		cat "$FLEET_DIR/Dockerfile" "$FLEET_DIR/requirements.txt" "$FLEET_DIR/ld-hostkeys.service"
		printf '%s' "${LD_APT_MIRROR:-}"
	} | cksum | cut -d ' ' -f 1
}

fleet_compose() {
	LD_FLEET_TAG="$(fleet_tag)" LD_UNIT_WORKSPACE="$LD_WORKSPACE_DIR" \
		docker compose -f "$FLEET_DIR/compose.yaml" "$@"
}

fleet_require_docker() {
	command -v docker >/dev/null 2>&1 ||
		die "Unit $LD_UNIT_ID needs Docker, which isn't installed here. Open the course in GitHub Codespaces, where it's ready: $LD_SITE_URL/start-here/environments/"
	docker info >/dev/null 2>&1 ||
		die "Docker is installed but isn't running. Start Docker, then run this command again."
	docker compose version >/dev/null 2>&1 ||
		die "Unit $LD_UNIT_ID needs Docker Compose version 2 (the 'docker compose' command). Update Docker, then run this command again."
}

# The unit the fleet is running for, or nothing.
fleet_unit() {
	if [ -f "$FLEET_STATE/unit" ] && [ -n "$(docker ps -q --filter 'name=^ld-')" ]; then
		cat "$FLEET_STATE/unit"
	fi
}

# Runs a command on a server as the learner, or as root.
on() {
	local server="$1"
	shift
	docker exec -u learner -w /home/learner "ld-$server" bash -lc "$*"
}

on_root() {
	local server="$1"
	shift
	docker exec "ld-$server" bash -c "$*"
}

fleet_ssh() {
	ssh -F "$FLEET_STATE/ssh_config" -o BatchMode=yes -o ConnectTimeout=3 "$@"
}

fleet_diagnose() {
	local server="$1"
	{
		say "--- docker logs ld-$server"
		docker logs --tail 30 "ld-$server" 2>&1 || true
		say "--- failed units on ld-$server"
		docker exec "ld-$server" systemctl --failed --no-pager 2>&1 || true
	} >&2
}

fleet_wait_booted() {
	local server="$1" state='' tries=0
	while [ "$tries" -lt 60 ]; do
		state="$(docker exec "ld-$server" systemctl is-system-running 2>/dev/null || true)"
		case "$state" in
			running | degraded) return 0 ;;
		esac
		tries=$((tries + 1))
		sleep 1
	done
	fleet_diagnose "$server"
	die "The server ld-$server didn't finish starting (state: ${state:-unknown}). Run ./cleanup $LD_UNIT and then ./start $LD_UNIT again."
}

fleet_wait_ssh() {
	local server="$1" tries=0
	while [ "$tries" -lt 30 ]; do
		if fleet_ssh "ld-$server" true >/dev/null 2>&1; then
			return 0
		fi
		tries=$((tries + 1))
		sleep 1
	done
	fleet_diagnose "$server"
	die "The server ld-$server started, but SSH didn't answer. Run ./cleanup $LD_UNIT and then ./start $LD_UNIT again."
}

# Writes the SSH settings that give the servers their names on this computer.
fleet_write_ssh_config() {
	local server
	{
		say "# Written by ./start. Lab servers for unit $LD_UNIT_ID."
		for server in "$@"; do
			say "Host ld-$server"
			say "  Port $(fleet_port "$server")"
		done
		say "Host ld-*"
		say "  HostName 127.0.0.1"
		say "  User learner"
		say "  IdentityFile $FLEET_STATE/id_ed25519"
		say "  IdentitiesOnly yes"
		say "  UserKnownHostsFile $FLEET_STATE/known_hosts"
		say "  StrictHostKeyChecking accept-new"
	} >"$FLEET_STATE/ssh_config"
	# The servers are new each time, so their host keys are too.
	rm -f "$FLEET_STATE/known_hosts"
}

# In Codespaces, make "ssh ld-control" work from any terminal. On your own
# computer the labs leave ~/.ssh/config alone and print the line to add.
fleet_link_ssh_config() {
	local config="$HOME/.ssh/config" line="Include $FLEET_STATE/ssh_config"
	if [ -f "$config" ] && grep -qxF "$line" "$config"; then
		return 0
	fi
	if [ "${CODESPACES:-}" != "true" ]; then
		# shellcheck disable=SC2034 # printed by lab_start
		FLEET_SSH_HINT="ssh -F $FLEET_STATE/ssh_config ld-$1"
		return 0
	fi
	mkdir -p "$HOME/.ssh"
	chmod 700 "$HOME/.ssh"
	{
		say "# Added by the Learn DevOps labs: names for the lab servers."
		say "$line"
		say ""
		if [ -f "$config" ]; then
			cat "$config"
		fi
	} >"$config.ld-new"
	mv "$config.ld-new" "$config"
	chmod 600 "$config"
}

# Lets the learner log in to a server with the keys in $1.
fleet_install_keys() {
	local server="$1" keys="$2"
	docker exec -i "ld-$server" sh -c '
		install -d -m 700 -o learner -g learner /home/learner/.ssh &&
		cat > /home/learner/.ssh/authorized_keys &&
		chown learner:learner /home/learner/.ssh/authorized_keys &&
		chmod 600 /home/learner/.ssh/authorized_keys' <"$keys"
}

# Files in the workspace are shared with the control node. Give the learner
# there the same user ID as here, so both sides can edit them.
fleet_match_user_id() {
	local uid
	uid="$(id -u)"
	if [ "$uid" = "0" ] || [ "$uid" = "1000" ]; then
		return 0
	fi
	docker exec ld-control sh -c "usermod -u $uid learner && chown -R learner /home/learner" >/dev/null 2>&1 ||
		warn "Couldn't match your user ID on ld-control. If you can't edit files in ~/work there, edit them in $LD_WORKSPACE_DIR instead."
}

# Starts the servers named in the arguments and sets up SSH between them.
fleet_up() {
	local server running has_control=0
	fleet_require_docker
	for server in "$@"; do
		fleet_port "$server" >/dev/null ||
			die "labs/$LD_UNIT/lab.yaml asks for a server called '$server'. The fleet has: $FLEET_SERVERS."
		if [ "$server" = "control" ]; then
			has_control=1
		fi
	done
	running="$(fleet_unit)"
	if [ -n "$running" ] && [ "$running" != "$LD_UNIT" ]; then
		die "The servers are already running for unit $running. Run ./cleanup $running first, then ./start $LD_UNIT."
	fi

	mkdir -p "$FLEET_STATE"
	chmod 700 "$LD_STATE" "$FLEET_STATE"
	printf '%s\n' "$LD_UNIT" >"$FLEET_STATE/unit"
	if [ ! -f "$FLEET_STATE/id_ed25519" ]; then
		ssh-keygen -q -t ed25519 -N '' -C 'learndevops-lab' -f "$FLEET_STATE/id_ed25519"
	fi

	say "Starting the servers: $*"
	if ! docker image inspect "ld-fleet-server:$(fleet_tag)" >/dev/null 2>&1; then
		say "Building the server images first. This takes a few minutes, and happens once."
	fi
	fleet_compose up --detach "$@"

	for server in "$@"; do
		fleet_wait_booted "$server"
	done

	cp "$FLEET_STATE/id_ed25519.pub" "$FLEET_STATE/authorized_keys"
	if [ "$has_control" = 1 ]; then
		fleet_match_user_id
		# The control node gets its own key, so it can reach the other servers.
		on control 'test -f ~/.ssh/id_ed25519 || { mkdir -p -m 700 ~/.ssh && ssh-keygen -q -t ed25519 -N "" -C learner@ld-control -f ~/.ssh/id_ed25519; }'
		on control 'cat ~/.ssh/id_ed25519.pub' >>"$FLEET_STATE/authorized_keys"
	fi
	for server in "$@"; do
		fleet_install_keys "$server" "$FLEET_STATE/authorized_keys"
	done

	fleet_write_ssh_config "$@"
	# shellcheck disable=SC2034 # printed by lab_start
	FLEET_SSH_HINT="ssh ld-$1"
	fleet_link_ssh_config "$1"
	for server in "$@"; do
		fleet_wait_ssh "$server"
	done
}

# Stops and removes the servers, their network and their volumes.
fleet_down() {
	local running
	fleet_require_docker
	running="$(fleet_unit)"
	if [ -n "$running" ] && [ "$running" != "$LD_UNIT" ]; then
		warn "The servers are running for unit $running, not $LD_UNIT, so they were left alone. Run ./cleanup $running to remove them."
		return 0
	fi
	fleet_compose down --volumes --remove-orphans
	rm -f "$FLEET_STATE/unit" "$FLEET_STATE/known_hosts" "$FLEET_STATE/authorized_keys"
}
