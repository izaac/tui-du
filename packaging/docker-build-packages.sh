#!/bin/bash
# Runs inside Ubuntu 20.04 (glibc 2.31) from packaging/build-linux-packages.sh.
# Installs Alire and its GNAT toolchain, builds bin/tui_du --release, verifies
# the static libgnat linkage, then builds deb, rpm, Slackware tgz and tarball.
set -euxo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
   ca-certificates curl unzip build-essential git xz-utils \
   dpkg-dev rpm ruby ruby-dev

# alr 2.1.1 needs GLIBC_2.34 and cannot run on Ubuntu 20.04; 2.0.2 needs
# only GLIBC_2.28.
curl -fsSL \
   https://github.com/alire-project/alire/releases/download/v2.0.2/alr-2.0.2-bin-x86_64-linux.zip \
   -o /tmp/alr.zip
unzip -q /tmp/alr.zip -d /tmp/alr-dist
install -m 755 /tmp/alr-dist/bin/alr /usr/local/bin/alr
alr -n toolchain --select gnat_native gprbuild

cd /work/tui-du
alr -n build --release

if ldd bin/tui_du | grep -q libgnat; then
   echo "libgnat is dynamically linked" >&2
   exit 1
fi
echo "glibc symbol versions used (max):"
objdump -T bin/tui_du | grep -oE 'GLIBC_[0-9.]+' | sort -uV | tail -n 5

gem install fpm --no-document
chmod +x packaging/package.sh
version=$(sed -n 's/^version = "\([0-9.]*\).*"/\1/p' alire.toml)
for fmt in deb rpm slackware tarball; do
   sh packaging/package.sh "$version" amd64 "$fmt"
done

if [ -n "${OWNER:-}" ]; then
   chown -R "$OWNER" /work/tui-du
fi
