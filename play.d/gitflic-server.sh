#!/bin/sh

PKGNAME=gitflic-server-onpremise
SUPPORTEDARCHES="x86_64 aarch64"
VERSION="$2"
DESCRIPTION="GitFlic self-hosted server (free on-premise build) from the official site"
DESCRIPTION_ru="Локальный сервер GitFlic (бесплатная сборка для развёртывания) с официального сайта"
URL="https://gitflic.ru/"

. $(dirname $0)/common.sh

# official deb repository: https://docs.gitflic.ru/latest/setup/gitflic_app/install/
REPOURL="https://registry.gitflic.ru/company/gitflic/package/-/deb"

if [ "$VERSION" = "*" ] ; then
    VERSION="$(get_deb_repo_latest_version "$REPOURL/dists/main/stable/binary-all/Packages.gz" "$PKGNAME")"
    [ -n "$VERSION" ] || fatal "Can't get the latest version of $PKGNAME."
fi

PKGURL="$REPOURL/pool/main/stable/${PKGNAME}_${VERSION}_all.deb"

install_pkgurl || exit

cat <<EOF

GitFlic server is installed, but it needs some setup before the first start.
Requirements: PostgreSQL with pgcrypto and pg_trgm extensions, Redis >= 6.2 (or Valkey/KeyDB).

1. Create the database (as postgres user, set your own password):
   CREATE USER gitflic WITH PASSWORD 'gitflic';
   CREATE DATABASE gitflic WITH OWNER gitflic;
   \c gitflic
   CREATE EXTENSION pgcrypto;
   CREATE EXTENSION pg_trgm;

2. Create the SSH server key and the RSA key pair:
   ssh-keygen -q -t ed25519 -N '' -m PEM -f /opt/gitflic/cert/key.pem
   openssl genpkey -algorithm RSA -out /opt/gitflic/cert/private_key.pem -pkeyopt rsa_keygen_bits:2048
   openssl rsa -pubout -in /opt/gitflic/cert/private_key.pem -out /opt/gitflic/cert/public_key.pem
   chown -R gitflic:gitflic /opt/gitflic/cert

3. Edit /etc/gitflic/application.properties
   (see https://docs.gitflic.ru/latest/setup/gitflic_app/app_prop/):
   gitflic.base.url=http://<host>:8080
   gitflic.transport.url=http://<host>:8080
   server.address=0.0.0.0 (or keep 127.0.0.1 behind a reverse proxy)
   spring.datasource.url=jdbc:postgresql://127.0.0.1/gitflic and the password
   Do not remove spring.mail.* lines: without spring.mail.host the server hangs on start.

4. Start the service (the first start takes about 1.5 minutes, at least 4 GB RAM is recommended):
   serv gitflic-server on

5. Log in as adminuser@admin.local with password qwerty123 and change the password.
EOF
