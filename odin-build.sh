#!/bin/sh
# SPDX-License-Identifier: BSD-3-Clause
#
# Build wpad, hostapd_cli and wpa_cli the way OpenWrt's Makefile does
# (openwrt/Makefile, "Build/Compile/wpad"), for a build system that is not
# OpenWrt's. The caller provides the cross tools and flags:
#
#   CC, AR             cross compiler and archiver (AR should be gcc-ar)
#   CFLAGS, LDFLAGS    target flags; the include path of libnl-tiny
#                      (-I.../usr/include/libnl-tiny) belongs in CFLAGS
#   WPAD_VARIANT       OpenWrt configuration to use: basic (default), mini, full
#   WPAD_OPTS          extra make variables, e.g. "CONFIG_IEEE80211AX=y"
#   JOBS               parallel jobs (default 1)
#
# TLS library: mbedTLS. Needs libubox, ubus, ucode, udebug, libnl-tiny and
# mbedTLS in the compiler's search paths. Results: ./wpad,
# hostapd/hostapd_cli, wpa_supplicant/wpa_cli.

set -eu

cd "$(dirname "$0")"
top=$PWD
variant=${WPAD_VARIANT:-basic}
: "${CC:?set CC}" "${AR:?set AR}"

cp "openwrt/files/hostapd-$variant.config" hostapd/.config
cp "openwrt/files/wpa_supplicant-$variant.config" wpa_supplicant/.config

opts="CONFIG_ACS=y CONFIG_DRIVER_NL80211=y CONFIG_LIBNL_TINY=y CONFIG_IEEE80211AC=y \
CONFIG_UCODE=y CONFIG_APUP=y CONFIG_TLS=mbedtls CONFIG_SAE=y NEED_RFKILL=y"
[ "$variant" = mini ] || opts="$opts CONFIG_OWE=y"
opts="$opts ${WPAD_OPTS:-}"

base_cflags="-I$top/src/crypto ${CFLAGS:-} -DCONFIG_LIBNL20 -D_GNU_SOURCE"
tls_libs="-lmbedcrypto -lmbedx509 -lmbedtls"
libs="${LDFLAGS:-} $tls_libs -lubox -lubus -lblobmsg_json -lucode -lm -lnl-tiny -ludebug"

# $1 directory, rest: make arguments. CFLAGS goes in through the
# environment so that the Makefiles can add to it.
run() {
	dir=$1
	shift
	# shellcheck disable=SC2086 # the option lists are meant to be split
	CFLAGS="$base_cflags" make -C "$dir" CC="$CC" AR="$AR" $opts \
		LIBS="$libs" LIBS_c="${LDFLAGS:-}" BCHECK= "$@"
}

# Both halves share objects under src/, so both must be compiled with the
# union of the two sets of flags.
all_cflags="$(run hostapd -s MULTICALL=1 dump_cflags) $(run wpa_supplicant -s MULTICALL=1 dump_cflags)"

run hostapd -j"${JOBS:-1}" CFLAGS="$all_cflags" MULTICALL=1 hostapd_cli hostapd_multi.a
run wpa_supplicant -j"${JOBS:-1}" CFLAGS="$all_cflags" MULTICALL=1 wpa_cli wpa_supplicant_multi.a

# shellcheck disable=SC2086
$CC -o wpad ${CFLAGS:-} openwrt/files/multicall.c \
	hostapd/hostapd_multi.a wpa_supplicant/wpa_supplicant_multi.a $libs
