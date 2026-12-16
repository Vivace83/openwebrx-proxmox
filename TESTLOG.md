# OpenWebRX community script: work and test log

Target: community-scripts **DevScripts** repo (new scripts start there, not ProxmoxVE).
Files: `ct/openwebrx.sh`, `install/openwebrx-install.sh`, `json/openwebrx.json`.

## Decisions

| Date | Decision | Why |
|---|---|---|
| 2026-12-16 | Offer both variants, chosen at install (`var_owrx_variant` = `plus` / `original`, default asks, then plus) | OpenWebRX+ is the better build but has ~670 stars; the original (jketterl) has ~1.3k and meets the 1,000-star rule |
| 2026-12-16 | JSON points at the original repo (jketterl) | Eligibility is judged on that repo |
| 2026-12-16 | Default Debian 12, not 13 | Original only has experimental Bookworm packages; OWRX+ works on 12 and 13 |
| 2026-12-16 | Bind whole `/dev/bus/usb` + `c 189:*` | Survives replug and device renumbering; framework's built-in USB passthrough only covers serial devices on privileged CTs |
| 2026-12-16 | Unprivileged CT + host udev rule (MODE 0666) for RTL-SDR | Avoids a privileged container |
| 2026-12-16 | Admin user created non-interactively, random password in `~/openwebrx.creds` | Follows community-scripts conventions |

## Open questions / reviewer risks

- [ ] Host-side changes in the ct script (DVB blacklist, udev rule, appending to the CT config). Not covered in the contributor guide; reviewers may want this moved to a JSON note instead.
- [ ] Does `prompt_select` show inside `lxc-attach` during install, or does it fall back to the default silently?
- [ ] Does the openwebrx package raise a debconf prompt for an admin password under `$STD apt install`?
- [ ] Is `openwebrx admin --noninteractive adduser` with `OWRX_PASSWORD` correct for both variants?
- [ ] Does a selfhst `openwebrx.webp` logo exist? If not, find another logo URL.
- [ ] Original repo "official releases" requirement: check GitHub releases on jketterl/openwebrx.
- [ ] `config_path`: confirm `/var/lib/openwebrx/settings.json` is where settings land.
- [ ] Incus: script assumes `pct`; `platforms` is `["pve"]` only.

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
| 3 | Unattended install (`var_owrx_variant=plus`) | plus | 12 | | |
| 4 | OWRX+ on Debian 13 (`var_version=13`) | plus | 13 | | |
| 5 | Original on Debian 13 fails cleanly with message | original | 13 | | |
| 6 | Web UI loads on :8073, admin login from creds file works | both | | | |
| 7 | RTL-SDR visible in CT (`lsusb`, `rtl_test` with service stopped) | both | | | |
| 8 | SDR receives audio in the web UI | both | | | |
| 9 | Unplug/replug dongle, still works after service restart | both | | | |
| 10 | Host reboot: DVB driver stays blacklisted, CT sees SDR | both | | | |
| 11 | `var_sdr_usb=no`: no host changes, CT config untouched | plus | 12 | | |
| 12 | Update: run ct script inside CT / `update` command | both | | | |
| 13 | Re-run on host that already has blacklist + udev rule (no duplicates) | plus | 12 | | |

## Session log

### 2026-12-16
- Checked community-scripts rules: DevScripts first; needs ct/ + install/ + json/; 1,000+ stars, 6+ months, maintained, official releases, no Docker.
- Found OWRX+ ~670 stars, original ~1.3k. Chose install-time choice.
- Confirmed repos: OWRX+ flat repo `https://luarvique.github.io/ppa/<bookworm|trixie> ./` (don't add the original repo alongside it on 12/13). Original: `https://repo.openwebrx.de/debian/ experimental main` (Bookworm, experimental).
- Drafted all three files. Nothing run on hardware yet.
