#!/usr/bin/env bash
# Build AIQQ for Deepin 25 / Debian-like Linux.
#
# Run this on a Deepin 25 (or Debian/Ubuntu) machine with Flutter installed.
# Produces a DEB package in app/build/linux/x64/release/bundle/.
#
# Usage:
#   cd /path/to/AI_QQ
#   bash scripts/build_linux_deepin.sh
#
# Prerequisites (Deepin 25):
#   sudo apt install -y clang cmake git ninja-build pkg-config \
#       libgtk-3-dev liblzma-dev libstdc++-12-dev libsecret-1-dev \
#       libnotify-dev libayatana-appindicator3-dev
#   # Flutter 3.24.x installed and on PATH
#   flutter config --enable-linux-desktop
#   flutter doctor

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${REPO_ROOT}/app"

echo "==> Cleaning previous build"
rm -rf build/linux

echo "==> flutter pub get"
flutter pub get

echo "==> flutter build linux --release"
flutter build linux --release

BUNDLE_DIR="build/linux/x64/release/bundle"
if [ ! -d "${BUNDLE_DIR}" ]; then
  echo "Build bundle not found at ${BUNDLE_DIR}" >&2
  exit 1
fi

echo "==> Packaging as tar.gz"
OUT_DIR="${REPO_ROOT}/dist"
mkdir -p "${OUT_DIR}"
TAR_PATH="${OUT_DIR}/AIQQ-linux-x64.tar.gz"
tar -czf "${TAR_PATH}" -C "${BUNDLE_DIR}" .
echo "Wrote ${TAR_PATH}"

# Optional DEB packaging via flutter_distributor
if command -v flutter_distributor >/dev/null 2>&1; then
  echo "==> Building DEB via flutter_distributor"
  flutter_distributor package --platform linux --target deb
  DEB_PATH="$(find build/ -name '*.deb' -print -quit || true)"
  if [ -n "${DEB_PATH}" ]; then
    cp "${DEB_PATH}" "${OUT_DIR}/ai-qq_$(date +%Y%m%d)_amd64.deb"
    echo "Wrote ${OUT_DIR}/ai-qq_$(date +%Y%m%d)_amd64.deb"
  else
    echo "No DEB produced - skipping"
  fi
else
  echo "(flutter_distributor not installed; skipping DEB)"
  echo "  pip install flutter_distributor  # if you want DEB packaging"
fi

echo "Done."
