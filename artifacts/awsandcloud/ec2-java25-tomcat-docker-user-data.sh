#!/bin/bash
set -Eeuo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "This user-data script must run as root." >&2
  exit 1
fi

if [[ ! -r /etc/os-release ]]; then
  echo "Cannot determine the operating system." >&2
  exit 1
fi

# shellcheck disable=SC1091
source /etc/os-release
if [[ "${ID:-}" != "amzn" || "${VERSION_ID:-}" != "2023" ]]; then
  echo "This script supports Amazon Linux 2023 only." >&2
  exit 1
fi

TOMCAT_VERSION="${TOMCAT_VERSION:-10.1.42}"
if [[ ! "$TOMCAT_VERSION" =~ ^10\.1\.[0-9]+$ ]]; then
  echo "TOMCAT_VERSION must be a Tomcat 10.1.x release (for example, 10.1.42)." >&2
  exit 1
fi
TOMCAT_ARCHIVE="apache-tomcat-${TOMCAT_VERSION}.tar.gz"
TOMCAT_URL="https://archive.apache.org/dist/tomcat/tomcat-10/v${TOMCAT_VERSION}/bin/${TOMCAT_ARCHIVE}"
INSTALL_DIR="/opt/apache-tomcat-${TOMCAT_VERSION}"

dnf install -y java-25-amazon-corretto-devel docker curl tar gzip shadow-utils

if ! id tomcat >/dev/null 2>&1; then
  useradd --system --home-dir /opt/tomcat --shell /sbin/nologin tomcat
fi

temporary_dir="$(mktemp -d)"
trap 'rm -rf "$temporary_dir"' EXIT
curl --fail --location --silent --show-error --retry 5 \
  "${TOMCAT_URL}" \
  --output "${temporary_dir}/${TOMCAT_ARCHIVE}"
checksum_text="$(curl --fail --location --silent --show-error --retry 5 \
  "${TOMCAT_URL}.sha512")"
expected_checksum="$(printf '%s\n' "$checksum_text" | tr -cs '[:xdigit:]' '\n' \
  | awk 'length($0) == 128 { print; exit }')"
if [[ ! "$expected_checksum" =~ ^[[:xdigit:]]{128}$ ]]; then
  echo "Could not read a valid SHA-512 checksum for ${TOMCAT_ARCHIVE}." >&2
  exit 1
fi
printf '%s  %s\n' "$expected_checksum" "${temporary_dir}/${TOMCAT_ARCHIVE}" \
  | sha512sum --check --status

tar -xzf "${temporary_dir}/${TOMCAT_ARCHIVE}" -C /opt
ln -sfn "$INSTALL_DIR" /opt/tomcat
chown -R tomcat:tomcat "$INSTALL_DIR"
chmod -R u=rwX,g=rX,o= "$INSTALL_DIR"

java_home="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
cat > /etc/systemd/system/tomcat.service <<SERVICE
[Unit]
Description=Apache Tomcat 10.1
After=network.target

[Service]
Type=simple
User=tomcat
Group=tomcat
Environment="JAVA_HOME=${java_home}"
Environment="CATALINA_HOME=/opt/tomcat"
Environment="CATALINA_BASE=/opt/tomcat"
ExecStart=/opt/tomcat/bin/catalina.sh run
Restart=on-failure
RestartSec=5
SuccessExitStatus=143
UMask=0027

[Install]
WantedBy=multi-user.target
SERVICE

systemctl enable --now docker
systemctl daemon-reload
systemctl enable --now tomcat

echo "Installed Java 25, Docker, and Apache Tomcat ${TOMCAT_VERSION}."
