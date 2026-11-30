# The multi-machine lab

A small fleet of Linux servers on one computer, for units that need several machines talking to each other: SSH, file transfer, services, scheduled jobs and Ansible. It is specified in section 9.6 of [the spec](../../docs/SPEC.md).

Learners never run these files directly. `./start <unit>` starts the servers a unit asks for, and `./cleanup <unit>` removes them.

## The servers

| Name | Role | SSH port on your computer | Web port on your computer |
| --- | --- | --- | --- |
| `ld-control` | Control node, with Ansible and ansible-lint | 2200 | |
| `ld-web1` | Managed server | 2201 | 8081 |
| `ld-web2` | Managed server | 2202 | 8082 |
| `ld-lb1` | Managed server, for a load balancer | 2203 | 8083 |
| `ld-db1` | Managed server, for a database | 2204 | |

A unit lists the servers it needs in its `lab.yaml`, for example `fleet: [control, web1, web2]`.

## How it works

- Each server is a Docker container built from the `Dockerfile` here, on Ubuntu 26.04 LTS.
- Each one runs **systemd as its first process**, plus **sshd**. Services, `systemctl`, `journalctl`, users and SSH behave as they do on a real server.
- The servers share one private network, `ld-fleet`, and reach each other by name.
- You log in as `learner`, who has `sudo` without a password, like the default user on a cloud server.
- Logins use SSH keys, never passwords. `./start` creates a key for your computer and a separate key on `ld-control`, and installs both on every server.
- Each server creates its own SSH host keys the first time it starts. None are stored in the image.
- The unit's folder, `~/workspace/<unit>/`, appears on `ld-control` as `~/work`. Edit files on either side.
- The other servers keep nothing. `./cleanup` removes them, and the next `./start` gives you new ones.

## Logging in

In a codespace, `./start` adds the server names to your SSH settings, so this works from any terminal:

```sh
ssh ld-control
```

On your own computer, `./start` leaves `~/.ssh/config` alone and prints the command to use:

```sh
ssh -F ~/.learndevops/fleet/ssh_config ld-control
```

From `ld-control`, reach the other servers by name, for example `ssh ld-web1`.

## Where it runs

- **In GitHub Codespaces**, using the Docker that the devcontainer provides. Nothing to install.
- **On your own computer**, with Docker and Docker Compose version 2. On Windows, run the lab commands inside WSL, not Git Bash.

## Networks that block Ubuntu's package servers

The images download packages from `archive.ubuntu.com` when they build. If your network blocks it, or it is down, point the build at a mirror:

```sh
LD_APT_MIRROR=http://azure.archive.ubuntu.com/ubuntu ./start a1
```

Use your organisation's own mirror if it has one. The servers then use the same mirror when you install packages on them.

## Limits and safety

- The servers share your computer's kernel. They are lighter than virtual machines but not identical: kernel modules, reboots and low-level networking need a real virtual machine.
- systemd needs **privileged containers**. A privileged container can change the computer it runs on. That is acceptable on your own computer or codespace. Do not run this lab on a shared machine.
- One unit uses the fleet at a time. `./start` tells you if another unit's servers are still running.

## Not built yet

These parts of spec section 9.6 are left for later:

- `ld-bastion` and the second network, which unit N2 needs for jump hosts.
- The browser terminal on each server and the portal page. In a codespace the built-in terminal does this job.
- Bind mounts for every server's home directory. Only `ld-control` shares the workspace.
- Published multi-architecture images. The images build on the learner's machine for now, which works on both amd64 and arm64 but takes a few minutes the first time.

## Changing the images

Ansible's versions are pinned in `requirements.txt`. The `Labs` workflow builds the images and runs the template lab on every change, both on plain Docker and inside the devcontainer.
