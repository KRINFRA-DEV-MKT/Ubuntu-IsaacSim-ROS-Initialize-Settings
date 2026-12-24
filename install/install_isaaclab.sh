#!/bin/bash
set -e

ISAACSIM_DIR="${ISAACSIM_DIR:-$HOME/isaacsim}"
# Isaac Lab 릴리스는 Isaac Sim 버전에 맞춰 고릅니다. (v3.1.x: Sim 6.3, v3.0.x: Sim 6.2)
if [ -z "${ISAACLAB_VERSION:-}" ]; then
    case "$(head -n 1 "$ISAACSIM_DIR/VERSION" 2>/dev/null || true)" in
        6.3.*) ISAACLAB_VERSION="v3.1.0" ;;
        *) ISAACLAB_VERSION="v3.0.0" ;;
    esac
fi
ISAACLAB_DIR="${ISAACLAB_DIR:-$HOME/IsaacLab}"
ISAACLAB_REPO="https://github.com/isaac-sim/IsaacLab.git"

echo "NVIDIA Isaac Lab ${ISAACLAB_VERSION} installation start"

echo "[1/5] Checking Isaac Sim installation"
if [ ! -d "$ISAACSIM_DIR" ]; then
    echo "Isaac Sim installation not found at $ISAACSIM_DIR"
    echo "Run install/install_isaacsim.sh first (Ubuntu 24.04/26.04: 6.3.0, Ubuntu 22.04: 6.2.0)."
    exit 1
fi

echo "[2/5] Cloning Isaac Lab ${ISAACLAB_VERSION}"
if [ -d "$ISAACLAB_DIR/.git" ]; then
    echo "Isaac Lab repository already exists at $ISAACLAB_DIR, fetching the requested revision instead of cloning."
else
    git clone "$ISAACLAB_REPO" "$ISAACLAB_DIR"
fi
git -C "$ISAACLAB_DIR" fetch origin "$ISAACLAB_VERSION"
# Use the fetched revision so reruns also pick up release branch updates.
git -C "$ISAACLAB_DIR" checkout --detach FETCH_HEAD

cd "$ISAACLAB_DIR"
if [ -f isaaclab.sh ]; then
    # v3.0.x: 설치해 둔 Isaac Sim 바이너리를 연결해서 사용합니다.
    echo "[3/5] Linking Isaac Sim into Isaac Lab"
    if [ -e "_isaac_sim" ] && [ ! -L "_isaac_sim" ]; then
        echo "$ISAACLAB_DIR/_isaac_sim already exists and is not a symlink. Remove it and re-run."
        exit 1
    fi
    ln -sfn "$ISAACSIM_DIR" _isaac_sim

    echo "[4/5] Granting execute permission"
    chmod +x isaaclab.sh

    echo "[5/5] Installing Isaac Lab extensions"
    ./isaaclab.sh --install

    echo "Isaac Lab ${ISAACLAB_VERSION} installation complete"
    echo "Check commands (run from $ISAACLAB_DIR):"
    echo "  ./isaaclab.sh -p scripts/tutorials/00_sim/create_empty.py"
else
    # v3.1.0부터 isaaclab.sh가 없고 uv를 사용합니다. 바이너리 Isaac Sim은 uv 가상환경과
    # 함께 쓸 수 없어, Isaac Sim은 pip 패키지(isaacsim extra)로 별도 설치됩니다.
    echo "[3/5] Removing Isaac Sim binary link"
    if [ -L "_isaac_sim" ]; then
        rm _isaac_sim
    elif [ -e "_isaac_sim" ]; then
        echo "$ISAACLAB_DIR/_isaac_sim already exists and is not a symlink. Remove it and re-run."
        exit 1
    fi

    echo "[4/5] Checking uv"
    export PATH="$HOME/.local/bin:$PATH"
    if ! command -v uv >/dev/null 2>&1; then
        curl -LsSf https://astral.sh/uv/install.sh | sh
    fi

    echo "[5/5] Installing Isaac Lab with Isaac Sim packages"
    uv sync --extra isaacsim --extra all

    echo "Isaac Lab ${ISAACLAB_VERSION} installation complete"
    echo "Check commands (run from $ISAACLAB_DIR):"
    echo "  uv run --extra isaacsim --extra all isaaclab train --rl_library rsl_rl --task Isaac-Cartpole-Direct physics=isaacsim_physx"
fi
