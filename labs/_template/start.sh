# shellcheck shell=bash
# Optional. Runs after the workspace and the servers are ready, to build the
# unit's starting state. It runs every time ./start does, so it must be safe
# to run twice.
#
# Helpers: on <server> '<command>' and on_root <server> '<command>'.

on_root web1 'echo "Welcome to the template lab." > /etc/motd'
