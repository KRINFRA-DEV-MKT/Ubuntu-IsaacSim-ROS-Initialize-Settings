#!/bin/bash
set -e

UBUNTU_CODENAME="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-${VERSION_CODENAME}}")"

# Isaac Sim 6.3.0부터 Ubuntu 26.04를 지원하고 22.04 지원은 종료되었습니다.
DEFAULT_VERSION="6.3.0"
if [ "$UBUNTU_CODENAME" = "jammy" ]; then
    DEFAULT_VERSION="6.2.0"
fi

select_isaacsim_version() {
    local choice="${1:-}"

    if [ -z "$choice" ]; then
        echo "Select Isaac Sim version to install:"
        echo "  1) 6.3.0 (Ubuntu 24.04/26.04)"
        echo "  2) 6.2.0"
        echo "  3) 6.1.0"
        echo "  4) 6.0.1"
        echo "  5) 5.0.0"
        echo "  6) 4.5.0"
        read -r -p "Enter choice [1-6, default: ${DEFAULT_VERSION}]: " choice
    fi

    case "${choice:-$DEFAULT_VERSION}" in
        1|6.3.0)
            ISAACSIM_VERSION="6.3.0"
            ISAACSIM_URL="https://downloads.isaacsim.nvidia.com/isaac-sim-standalone-6.3.0-linux-x86_64.zip"
            ;;
        2|6.2.0)
            ISAACSIM_VERSION="6.2.0"
            ISAACSIM_URL="https://downloads.isaacsim.nvidia.com/isaac-sim-standalone-6.2.0-linux-x86_64.zip"
            ;;
        3|6.1.0)
            ISAACSIM_VERSION="6.1.0"
            ISAACSIM_URL="https://downloads.isaacsim.nvidia.com/isaac-sim-standalone-6.1.0-linux-x86_64.zip"
            ;;
        4|6.0.1)
            ISAACSIM_VERSION="6.0.1"
            ISAACSIM_URL="https://downloads.isaacsim.nvidia.com/isaac-sim-standalone-6.0.1-linux-x86_64.zip"
            ;;
        5|5.0.0)
            ISAACSIM_VERSION="5.0.0"
            ISAACSIM_URL="https://download.isaacsim.omniverse.nvidia.com/isaac-sim-standalone-5.0.0-linux-x86_64.zip"
            ;;
        6|4.5.0)
            ISAACSIM_VERSION="4.5.0"
            ISAACSIM_URL="https://download.isaacsim.omniverse.nvidia.com/isaac-sim-standalone-4.5.0-linux-x86_64.zip"
            ;;
        *)
            echo "Invalid selection: $choice"
            exit 1
            ;;
    esac
}

select_isaacsim_version "${ISAACSIM_VERSION:-}"

case "${UBUNTU_CODENAME}:${ISAACSIM_VERSION}" in
    jammy:6.3.0)
        echo "Isaac Sim 6.3.0 does not support Ubuntu 22.04. Choose 6.2.0 or earlier." >&2
        exit 1
        ;;
    resolute:6.3.0)
        ;;
    resolute:*)
        echo "Warning: Ubuntu 26.04 is officially supported from Isaac Sim 6.3.0. ${ISAACSIM_VERSION} is not supported." >&2
        ;;
esac

if [ "$ISAACSIM_VERSION" = "6.3.0" ]; then
    MIN_DRIVER="595.58.03"
    DRIVER="$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -n 1 || true)"
    if [ -n "$DRIVER" ] && [ "$(printf '%s\n' "$MIN_DRIVER" "$DRIVER" | sort -V | head -n 1)" != "$MIN_DRIVER" ]; then
        echo "Warning: NVIDIA driver ${DRIVER} is older than ${MIN_DRIVER}, the minimum for Isaac Sim ${ISAACSIM_VERSION}." >&2
    fi
fi

ZIP_FILE="isaac-sim-standalone-${ISAACSIM_VERSION}-linux-x86_64.zip"

echo "NVIDIA Isaac Sim ${ISAACSIM_VERSION} installation start"
echo "[1/7] Moving to Downloads folder"
cd ~/Downloads

echo "[2/7] Downloading Isaac Sim ${ISAACSIM_VERSION}"
wget -O "$ZIP_FILE" "$ISAACSIM_URL"

echo "[3/7] Creating install folder"
# 다른 버전 위에 덮어 풀면 이전 버전의 파일이 섞이므로 기존 폴더를 옮겨 둡니다.
if [ -n "$(ls -A ~/isaacsim 2>/dev/null)" ]; then
    OLD_VERSION="$(head -n 1 ~/isaacsim/VERSION 2>/dev/null || true)"
    OLD_VERSION="${OLD_VERSION%%[-+]*}"
    if [ "$OLD_VERSION" != "$ISAACSIM_VERSION" ]; then
        BACKUP_DIR="$HOME/isaacsim-${OLD_VERSION:-unknown}.bak.$(date +%Y%m%d%H%M%S)"
        echo "  - Moving existing installation to ${BACKUP_DIR}"
        mv ~/isaacsim "$BACKUP_DIR"
    fi
fi
mkdir -p ~/isaacsim

echo "[4/7] Extracting archive"
unzip -o "$ZIP_FILE" -d ~/isaacsim

echo "[5/7] Moving to Isaac Sim folder"
cd ~/isaacsim

echo "[6/7] Granting execute permission"
chmod +x *.sh

echo "[7/7] Running post_install"
./post_install.sh

echo "Isaac Sim ${ISAACSIM_VERSION} installation complete"
