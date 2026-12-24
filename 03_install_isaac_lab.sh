#!/bin/bash
set -e

ISAACLAB_DIR="${ISAACLAB_DIR:-$HOME/IsaacLab}"

echo "Isaac Lab install start"
echo "[1/3] Checking NVIDIA driver"
nvidia-smi

echo "[2/3] Installing Isaac Lab"
bash install/install_isaaclab.sh

cd "$ISAACLAB_DIR"
if [ -f isaaclab.sh ]; then
    echo "[3/3] Running create_empty.py smoke test (headless, 30s timeout)"
    set +e
    timeout 30 ./isaaclab.sh -p scripts/tutorials/00_sim/create_empty.py --visualizer kit
    status=$?
    set -e
    # create_empty.py loops forever (while simulation_app.is_running()), so a
    # timeout-triggered kill (124) is the expected way this smoke test ends.
    if [ "$status" -ne 0 ] && [ "$status" -ne 124 ]; then
        echo "create_empty.py smoke test failed (exit code $status)"
        exit "$status"
    fi
else
    echo "[3/3] Running a 1-iteration Isaac Sim PhysX training smoke test (headless)"
    echo "첫 실행은 Isaac Sim 확장을 내려받아 10분 이상 걸릴 수 있고, NVIDIA EULA 동의를 물을 수 있습니다."
    export PATH="$HOME/.local/bin:$PATH"
    uv run --extra isaacsim --extra all isaaclab train --rl_library rsl_rl \
        --task Isaac-Cartpole-Direct physics=isaacsim_physx --max_iterations 1
fi

echo "Isaac Lab install complete."
