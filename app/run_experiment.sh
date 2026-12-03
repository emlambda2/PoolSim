
#!/bin/bash
set -Eeuo pipefail

RUN_ID="$(date +%Y%m%d-%H%M%S)-$$"

LOG_DIR="$PROJECT/logs/$RUN_ID"

mkdir -p "$LOG_DIR"

echo "Starting parallel PPO training"
echo "Run ID: $RUN_ID"
echo "Logs:   $LOG_DIR"
echo

# Each machine gets a distinct seed.
HOSTS=(brown callisto europa deimos)
SEEDS=(1 2 3 4)

run_training() {
    local seed="$1"

    export POOLSIM_RUN_ID

    cd "$PROJECT"

    echo "[$(hostname)] Starting seed $seed"

    cabal \
        --store-dir="$LOCAL_ROOT/cabal-store" \
        run \
        --builddir="$LOCAL_ROOT/build/poolSim" \
        exe:poolSim -- "$seed"
}

export -f run_training

PIDS=()
(
    export POOLSIM_RUN_ID="$RUN_ID"
    run_training 1
) > "$LOG_DIR/seed-1-brown.log" 2>&1 &
PIDS+=("$!")

# Start seeds 2–4 remotely.
for i in 1 2 3 4; do
    host="${HOSTS[$i]}"
    seed="${SEEDS[$i]}"

    echo "Launching seed $seed on $host"

    (
        ssh -o BatchMode=yes "$USER@$host" \
        "export POOLSIM_RUN_ID='$RUN_ID'; export SEED='$seed'; bash -s" <<'REMOTE'
set -Eeuo pipefail

PROJECT="$HOME/deep_rl/final_project/poolSim"

cd "$PROJECT"

seed="$SEED"
echo "[$(hostname)] Starting seed $seed"

cabal \
    --store-dir="$LOCAL_ROOT/cabal-store" \
    run \
    --builddir="$LOCAL_ROOT/build/poolSim" \
    exe:poolSim -- "$seed"
REMOTE
    ) > "$LOG_DIR/seed-$seed-$host.log" 2>&1 &
    PIDS+=("$!")
done

echo
echo "All five jobs launched."
echo "Waiting for completion..."

failed=0

for i in "${!PIDS[@]}"; do
    if wait "${PIDS[$i]}"; then
        echo "Job $((i + 1)) completed successfully."
    else
        echo "Job $((i + 1)) FAILED. Check its log."
        failed=1
    fi
done

echo
echo "All jobs finished."
echo "Logs: $LOG_DIR"
echo "Checkpoints: $PROJECT/outputs/"

exit "$failed"
