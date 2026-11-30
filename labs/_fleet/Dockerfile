# syntax=docker/dockerfile:1
# Server images for the multi-machine lab (spec section 9.6).
#
#   server:  a small Ubuntu server running systemd and sshd
#   control: the same, plus Ansible
#
# Each container runs systemd as its first process, so services, systemctl,
# journalctl, users and SSH behave as they do on a real server.

FROM ubuntu:26.04 AS server

ENV container=docker
ARG DEBIAN_FRONTEND=noninteractive

# Retry downloads, and stop if the package lists can't be fetched.
RUN echo 'Acquire::Retries "5";' > /etc/apt/apt.conf.d/80-learndevops \
	&& echo 'APT::Update::Error-Mode "any";' >> /etc/apt/apt.conf.d/80-learndevops

# Optional: fetch packages from a mirror, for networks that can't reach
# Ubuntu's own servers. Set LD_APT_MIRROR before ./start, for example:
#   LD_APT_MIRROR=http://azure.archive.ubuntu.com/ubuntu ./start a1
ARG APT_MIRROR=""
RUN if [ -n "$APT_MIRROR" ]; then \
		sed -i -E "s#https?://(archive|security)[.]ubuntu[.]com/ubuntu/?#$APT_MIRROR/#g" /etc/apt/sources.list.d/ubuntu.sources; \
	fi

RUN apt-get update \
	&& apt-get install -y --no-install-recommends \
		ca-certificates \
		cron \
		curl \
		dbus \
		iproute2 \
		iputils-ping \
		less \
		nano \
		openssh-server \
		procps \
		python3 \
		python3-apt \
		rsync \
		sudo \
		systemd \
		systemd-sysv \
		vim-tiny \
	&& rm -rf /var/lib/apt/lists/* \
	&& rm -f /etc/ssh/ssh_host_*

# One account for the learner, with sudo and key-only SSH, like the default
# user on a cloud server. ./start installs the keys.
RUN if id ubuntu >/dev/null 2>&1; then userdel --remove ubuntu; fi \
	&& useradd --create-home --uid 1000 --shell /bin/bash learner \
	&& echo 'learner ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/learner \
	&& chmod 440 /etc/sudoers.d/learner \
	&& printf '%s\n' 'PasswordAuthentication no' 'PermitRootLogin no' > /etc/ssh/sshd_config.d/10-learndevops.conf

COPY ld-hostkeys.service /etc/systemd/system/ld-hostkeys.service

# Turn off units that have nothing to do in a container, and the timers that
# lock the package manager in the background.
RUN systemctl enable ld-hostkeys.service \
	&& systemctl mask \
		apt-daily.timer \
		apt-daily-upgrade.timer \
		console-getty.service \
		getty.target \
		motd-news.timer \
		systemd-firstboot.service

# systemd shuts down cleanly on this signal.
STOPSIGNAL SIGRTMIN+3
CMD ["/sbin/init"]

FROM server AS control

COPY requirements.txt /opt/ansible-requirements.txt

RUN apt-get update \
	&& apt-get install -y --no-install-recommends git python3-venv \
	&& rm -rf /var/lib/apt/lists/* \
	&& python3 -m venv /opt/ansible \
	&& /opt/ansible/bin/pip install --no-cache-dir --requirement /opt/ansible-requirements.txt \
	&& ln -s /opt/ansible/bin/ansible* /usr/local/bin/ \
	&& install -d -o learner -g learner /home/learner/work
