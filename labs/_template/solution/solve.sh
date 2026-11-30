# shellcheck shell=bash
# Optional. The commands a learner would type, for work that isn't a file in
# the workspace. CI runs this after copying the other solution files in.

on control "ssh -o StrictHostKeyChecking=accept-new ld-web1 'echo hello > hello.txt'"
on control 'cd ~/work && ansible -i inventory.ini all --become -m ansible.builtin.command -a "touch /etc/ld-template"'
