#!/usr/bin/env bash

# Copyright (c) 2021-2026 community-scripts ORG
# Author: Vernon
# License: MIT | https://github.com/community-scripts/ProxmoxVE/raw/main/LICENSE
# Source: https://www.openwebrx.de/ | https://luarvique.github.io/ppa/

source /dev/stdin <<<"$FUNCTIONS_FILE_PATH"
color
verb_ip6
catch_errors
setting_up_container
network_check
update_os

# Variant is chosen in ct/openwebrx.sh; default to OpenWebRX+ if it is missing.
var_owrx_variant="${var_owrx_variant:-plus}"
var_owrx_admin="${var_owrx_admin:-admin}"

CODENAME="$(. /etc/os-release && echo "$VERSION_CODENAME")"

if [[ "$var_owrx_variant" == "plus" ]]; then
  setup_deb822_repo \
    "openwebrx-plus" \
    "https://luarvique.github.io/ppa/openwebrx-plus.gpg" \
    "https://luarvique.github.io/ppa/${CODENAME}" \
    "./"
else
  if [[ "$CODENAME" != "bookworm" ]]; then
    msg_error "The original OpenWebRX only has packages for Debian 12 (Bookworm)."
    exit 1
  fi
  setup_deb822_repo \
    "openwebrx" \
    "https://repo.openwebrx.de/openwebrx.gpg" \
    "https://repo.openwebrx.de/debian/" \
    "experimental" \
    "main"
fi

msg_info "Installing OpenWebRX (${var_owrx_variant})"
$STD apt install -y openwebrx
msg_ok "Installed OpenWebRX (${var_owrx_variant})"

msg_info "Creating admin user"
ADMIN_PASS=$(random_password 16)
if ! openwebrx admin --silent hasuser "$var_owrx_admin"; then
  export OWRX_PASSWORD="$ADMIN_PASS"
  $STD openwebrx admin --noninteractive adduser "$var_owrx_admin"
  unset OWRX_PASSWORD
fi
cat <<EOF >~/openwebrx.creds
OpenWebRX (${var_owrx_variant})
Username: ${var_owrx_admin}
Password: ${ADMIN_PASS}
EOF
msg_ok "Created admin user"

systemctl enable -q --now openwebrx

motd_ssh
customize
cleanup_lxc
