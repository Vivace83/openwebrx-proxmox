# OpenWebRX community script: work and test log

Target: community-scripts **DevScripts** repo (new scripts start there, not ProxmoxVE).
Files: `ct/openwebrx.sh`, `install/openwebrx-install.sh`, `json/openwebrx.json`.

## Decisions

| Date | Decision | Why |
|---|---|---|
| 2026-12-16 | Offer both variants, chosen at install (`var_owrx_variant` = `plus` / `original`, default asks, then plus) | OpenWebRX+ is the better build but has ~670 stars; the original (jketterl) has ~1.3k and meets the 1,000-star rule |
| 2026-12-16 | JSON points at the original repo (jketterl) | Eligibility is judged on that repo |
| 2026-12-16 | ~~Default Debian 12~~ → **Default Debian 13**; original variant forced to 12 | Tested: Debian 12 librtlsdr 0.6.0 can't drive the RTL-SDR Blog V4; Debian 13 ships 2.0.2 and detects it |
| 2026-12-16 | Variant prompt moved from install script to ct script (host side) | So the Debian version can follow the variant; also avoids the in-container TTY question |
| 2026-12-16 | Bind whole `/dev/bus/usb` + `c 189:*` | Survives replug and device renumbering; framework's built-in USB passthrough only covers serial devices on privileged CTs |
| 2026-12-16 | Unprivileged CT + host udev rule (MODE 0666) for RTL-SDR | Avoids a privileged container |
| 2026-12-16 | Admin user created non-interactively, random password in `~/openwebrx.creds` | Follows community-scripts conventions |

## Open questions / reviewer risks

- [ ] Host-side changes in the ct script (DVB blacklist, udev rule, appending to the CT config). Not covered in the contributor guide; reviewers may want this moved to a JSON note instead.
- [x] ~~`prompt_select` inside `lxc-attach`~~: moved to host side. Still to test: does the host-side prompt show before the settings menu?
- [ ] Does the openwebrx package raise a debconf prompt for an admin password under `$STD apt install`?
- [ ] Is `openwebrx admin --noninteractive adduser` with `OWRX_PASSWORD` correct for both variants?
- [ ] Does a selfhst `openwebrx.webp` logo exist? If not, find another logo URL.
- [ ] Original repo "official releases" requirement: check GitHub releases on jketterl/openwebrx.
- [ ] `config_path`: confirm `/var/lib/openwebrx/settings.json` is where settings land.
- [ ] Incus: script assumes `pct`; `platforms` is `["pve"]` only.

## Safe testing procedure

1. Back up the host config the script touches:
   `mkdir -p /root/owrx-backup && cp -a /etc/modprobe.d /etc/udev/rules.d /root/owrx-backup/`
2. First pass with **no host changes**: `var_sdr_usb=no`. This tests only the container build and install.
3. Run from a local copy on the host (no push needed): copy the folder to `/root/openwebrx-proxmox`, then
   `COMMUNITY_SCRIPTS_ROOT=/root/openwebrx-proxmox dev_mode=keep,logs bash /root/openwebrx-proxmox/ct/openwebrx.sh`
   (`keep` keeps a failed CT for inspection; `logs` writes to `/var/log/community-scripts/`.) Unverified: does the install script also load from the local root? Check the `dev_mode` context printout.
4. Pick an unused CTID and plain local storage; leave Frigate/other CTs alone.
5. Second pass with `var_sdr_usb=yes` once step 2 works.
6. Rollback of host changes:
   ```bash
   rm -f /etc/modprobe.d/blacklist-rtlsdr.conf /etc/udev/rules.d/99-rtlsdr.rules
   udevadm control --reload-rules && udevadm trigger
   modprobe dvb_usb_rtl28xxu   # only if you want the DVB driver back
   pct destroy <CTID> --purge
   ```

## How to test from your fork

1. Fork `community-scripts/DevScripts`, add the three files on a branch, push.
2. On the Proxmox host shell:
   ```bash
   COMMUNITY_SCRIPTS_URL="https://raw.githubusercontent.com/<you>/DevScripts/<branch>" \
     bash -c "$(curl -fsSL https://raw.githubusercontent.com/<you>/DevScripts/<branch>/ct/openwebrx.sh)"
   ```
3. Unattended run (no prompts):
   ```bash
   var_owrx_variant=plus var_owrx_admin=admin mode=default \
   COMMUNITY_SCRIPTS_URL="..." bash -c "$(curl -fsSL .../ct/openwebrx.sh)"
   ```

## Test matrix

Hardware: RTL-SDR (USB 0bda:2838).

| # | Test | Variant | Debian | Result | Notes |
|---|---|---|---|---|---|
| 1 | Fresh install, interactive, pick OWRX+ | plus | 12 | | |
| 2 | Fresh install, interactive, pick original | original | 12 | | |
| 3 | Install with `var_owrx_variant=plus` (no variant prompt) | plus | 12 | PASS | install step slow (several min, silent) |
| 4 | OWRX+ on Debian 13 (`var_version=13`) | plus | 13 | PASS | CT 105 |
| 5 | Original on Debian 13 fails cleanly with message | original | 13 | | |
| 6 | Web UI loads on :8073, admin login from creds file works | both | | | |
| 7 | RTL-SDR visible in CT (`lsusb`, `rtl_test` with service stopped) | plus | 13 | PASS | unprivileged CT; needs `apt install rtl-sdr usbutils` to test |
| 8 | SDR receives audio in the web UI | both | | | |
| 9 | Unplug/replug dongle, still works after service restart | both | | | |
| 10 | Host reboot: DVB driver stays blacklisted, CT sees SDR | both | | | |
| 11 | `var_sdr_usb=no`: no host changes, CT config untouched | plus | 12 | | |
| 12 | Update: run ct script inside CT / `update` command | both | | | |
| 14 | `rtl_test` in CT reports "RTL-SDR Blog V4 Detected"; HF tunes without direct sampling | plus | 13 | PASS (detect) | librtlsdr 2.0.2-2+b1. Debian 12 = 0.6.0-4 → no V4. HF not yet tried |
| 13 | Re-run on host that already has blacklist + udev rule (no duplicates) | plus | 12 | | |

## Session log

### 2026-12-16
- Checked community-scripts rules: DevScripts first; needs ct/ + install/ + json/; 1,000+ stars, 6+ months, maintained, official releases, no Docker.
- Found OWRX+ ~670 stars, original ~1.3k. Chose install-time choice.
- Confirmed repos: OWRX+ flat repo `https://luarvique.github.io/ppa/<bookworm|trixie> ./` (don't add the original repo alongside it on 12/13). Original: `https://repo.openwebrx.de/debian/ experimental main` (Bookworm, experimental).
- Drafted all three files. Nothing run on hardware yet.
- Host `homie` (PVE kernel 7.0.14-28-pve): manual setup done before the script existed. `blacklist-rtlsdr.conf` and `99-rtlsdr.rules` (0bda:2838) are already in place, so the script's "already exists" checks will be exercised (test #13). Host backup taken after these changes.
- `lsusb` on host showed **no RTL-SDR**, only root hubs. Dongle not plugged in or not detected; check before USB tests.
- Plugged in: host sees `Bus 005 Device 002: ID 0bda:2838`, dmesg Product **"Blog V4"**, Manufacturer RTLSDRBlog. Udev rule ID matches.
- Test #1/#3 run (OWRX+, Debian 12, `var_owrx_variant=plus`, from GitHub `Vivace83/openwebrx-proxmox` main): CT IP 192.168.68.116. Container build, network and OS update OK. "Installing OpenWebRX (plus)" step took several minutes with no output but **completed**: slow package download, not a hang. Checks pending.
- Debian 12 CT checks: service active, creds file present, **librtlsdr0 0.6.0-4** (too old for V4). `lsusb` and `rtl_test` aren't in the CT by default.
- Test #4 (OWRX+, Debian 13, CT 105): install completed, service active, creds file written (admin + random password), **librtlsdr0 2.0.2-2+b1** from trixie/main, which is new enough for V4. After `apt install rtl-sdr usbutils`: lsusb shows 0bda:2838, `rtl_test -t` → "RTL-SDR Blog V4 Detected", R828D tuner (the "No E4000 tuner" line is normal).
- Changed: default Debian 13, variant prompt on host, original forced to Debian 12, JSON note about V4. **Needs push + retest (#1 interactive).**
- **V4 driver issue:** the V4 (R828D tuner) needs librtlsdr 2.0.0+ (or the rtl-sdr-blog fork). Debian 12's librtlsdr is older. Debian 13 may ship 2.0.x; to verify in the CT with `apt policy librtlsdr0` and `rtl_test` ("RTL-SDR Blog V4 Detected"). This may make Debian 13 the better default for OWRX+, and the original (Bookworm only) needs a driver workaround.
