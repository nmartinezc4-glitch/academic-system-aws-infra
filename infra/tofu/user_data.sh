#!/bin/bash
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

FP_ESPERADA="9DC858229FC7DD38854AE2D88D81803C0EBFCD88"
DOCKER_VER="5:29.10.1-1~ubuntu.26.04~resolute"
CONTAINERD_VER="2.4.2-4~ubuntu.26.04~resolute"
BUILDX_VER="0.39.1-1~ubuntu.26.04~resolute"
COMPOSE_VER="5.8.1-1~ubuntu.26.04~resolute"

apt-get update
apt-get install -y ca-certificates curl gnupg

install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc

FP=$(gpg --show-keys --with-colons /etc/apt/keyrings/docker.asc | awk -F: '/^fpr:/ {print $10; exit}')
if [ "$FP" != "$FP_ESPERADA" ]; then
  echo "La huella de la llave de Docker no coincide: $FP" >&2
  exit 1
fi

CODENAME=$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
cat > /etc/apt/sources.list.d/docker.sources <<SOURCES
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $CODENAME
Components: stable
Architectures: amd64
Signed-By: /etc/apt/keyrings/docker.asc
SOURCES

apt-get update
apt-get install -y "docker-ce=$DOCKER_VER" "docker-ce-cli=$DOCKER_VER" \
  "containerd.io=$CONTAINERD_VER" "docker-buildx-plugin=$BUILDX_VER" \
  "docker-compose-plugin=$COMPOSE_VER"

apt-mark hold docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
apt-get install -y amazon-ecr-credential-helper

TOKEN=$(curl -fsS -X PUT -H "X-aws-ec2-metadata-token-ttl-seconds: 60" http://169.254.169.254/latest/api/token)
ACC=$(curl -fsS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/dynamic/instance-identity/document | grep accountId | tr -dc '0-9')
[ "${#ACC}" -eq 12 ] || { echo "No se obtuvo la cuenta" >&2; exit 1; }

install -d -m 700 /root/.docker
printf '{"credHelpers": {"%s.dkr.ecr.us-east-1.amazonaws.com": "ecr-login"}}\n' "$ACC" > /root/.docker/config.json
install -d -m 755 /opt/sistema-academico
