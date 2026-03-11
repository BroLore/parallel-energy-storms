#!/bin/bash

################################################################################
# Sequential CUDA test orchestrator for single-job cluster environments.
################################################################################

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN_SCRIPT="${SCRIPT_DIR}/run_cuda_tests_slurm.sh"
PARSER_SCRIPT="${SCRIPT_DIR}/pythony.py"
POLL_INTERVAL="${POLL_INTERVAL:-15}"

ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

make -C "$ROOT_DIR" clean
make -C "$ROOT_DIR" -j$(nproc)

# 1. Definisci il path assoluto per il file condiviso dei risultati
RAW_FILE="${SCRIPT_DIR}/csv_results/test_results.raw"

if [[ ! -x "$RUN_SCRIPT" && ! -f "$RUN_SCRIPT" ]]; then
    echo "ERROR: Missing Slurm run script: $RUN_SCRIPT" >&2
    exit 1
fi

if [[ ! -f "$PARSER_SCRIPT" ]]; then
    echo "ERROR: Missing parser script: $PARSER_SCRIPT" >&2
    exit 1
fi

# Default full suite when no args are provided.
if [[ $# -eq 0 ]]; then
    tests=(1 2 3 4 5 6 7 8 9 10)
else
    tests=("$@")
fi

# 2. Crea la cartella e svuota il file all'inizio del run globale
mkdir -p "${SCRIPT_DIR}/csv_results"
> "$RAW_FILE"

echo "# Sequential run started"
echo "# Tests: ${tests[*]}"
echo "# Poll interval: ${POLL_INTERVAL}s"

for test_num in "${tests[@]}"; do
    if ! [[ "$test_num" =~ ^([1-9]|10)$ ]]; then
        echo "ERROR: Invalid test number '$test_num'. Supported values: 1..10" >&2
        exit 1
    fi

    echo
    echo "=================================================="
    echo "# Submitting test ${test_num}"

    # 3. Passa RAW_FILE al worker tramite le variabili d'ambiente esportate
    submit_output=$(sbatch --parsable --export=ALL,TEST_NUM="$test_num",RAW_FILE="$RAW_FILE" "$RUN_SCRIPT")
    job_id="${submit_output%%;*}"

    if [[ -z "$job_id" ]]; then
        echo "ERROR: Could not parse job id from sbatch output: '$submit_output'" >&2
        exit 1
    fi

    echo "# Submitted job id: ${job_id}"
    echo "# Waiting for job ${job_id} to leave queue..."

    while squeue -h -j "$job_id" | grep -q .; do
        sleep "$POLL_INTERVAL"
    done

    echo "# Job ${job_id} completed"
done

# 4. Parsing effettuato una sola volta alla fine, sull'intero file aggregato
echo
echo "=================================================="
if [[ ! -f "$RAW_FILE" ]]; then
    echo "# WARNING: Raw file not found: ${RAW_FILE}" >&2
else
    echo "# Parsing ${RAW_FILE##*/}"
    #python3 "$PARSER_SCRIPT" --raw-file "$RAW_FILE"
fi

echo
echo "# Sequential run finished"