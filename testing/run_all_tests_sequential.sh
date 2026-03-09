#!/bin/bash

################################################################################
# Sequential CUDA test orchestrator for single-job cluster environments.
#
# Submits one test at a time, waits for completion (via squeue polling), parses
# that test's raw file, then submits the next test.
#
# Usage examples:
#   ./run_all_tests_sequential.sh
#   ./run_all_tests_sequential.sh 2 5 7
#   POLL_INTERVAL=10 ./run_all_tests_sequential.sh 1 2 3
################################################################################

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RUN_SCRIPT="${SCRIPT_DIR}/run_cuda_tests_slurm.sh"
PARSER_SCRIPT="${SCRIPT_DIR}/pythony.py"
POLL_INTERVAL="${POLL_INTERVAL:-15}"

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

    submit_output=$(sbatch --parsable --export=ALL,TEST_NUM="$test_num" "$RUN_SCRIPT")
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

    raw_file="${SCRIPT_DIR}/csv_results/test_${test_num}_results_${job_id}.raw"
    if [[ ! -f "$raw_file" ]]; then
        echo "# WARNING: Raw file not found for test ${test_num}: ${raw_file}" >&2
        echo "# WARNING: Skipping parse for this test" >&2
        continue
    fi

    echo "# Parsing ${raw_file##*/}"
    python3 "$PARSER_SCRIPT" --raw-file "$raw_file"
done

echo
echo "# Sequential run finished"
