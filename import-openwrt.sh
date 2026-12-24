#!/bin/sh
# SPDX-License-Identifier: BSD-3-Clause
#
# Import OpenWrt's hostapd package as a plain source tree.
#
#   ./import-openwrt.sh v25.12.7
#
# Takes hostap.git at the commit OpenWrt pins, lays OpenWrt's own sources
# (src/) over it and applies OpenWrt's patches, in OpenWrt's order. The
# result is committed on the branch openwrt-<series> (openwrt-25.12 for
# v25.12.7), one commit per import; nothing of ours goes on that branch.
# OpenWrt's Makefile, configurations and ucode scripts are kept under
# openwrt/ for reference and for our build, and with them the ucode modules
# those scripts import, which OpenWrt keeps in its wifi-scripts package
# (openwrt/wifi-scripts/).
#
# Our work is on odin-dev; after an import, merge the import branch into it.
#
# Needs git and patch. Run it from a clean checkout of this repository.

set -eu

tag=${1:?usage: import-openwrt.sh <OpenWrt tag, e.g. v25.12.7>}
series=$(echo "$tag" | sed -n 's/^v\([0-9]*\.[0-9]*\)\..*/\1/p')
[ -n "$series" ] || { echo "cannot tell the series from $tag" >&2; exit 1; }
branch=openwrt-$series
pkg=package/network/services/hostapd
scripts=package/network/config/wifi-scripts

repo=$(git rev-parse --show-toplevel)
cd "$repo"
[ -z "$(git status --porcelain)" ] || { echo "working tree is not clean" >&2; exit 1; }
back=$(git symbolic-ref --short HEAD)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

git -c advice.detachedHead=false clone -q --depth 1 --branch "$tag" --filter=blob:none --sparse \
	https://github.com/openwrt/openwrt.git "$tmp/openwrt"
git -C "$tmp/openwrt" sparse-checkout set "$pkg" "$scripts" LICENSES > /dev/null
owrt=$(git -C "$tmp/openwrt" rev-parse HEAD)
src=$tmp/openwrt/$pkg

url=$(sed -n 's/^PKG_SOURCE_URL:=//p' "$src/Makefile")
rev=$(sed -n 's/^PKG_SOURCE_VERSION:=//p' "$src/Makefile")
date=$(sed -n 's/^PKG_SOURCE_DATE:=//p' "$src/Makefile")
rel=$(sed -n 's/^PKG_RELEASE:=//p' "$src/Makefile")

git clone -q "$url" "$tmp/hostap"
mkdir "$tmp/tree"
git -C "$tmp/hostap" archive "$rev" | tar -x -C "$tmp/tree"

# OpenWrt's order: its own sources first, then the patches.
cp -a "$src/src/." "$tmp/tree/"
n=0
for p in "$src"/patches/*.patch; do
	patch -d "$tmp/tree" -p1 -s -f --no-backup-if-mismatch < "$p" ||
		{ echo "failed: $p" >&2; exit 1; }
	n=$((n + 1))
done
find "$tmp/tree" \( -name '*.orig' -o -name '*.rej' \) -delete

mkdir "$tmp/tree/openwrt"
cp -a "$src/Makefile" "$src/Config.in" "$src/README.md" "$src/files" "$tmp/tree/openwrt/"
mkdir "$tmp/tree/openwrt/wifi-scripts"
cp -a "$tmp/openwrt/$scripts/files/usr/share/hostap/." "$tmp/tree/openwrt/wifi-scripts/"
cp "$tmp/openwrt/LICENSES/GPL-2.0" "$tmp/tree/openwrt/COPYING.GPL-2.0"

if git show-ref --verify --quiet "refs/heads/$branch"; then
	git checkout -q "$branch"
else
	git checkout -q --orphan "$branch"
fi
git rm -rq --ignore-unmatch . > /dev/null
git clean -fdxq
cp -a "$tmp/tree/." .
git add -A -f .
git commit -q -m "Import OpenWrt $tag hostapd package

OpenWrt: $owrt ($tag), $pkg, release $rel
hostap:  $rev ($date), $url
Patches: $n applied, after OpenWrt's src/ overlay"
echo "imported on $branch: $(git rev-parse --short HEAD)"
git checkout -q "$back" 2> /dev/null || echo "left on $branch (no $back branch yet)"
