#!/bin/bash
set -e

ISAACSIM_DIR="${ISAACSIM_DIR:-$HOME/isaacsim}"
# Isaac Sim 6.2 이하(Ubuntu 22.04의 기본값)는 v3.0.0, 그 외에는 v3.1.0을 기본으로 합니다.
if [ -z "${ISAACLAB_VERSION:-}" ]; then
    case "$(head -n 1 "$ISAACSIM_DIR/VERSION" 2>/dev/null || true)" in
        6.[012].*|[45].*) ISAACLAB_VERSION="v3.0.0" ;;
        *) ISAACLAB_VERSION="v3.1.0" ;;
    esac
fi
ISAACLAB_DIR="${ISAACLAB_DIR:-$HOME/IsaacLab}"
ISAACLAB_REPO="https://github.com/isaac-sim/IsaacLab.git"
# Isaac Lab 3.1+ only. "all" = RL libraries, visualizers, and OV backends.
ISAACLAB_EXTRAS="${ISAACLAB_EXTRAS:-all}"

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

echo "[3/5] Linking Isaac Sim into Isaac Lab"
cd "$ISAACLAB_DIR"
if [ -e "_isaac_sim" ] && [ ! -L "_isaac_sim" ]; then
    echo "$ISAACLAB_DIR/_isaac_sim already exists and is not a symlink. Remove it and re-run."
    exit 1
fi
ln -sfn "$ISAACSIM_DIR" _isaac_sim

# Isaac Lab 3.0 and older ship isaaclab.sh. 3.1 replaced it with uv.
if [ -f "isaaclab.sh" ]; then
    echo "[4/5] Granting execute permission"
    chmod +x isaaclab.sh

    echo "[5/5] Installing Isaac Lab extensions"
    ./isaaclab.sh --install

    echo "Isaac Lab ${ISAACLAB_VERSION} installation complete"
    echo "Check commands (run from $ISAACLAB_DIR):"
    echo "  ./isaaclab.sh -p scripts/tutorials/00_sim/create_empty.py"
    exit 0
fi

sim_version="$(cat "$ISAACSIM_DIR/VERSION" 2>/dev/null || true)"
case "$sim_version" in
    6.3.*) ;;
    *)
        echo "Isaac Lab ${ISAACLAB_VERSION} requires Isaac Sim 6.3, but $ISAACSIM_DIR has '${sim_version:-unknown}'."
        echo "Install 6.3.0 (ISAACSIM_VERSION=6.3.0 bash install/install_isaacsim.sh),"
        echo "or keep the old pairing with ISAACLAB_VERSION=v3.0.0."
        exit 1
        ;;
esac

echo "[4/5] Creating the uv environment on Isaac Sim's Python"
export PATH="$HOME/.local/bin:$PATH"
if ! command -v uv >/dev/null 2>&1; then
    curl -LsSf https://astral.sh/uv/install.sh | sh
fi
# A downloaded Isaac Sim only works with its own interpreter, so uv must not fetch another one.
export UV_PYTHON="$ISAACLAB_DIR/_isaac_sim/kit/python/bin/python3"
export UV_PYTHON_PREFERENCE=only-system
export UV_PROJECT_ENVIRONMENT="$ISAACLAB_DIR/.venv"
uv venv --clear --seed "$UV_PROJECT_ENVIRONMENT"

echo "[5/5] Installing Isaac Lab (extras: ${ISAACLAB_EXTRAS})"
extra_args=()
for extra in ${ISAACLAB_EXTRAS//,/ }; do
    extra_args+=(--extra "$extra")
done
uv sync --frozen "${extra_args[@]}"

echo "Isaac Lab ${ISAACLAB_VERSION} installation complete"
echo "Check commands (run from $ISAACLAB_DIR):"
echo "  source .venv/bin/activate"
echo "  isaaclab train --rl_library rsl_rl --task Isaac-Cartpole-Direct physics=isaacsim_physx"
