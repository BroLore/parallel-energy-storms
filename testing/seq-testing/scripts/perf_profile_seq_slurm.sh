#!/bin/bash
#SBATCH --job-name=perf_profile
#SBATCH --nodes=1
#SBATCH --exclusive

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00

# Saves the output file into 'testing/seq-testing/sbatch_results'
# %x = job name, %j = job ID
#SBATCH --output=sbatch_results/%x-%j.out

# --- Environment Setup ---
source /home/guest/init-hpc.sh

# --- Directory & Files Setup ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SEQ_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
ROOT_DIR="$(cd "${SEQ_DIR}/../.." && pwd)"

mkdir -p "${SEQ_DIR}/sbatch_results"

# --- Compilation ---
echo "Compiling with architecture optimizations..."
make -C "${ROOT_DIR}" clean
make -C "${ROOT_DIR}" energy_storms_seq

# --- Execution ---
echo "Starting Simulation"
cd "${SEQ_DIR}"

make run_seq_perf_profile_test
