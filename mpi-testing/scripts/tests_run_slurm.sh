#!/bin/bash

# Specific Configuration for 4 Node cluster with AMD EPYC (Naples)

#SBATCH --job-name=mpi_waves
#SBATCH --nodes=1                   # 4 Compute Nodes
#SBATCH --ntasks-per-node=8         # 8 MPI Ranks per node (1 per NUMA node)
#SBATCH --cpus-per-task=4           # 4 Cores per Rank (for OpenMP)            
##SBATCH --exclusive                 # Ensure no other jobs interfere with memory bandwidth

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00

# Saves the output file into the directory 'slurm_mpi'
# %x = job name, %j = job ID
#SBATCH --output=sbatch_results/%x-%j.out

# --- Environment Setup ---
source /home/guest/init-hpc.sh
NUM_ITERATIONS=3

# --- Directory & Files Setup ---
TEST_DIR="${SLURM_SUBMIT_DIR}"
ROOT_DIR="$(cd "${TEST_DIR}/.." && pwd)"

OUTPUT_DIR="${TEST_DIR}/sbatch_results"
OUT_FILE="${OUTPUT_DIR}/${SLURM_JOB_NAME}-${SLURM_JOB_ID}.out"
mkdir -p "${OUTPUT_DIR}"

CSV_DIR="${TEST_DIR}/csv_results"
CSV_OUT_FILE="${CSV_DIR}/results_${SLURM_JOB_ID}.csv"
mkdir -p "${CSV_DIR}"

REPORT_DIR="${TEST_DIR}/reports_results"
REPORT_OUT_FILE="${REPORT_DIR}/report_${SLURM_JOB_ID}.txt"
mkdir -p "${REPORT_DIR}"

# --- Compilation ---
echo "Compiling with architecture optimizations..."
cd "${ROOT_DIR}"
make clean
make energy_storms_mpi_omp
    
# --- OpenMP Environment Settings ---
export OMP_NUM_THREADS=4
export OMP_PLACES=cores
export OMP_PROC_BIND=close
#export OMP_DISPLAY_ENV=true         # Useful for debugging in output logs

# --- Execution ---
echo "Starting Simulation via Makefile..."
cd "${TEST_DIR}"
pwd

for test in $(seq 1 10); do
    for i in $(seq 1 $NUM_ITERATIONS); do
        echo "TEST $test"
        make run_mpi_omp_test_$test
    done
done

# --- Post-Processing (CSV Generation) ---
sleep 15 # Give SLURM a couple of seconds to flush the final outputs to the .out file. 
echo "Generating CSV from ${OUT_FILE}..."
python3 "${TEST_DIR}/scripts/tests_results_to_csv.py" "${OUT_FILE}" "${CSV_OUT_FILE}"
echo "Done! CSV saved to ${CSV_OUT_FILE}"

# --- Post-Processing (Report Generation) ---
echo "Generating Performance and Accuracy Report..."
python3 "${TEST_DIR}/scripts/tests_results_to_report.py" "${CSV_OUT_FILE}" "${REPORT_OUT_FILE}"
echo "Report generated at ${REPORT_OUT_FILE}"