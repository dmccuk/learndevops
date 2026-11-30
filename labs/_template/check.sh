# shellcheck shell=bash
# Required. One check line per criterion:
#
#   check "What must be true" "What to try if it isn't" command [args...]
#
# It runs from the learner's workspace. The solution must pass every line and
# the starter files must fail at least one.

check "inventory.ini lists ld-web1" \
	"Add ld-web1 on a line of its own in inventory.ini." \
	grep -qx 'ld-web1' inventory.ini

check "ld-web1 has hello.txt in your home directory" \
	"From ld-control, run: ssh ld-web1 'echo hello > hello.txt'" \
	on web1 'test -f ~/hello.txt'

check "Ansible reaches ld-web1 from the control node" \
	"On ld-control, run: cd ~/work && ansible -i inventory.ini all -m ansible.builtin.ping" \
	on control 'cd ~/work && ansible -i inventory.ini all -m ansible.builtin.ping -o | grep -q SUCCESS'

check "Ansible created /etc/ld-template on ld-web1 as root" \
	"Use --become so the command runs as root." \
	on web1 'test -f /etc/ld-template'
