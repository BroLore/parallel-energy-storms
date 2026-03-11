#!/bin/bash

################################################################################
# CUDA Energy Storms Benchmark - Slurm Batch Script
################################################################################

# --- Slurm Resource Allocation ---

#SBATCH --job-name=cuda_waves
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --gres=gpu:1

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:10:00
#SBATCH --output=slurm_cuda/%x_%j.out

set -euo pipefail 

# --- Path Setup ---
SCRIPT_DIR="$SLURM_SUBMIT_DIR"  
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# --- Simulation Settings ---
num_iterations=3 

# --- Environment Setup ---
source /home/guest/init-hpc.sh

# --- Directory Setup ---
CSV_RESULTS_DIR="${ROOT_DIR}/testing/csv_results"
mkdir -p "${CSV_RESULTS_DIR}"
mkdir -p "${ROOT_DIR}/testing/slurm_cuda"

# --- Variables Setup ---
job_id="${SLURM_JOB_ID:-manual}"    
test_num="${TEST_NUM:-1}"           

# 1. Utilizza il file condiviso passato dal coordinatore. 
# Se per qualche motivo lo avvii a mano senza RAW_FILE, usa un file di fallback.
output_file="${RAW_FILE:-${CSV_RESULTS_DIR}/test_results_fallback.raw}"

echo "# Writing raw benchmark output to: $output_file"
echo "# Running test number: $test_num"

# --- COMPILATION ---
echo "# Compiling with architecture optimizations..."

make -C "$ROOT_DIR" clean 
make -C "$ROOT_DIR" 

# --- TESTING SECTION ---
run_formatted_test() {
    local test_num=$1
    local block_size=$2

    if ! [[ "$test_num" =~ ^([1-9]|10)$ ]]; then
        echo "Unsupported TEST_NUM=$test_num. Supported values: 1..10" >&2
        exit 1
    fi

    make -C "$ROOT_DIR" run_cuda_test_$test_num BLOCK_SIZE=$block_size NUM_ITERATIONS=$num_iterations 
}

run_simulation() {
    local block_size=$1
    local test_num=$2

    OUTPUT=$(run_formatted_test $test_num $block_size 2>&1)
    echo "$OUTPUT"
    
    OUTPUT_PULITO=$(echo "$OUTPUT" | tr '"' "'")

    # Appende al file condiviso invece di sovrascrivere
    echo "H $block_size $test_num" >> "$output_file"
    echo "$OUTPUT_PULITO" >> "$output_file"
}

# --- Main Benchmark Loop ---
for block_size in 32 64 128 256 512 1024; do
    run_simulation $block_size $test_num
done

echo "# Benchmark complete. Results written to: $output_file"