#!/usr/bin/env bash
# Plays many runs at once: WORKERS Godot processes, each playing its share of runs FROM..TO-1.
#   tests/sim/run_batch.sh FROM TO TAG [WORKERS]
# Results: tests/results/sim/<TAG>_w<N>.jsonl (one JSON line per run), logs next to them.
set -u
FROM=$1; TO=$2; TAG=$3; WORKERS=${4:-20}
GODOT="${GODOT:-/c/Users/shibi/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe}"
cd "$(dirname "$0")/../.."
mkdir -p tests/results/sim
TOTAL=$((TO - FROM))
CHUNK=$(( (TOTAL + WORKERS - 1) / WORKERS ))
for ((w = 0; w < WORKERS; w++)); do
  START=$((FROM + w * CHUNK))
  [ $START -ge $TO ] && break
  N=$CHUNK; [ $((START + N)) -gt $TO ] && N=$((TO - START))
  SIM_RUNS=$N SIM_START=$START SIM_TAG=$TAG SIM_OUT=res://tests/results/sim/${TAG}_w${w}.jsonl \
    "$GODOT" --headless --fixed-fps 60 --path . --script res://tests/sim/sim_runs.gd \
    > tests/results/sim/${TAG}_w${w}.log 2>&1 &
done
wait
cat tests/results/sim/${TAG}_w*.jsonl | wc -l
