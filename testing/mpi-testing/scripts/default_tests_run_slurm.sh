#!/bin/bash

# Specific Configuration for 4 Node cluster with AMD EPYC (Naples)

#SBATCH --job-name=mpi_waves
#SBATCH --nodes=1                   # 4 Compute Nodes
#SBATCH --ntasks-per-node=8         # 8 MPI Ranks per node (1 per NUMA node)
#SBATCH --cpus-per-task=4           # 4 Cores per Rank (for OpenMP)            
##SBATCH --nodelist=node[145-146]

#node[103,106,109,116,130,132-135,139-143,145-146,151]

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00

# Saves the output file into the directory 'slurm_mpi'
# %x = job name, %j = job ID
#SBATCH --output=sbatch_results/%x-%j.out

# --- Environment Setup ---
source /home/guest/init-hpc.sh
NUM_ITERATIONS=10

# --- Directory & Files Setup ---
TEST_DIR="${SLURM_SUBMIT_DIR}"
ROOT_DIR="$(cd "${TEST_DIR}/../.." && pwd)"

OUTPUT_DIR="${TEST_DIR}/sbatch_results"
OUT_FILE="${OUTPUT_DIR}/${SLURM_JOB_NAME}-${SLURM_JOB_ID}.out"
mkdir -p "${OUTPUT_DIR}"

CSV_DIR="${TEST_DIR}/csv_results"
CSV_OUT_FILE="${CSV_DIR}/results_${SLURM_JOB_ID}.csv"
mkdir -p "${CSV_DIR}"

REPORT_DIR="${TEST_DIR}/reports_results"
REPORT_OUT_FILE="${REPORT_DIR}/report_${SLURM_JOB_ID}.txt"
mkdir -p "${REPORT_DIR}"

# --- DETECT HARDWARE CONFIGURATION FROM SLURM ---
NODES=${SLURM_NNODES}
TASKS_PER_NODE=${SLURM_NTASKS_PER_NODE}

if [ -n "$SLURM_NTASKS" ]; then
    MPI_RANKS=$SLURM_NTASKS
else
    MPI_RANKS=$((NODES * TASKS_PER_NODE))
fi

OMP_TH=${SLURM_CPUS_PER_TASK}

# - Print Detected Configuration ---
echo "=================================================="
echo "   Detected SLURM Configuration"
echo "=================================================="
echo "Nodes Allocated: $NODES"
echo "MPI Ranks per Node: $TASKS_PER_NODE"
echo "Total MPI Ranks: $MPI_RANKS"
echo "OpenMP Threads per Rank: $OMP_TH"
echo "=================================================="

# --- Compilation ---
echo "Compiling with architecture optimizations..."
cd "${ROOT_DIR}"
make clean
make energy_storms_mpi_omp

# --- OpenMP Environment Settings ---
export OMP_PLACES=cores
export OMP_PROC_BIND=close
export OMP_NUM_THREADS=$OMP_TH

# --- Execution ---
echo "Starting Simulation"
cd "${TEST_DIR}"

for i in $(seq 1 $NUM_ITERATIONS); do
    echo "TEST 2"
    mpirun -np $MPI_RANKS --map-by ppr:1:numa:pe=${OMP_TH} --bind-to core ${ROOT_DIR}/energy_storms_mpi_omp 20000 ${ROOT_DIR}/testing/test_files/test_02_a30k_p20k_w1 ${ROOT_DIR}/testing/test_files/test_02_a30k_p20k_w2 ${ROOT_DIR}/testing/test_files/test_02_a30k_p20k_w3 ${ROOT_DIR}/testing/test_files/test_02_a30k_p20k_w4 ${ROOT_DIR}/testing/test_files/test_02_a30k_p20k_w5 ${ROOT_DIR}/testing/test_files/test_02_a30k_p20k_w6
done

for i in $(seq 1 $NUM_ITERATIONS); do
    echo "TEST 7"
    mpirun -np $MPI_RANKS --map-by ppr:1:numa:pe=${OMP_TH} --bind-to core ${ROOT_DIR}/energy_storms_mpi_omp 1000000 ${ROOT_DIR}/testing/test_files/test_07_a1M_p5k_w1 ${ROOT_DIR}/testing/test_files/test_07_a1M_p5k_w2 ${ROOT_DIR}/testing/test_files/test_07_a1M_p5k_w3 ${ROOT_DIR}/testing/test_files/test_07_a1M_p5k_w4
done

for i in $(seq 1 $NUM_ITERATIONS); do
    echo "TEST 8"
    mpirun -np $MPI_RANKS --map-by ppr:1:numa:pe=${OMP_TH} --bind-to core ${ROOT_DIR}/energy_storms_mpi_omp 100000000 ${ROOT_DIR}/testing/test_files/test_08_a100M_p1_w1 ${ROOT_DIR}/testing/test_files/test_08_a100M_p1_w2 ${ROOT_DIR}/testing/test_files/test_08_a100M_p1_w3
done

# --- Post-Processing (CSV Generation) ---
sleep 15 # Give SLURM a couple of seconds to flush the final outputs to the .out file. 
echo "Generating CSV from ${OUT_FILE}..."
python3 "${TEST_DIR}/scripts/default_tests_results_to_csv.py" "${OUT_FILE}" "${CSV_OUT_FILE}"
echo "Done! CSV saved to ${CSV_OUT_FILE}"

# --- Post-Processing (Report Generation) ---
echo "Generating Performance and Accuracy Report..."
python3 "${TEST_DIR}/scripts/default_tests_results_to_report.py" "${CSV_OUT_FILE}" "${REPORT_OUT_FILE}"
echo "Report generated at ${REPORT_OUT_FILE}"