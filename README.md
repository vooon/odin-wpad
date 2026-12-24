# odin-wpad

Source of `wpad` for [Odin OS](https://github.com/vooon/odin-os): hostapd and
wpa_supplicant built as one program, with OpenWrt's ubus and ucode
interfaces. Odin OS runs procd, ubus and ucode, so access point and client
mode are driven from there as one service.

This is not a fork with its own history. `wpad` does not exist as a
separate project: it is OpenWrt's `package/network/services/hostapd`, that
is upstream [hostap](https://w1.fi/hostap.git) at a pinned commit, OpenWrt's
own sources laid over it, and OpenWrt's patches. This repository holds that
result as a plain source tree, so that our changes are ordinary commits.

## Branches

| Branch | What it is |
| --- | --- |
| `openwrt-<series>` (now `openwrt-25.12`) | One commit per import of an OpenWrt release, made by `import-openwrt.sh`. Nothing of ours. The commit message names the OpenWrt and hostap commits |
| `odin-dev` | The import branch plus our changes; default branch, changes come in as pull requests |

## Layout

- The tree is hostap's, already patched. The ubus and ucode glue comes
  from OpenWrt: `src/ap/ubus.c`, `src/ap/ucode.c`, `src/utils/ucode.c`,
  `wpa_supplicant/ucode.c`.
- `openwrt/` holds what OpenWrt keeps beside the source: its `Makefile`
  (the build recipe to follow), the build configurations
  (`files/*.config`), the ucode scripts (`files/hostapd.uc`,
  `files/wpa_supplicant.uc`) and `files/multicall.c`.
- `import-openwrt.sh` is ours.

## Updating to a newer OpenWrt release

```sh
git checkout odin-dev
./import-openwrt.sh v25.12.8      # commits on openwrt-25.12
git merge openwrt-25.12
```

A new series (`v26.x`) gets a new import branch.

## Licences

hostap is under the BSD licence (`COPYING`). Under which terms OpenWrt's
patches and added sources are is not stated file by file: most carry no
notice of their own. They change a BSD work and are probably meant under
the same terms, while OpenWrt as a whole is distributed under GPL-2.0. So
both texts are carried: `COPYING`, and `openwrt/COPYING.GPL-2.0`.
