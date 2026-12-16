#!/usr/bin/env bash
_CS_DEFAULT_URL="https://raw.githubusercontent.com/community-scripts/DevScripts/main"
_cs_boot="${COMMUNITY_SCRIPTS_CORE_DIR:-$(dirname "${BASH_SOURCE[0]}")/../../core}/core/build.func"
source "$_cs_boot" 2>/dev/null || source <(curl -fsSL "${COMMUNITY_SCRIPTS_CORE_URL:-https://raw.githubusercontent.com/community-scripts/core/main}/core/build.func")
# Copyright (c) 2021-2026 community-scripts ORG
# Author: Vernon
# License: MIT | https://github.com/community-scripts/ProxmoxVE/raw/main/LICENSE
# Source: https://www.openwebrx.de/ | https://luarvique.github.io/ppa/

APP="OpenWebRX"
var_tags="${var_tags:-sdr;radio}"
var_cpu="${var_cpu:-2}"
var_ram="${var_ram:-1024}"
var_disk="${var_disk:-6}"
var_os="${var_os:-debian}"
# Debian 13 for OpenWebRX+ (librtlsdr 2.x, needed for RTL-SDR Blog V4).
# The original OpenWebRX only ships Bookworm packages, so it is forced to 12 below.
var_version="${var_version:-13}"
#var_arm64="${var_arm64:-no}" # unset = ask the user; set yes/no only when verified
var_unprivileged="${var_unprivileged:-1}"

# App settings (read by install/openwebrx-install.sh)
#   var_owrx_variant: plus | original   (empty = ask during install)
#   var_owrx_admin:   admin username    (default: admin)
#   var_sdr_usb:      yes | no          pass the host USB bus into the container
export var_owrx_variant="${var_owrx_variant:-}"
export var_owrx_admin="${var_owrx_admin:-}"
var_sdr_usb="${var_sdr_usb:-yes}"

header_info "$APP"
variables
color
catch_errors

function update_script() {
  header_info
  check_container_storage
  check_container_resources

  if ! dpkg -s openwebrx >/dev/null 2>&1; then
    msg_error "No ${APP} Installation Found!"
    exit
  fi

  msg_info "Updating ${APP}"
  apt_update_safe
  $STD apt upgrade -y
  systemctl restart openwebrx
  msg_ok "Updated successfully!"
  exit
}

# Pick the variant on the host (not during updates inside the CT), so the
# Debian version can follow it.
if command -v pct >/dev/null 2>&1; then
  if [[ -z "$var_owrx_variant" ]]; then
    choice=$(prompt_select "Which OpenWebRX do you want to install?" 1 60 \
      "OpenWebRX+ (fork, Debian 13, supports RTL-SDR Blog V4)" \
      "OpenWebRX (original, Debian 12 experimental packages, no V4 support)")
    [[ "$choice" == OpenWebRX+* ]] && var_owrx_variant="plus" || var_owrx_variant="original"
    export var_owrx_variant
  fi
  if [[ "$var_owrx_variant" == "original" && "$var_version" != "12" ]]; then
    msg_warn "Original OpenWebRX only has Debian 12 packages - using Debian 12"
    var_version="12"
  fi
fi

start
build_container

# SDR USB passthrough: bind the whole USB bus so a replugged dongle keeps working.
if [[ "$var_sdr_usb" == "yes" ]] && command -v pct >/dev/null 2>&1; then
  msg_info "Configuring SDR USB passthrough"
  cat <<EOF >>"/etc/pve/lxc/${CTID}.conf"
lxc.cgroup2.devices.allow: c 189:* rwm
lxc.mount.entry: /dev/bus/usb dev/bus/usb none bind,optional,create=dir
EOF
  # RTL-SDR: stop the host DVB driver claiming the dongle, and let an
  # unprivileged container open it.
  if [[ ! -f /etc/modprobe.d/blacklist-rtlsdr.conf ]]; then
    echo "blacklist dvb_usb_rtl28xxu" >/etc/modprobe.d/blacklist-rtlsdr.conf
    rmmod dvb_usb_rtl28xxu 2>/dev/null || true
  fi
  if [[ ! -f /etc/udev/rules.d/99-rtlsdr.rules ]]; then
    echo 'SUBSYSTEM=="usb", ATTRS{idVendor}=="0bda", ATTRS{idProduct}=="2838", MODE="0666"' >/etc/udev/rules.d/99-rtlsdr.rules
    udevadm control --reload-rules && udevadm trigger
  fi
  pct reboot "$CTID" >/dev/null
  msg_ok "Configured SDR USB passthrough"
fi

description

msg_ok "Completed successfully!\n"
echo -e "${CREATING}${GN}${APP} setup has been successfully initialized!${CL}"
echo -e "${INFO}${YW}Access it using the following URL:${CL}"
echo -e "${GATEWAY}${BGN}http://${IP}:8073${CL}"
echo -e "${INFO}${YW}Admin credentials: ~/openwebrx.creds inside the container${CL}"
