#!/bin/bash
set -e

ISAACLAB_DIR="${ISAACLAB_DIR:-$HOME/IsaacLab}"

echo "Isaac Lab install start"
echo "[1/3] Checking NVIDIA driver"
nvidia-smi

echo "[2/3] Installing Isaac Lab"
bash install/install_isaaclab.sh

cd "$ISAACLAB_DIR"
if [ -f "isaaclab.sh" ]; then
    echo "[3/3] Running create_empty.py smoke test (30s timeout)"
    set +e
    timeout 30 ./isaaclab.sh -p scripts/tutorials/00_sim/create_empty.py --visualizer kit
    status=$?
    set -e
    # create_empty.py loops forever (while simulation_app.is_running()), so a
    # timeout-triggered kill (124) is the expected way this smoke test ends.
    if [ "$status" -eq 124 ]; then
        status=0
    fi
else
    # 3.1's create_empty.py is OvPhysX-only, so check Isaac Sim with a tiny training run.
    echo "[3/3] Running a 2-iteration Cartpole training on Isaac Sim (10min timeout)"
    source .venv/bin/activate
    set +e
    train_log="$(mktemp)"
    timeout 600 isaaclab train --rl_library rsl_rl --task Isaac-Cartpole-Direct \
        physics=isaacsim_physx --num_envs 64 --max_iterations 2 2>&1 | tee "$train_log"
    status="${PIPESTATUS[0]}"
    set -e
    # Kit can exit with 0 after a Python exception, so also require the final summary.
    if [ "$status" -eq 0 ] && ! grep -q "Training time:" "$train_log"; then
        status=1
    fi
    rm -f "$train_log"
fi
if [ "$status" -ne 0 ]; then
    echo "Isaac Lab smoke test failed (exit code $status)"
    exit "$status"
fi

echo "Isaac Lab install complete."
