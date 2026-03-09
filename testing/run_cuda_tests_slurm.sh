#!/bin/bash

################################################################################
# CUDA Energy Storms Benchmark - Slurm Batch Script
#
# This script runs CUDA benchmarks across multiple block sizes for a given test,
# validates results, and saves timing data for analysis.
#
# Usage:
#   sbatch --export=ALL,TEST_NUM=<test_number> run_cuda_tests_slurm.sh
#   Or via Makefile: make run-tests TEST_NUM=<test_number>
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

# Saves the output file (slurm_cuda/cuda_waves_<jobid>.out)
# %x = job name, %j = job ID
#SBATCH --output=slurm_cuda/%x_%j.out

# --- Shell Safety Settings ---
# -e: exit immediately if any command fails
# -u: treat unset variables as errors
# -o pipefail: return failure exit code if any command in a pipeline fails
set -euo pipefail

# --- Path Setup ---
SCRIPT_DIR="$SLURM_SUBMIT_DIR"  # Directory where the sbatch command was invoked (testing/)
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# --- Simulation Settings ---
num_iterations=100 # Number of iterations per benchmark run

# --- Environment Setup ---
source /home/guest/init-hpc.sh

# --- Directory Setup ---
CSV_RESULTS_DIR="${ROOT_DIR}/testing/csv_results"
mkdir -p "${CSV_RESULTS_DIR}"
mkdir -p "${ROOT_DIR}/testing/slurm_cuda"

# --- Variables Setup ---

job_id="${SLURM_JOB_ID:-manual}"    # Extract job ID from Slurm environment (or use 'manual' for local testing)
test_num="${TEST_NUM:-1}"           # Test number passed via environment variable (default: test 2)

# Raw output file format: test_<num>_results_<jobid>.raw
#   - Contains H (header), T (timing), and Result (validation) lines
#   - Can be parsed later with: make parse-results
output_file="${CSV_RESULTS_DIR}/test_${test_num}_results_${job_id}.raw"
rm -f "$output_file"

echo "# Writing raw benchmark output to: $output_file"
echo "# Running test number: $test_num"

# --- COMPILATION ---
echo "# Compiling with architecture optimizations..."


make -C "$ROOT_DIR" clean # Clean previous builds
make -C "$ROOT_DIR" 

# --- TESTING SECTION ---

# Function: run_formatted_test
# Executes a single CUDA test with specified block size
# Arguments:
#   $1: test_num (1-10)
#   $2: block_size (CUDA threads per block)
# Returns: stdout/stderr from the test run
run_formatted_test() {
    local test_num=$1
    local block_size=$2

    # Validate test number is in supported range
    if ! [[ "$test_num" =~ ^([1-9]|10)$ ]]; then
        echo "Unsupported TEST_NUM=$test_num. Supported values: 1..10" >&2
        exit 1
    fi

    # Run the CUDA test via Makefile target (passes block_size and num_iterations)
    make -C "$ROOT_DIR" run_cuda_test_$test_num BLOCK_SIZE=$block_size NUM_ITERATIONS=$num_iterations
}

# Function: run_simulation
# Wrapper that runs a test, captures output, and appends to raw results file
# Arguments:
#   $1: block_size (CUDA threads per block)
#   $2: test_num (1-10)
# Output format:
#   H <block_size> <test_num>     # Header line
#   <program output>               # Test output (includes T and Result lines)
run_simulation() {
    local block_size=$1
    local test_num=$2

    # Capture both stdout and stderr from the test run
    OUTPUT=$(run_formatted_test $test_num $block_size 2>&1)

    # Display output in job log for debugging
    echo "$OUTPUT"
    
    # Clean output: replace double quotes with single quotes (prevents CSV parsing issues)
    OUTPUT_PULITO=$(echo "$OUTPUT" | tr '"' "'")

    # Write header line: H <block_size> <test_num>
    echo "H $block_size $test_num" >> "$output_file"
    # Append cleaned test output (contains T and Result lines)
    echo "$OUTPUT_PULITO" >> "$output_file"
}

# --- Main Benchmark Loop ---
# Run the same test across multiple block sizes to find optimal configuration
for block_size in 32 64 128 256 512 1024; do
    run_simulation $block_size $test_num
done

echo "# Benchmark complete. Results written to: $output_file"
echo "# Parse results with: make parse-results"