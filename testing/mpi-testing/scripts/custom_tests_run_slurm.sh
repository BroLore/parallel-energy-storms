#!/bin/bash

# Specific Configuration for 4 Node cluster with AMD EPYC (Naples)

#SBATCH --job-name=mpi_waves
#SBATCH --nodes=1                   # 4 Compute Nodes (Always reserve max)
#SBATCH --ntasks-per-node=8         # 8 MPI Ranks per node (1 per NUMA node)
#SBATCH --cpus-per-task=4           # 4 Cores per Rank (for OpenMP)            
#SBATCH --exclusive                 # Ensure no other jobs interfere with memory bandwidth

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00

# Saves the output file into the directory 'slurm_mpi'
# %x = job name, %j = job ID
#SBATCH --output=sbatch_results/%x-%j.out

# --- ARGUMENT PARSING ---
TEST_TYPE=$1

if [ -z "$TEST_TYPE" ]; then
    echo "Usage: sbatch custom_tests_run_slurm.sh <test_type>"
    echo "    - test_type: 'custom_tests' or 'fibonacci_tests'"
    echo "Example: sbatch custom_tests_run_slurm.sh custom_tests"
    exit 1
fi

if [ "$TEST_TYPE" == "custom_tests" ]; then
    NUM_TESTS=100
    TARGET_TEST_DIR="../../test_files/custom_tests"
    SHARED_CSV="csv_results/custom_tests_output.csv"
elif [ "$TEST_TYPE" == "fibonacci_tests" ]; then
    NUM_TESTS=169
    TARGET_TEST_DIR="../../test_files/custom_fibonacci_tests"
    SHARED_CSV="csv_results/fibonacci_tests_output.csv"
else
    echo "Error: Invalid test type '$TEST_TYPE'. Use 'custom_tests' or 'fibonacci_tests'."
    exit 1
fi

# --- GET DIRECTORY & FILE PATHS ---
SUBMIT_DIR="${SLURM_SUBMIT_DIR}"
ROOT_DIR="$(cd "${SUBMIT_DIR}/../.." && pwd)"

# Resolve the target directory and CSV path dynamically
CUSTOM_TESTS_DIR="$(realpath -m "${SUBMIT_DIR}/${TARGET_TEST_DIR}")"
SHARED_CSV="$(realpath -m "${SUBMIT_DIR}/${SHARED_CSV}")"

echo "=================================================="
echo "   Scaling MPI/OMP Data Collector (1-${NUM_TESTS} Loop)"
echo "=================================================="
echo "Test Directory: $CUSTOM_TESTS_DIR"
echo "Output CSV: $SHARED_CSV"
echo "=================================================="

# --- Environment Setup ---
source /home/guest/init-hpc.sh

if [ ! -f "$SHARED_CSV" ]; then 
    echo "test_num,layer_size,num_particles,time,result,total_mpi_ranks,omp_threads,total_cores" > "$SHARED_CSV"
fi

# Set internal timer (29 minutes = 1740 seconds)
MAX_RUNTIME_SEC=1740
START_TIME=$SECONDS
CURRENT_TEST=1

# --- Compilation ---
echo "Compiling with architecture optimizations..."
cd "${ROOT_DIR}"
make clean
make energy_storms_mpi_omp

# --- DETECT HARDWARE CONFIGURATION FROM SLURM ---
# SLURM automatically injects these variables based on your sbatch flags
NODES=${SLURM_NNODES:-1}
TASKS_PER_NODE=${SLURM_NTASKS_PER_NODE:-8}

if [ -n "$SLURM_NTASKS" ]; then
    MPI_RANKS=$SLURM_NTASKS
else
    MPI_RANKS=$((NODES * TASKS_PER_NODE))
fi

OMP_TH=${SLURM_CPUS_PER_TASK:-4}
TOTAL_CORES=$((MPI_RANKS * OMP_TH))

# --- OpenMP Environment Settings ---
export OMP_PLACES=cores
export OMP_PROC_BIND=close
export OMP_NUM_THREADS=$OMP_TH

echo "Detected SLURM Config: $NODES Nodes, $MPI_RANKS MPI Ranks, $OMP_TH OMP Threads per rank ($TOTAL_CORES Cores total)"

# --- Execution Loop ---
echo "Starting Simulation Runs"
cd "${SUBMIT_DIR}"

while [ $((SECONDS - START_TIME)) -lt $MAX_RUNTIME_SEC ]; do
    
    FOLDER_PATH=$(ls -d ${CUSTOM_TESTS_DIR}/test_${CURRENT_TEST}_l*_p* 2>/dev/null | head -n 1)
    
    if [ -n "$FOLDER_PATH" ]; then
        FOLDER_NAME=$(basename "$FOLDER_PATH")
        LAYER_SIZE=$(echo "$FOLDER_NAME" | sed -E 's/.*_l([0-9]+)_p.*/\1/')
        NUM_PARTICLES=$(echo "$FOLDER_NAME" | sed -E 's/.*_p([0-9]+).*/\1/')
        
        echo "[$(date +'%H:%M:%S')] Running TEST $CURRENT_TEST (Layer: $LAYER_SIZE, Particles: $NUM_PARTICLES) on $TOTAL_CORES cores..."
        
        # Run the simulation using the detected configuration
        RAW_OUTPUT=$(mpirun -np $MPI_RANKS --map-by ppr:1:numa:pe=${OMP_TH} --bind-to core "${ROOT_DIR}/energy_storms_mpi_omp" $LAYER_SIZE $FOLDER_PATH/* 2>&1)
        
        # Parse the execution time and result
        EXEC_TIME=$(echo "$RAW_OUTPUT" | grep "Time:" | awk '{print $2}')
        EXEC_RESULT=$(echo "$RAW_OUTPUT" | grep "Result:" | sed 's/Result: //')
        
        # Append to the shared CSV safely, including the hardware columns
        if [ -n "$EXEC_TIME" ] && [ -n "$EXEC_RESULT" ]; then
            echo "${CURRENT_TEST},${LAYER_SIZE},${NUM_PARTICLES},${EXEC_TIME},${EXEC_RESULT},${MPI_RANKS},${OMP_TH},${TOTAL_CORES}" >> "$SHARED_CSV"
            echo "    [Done in ${EXEC_TIME}s]"
        else
            echo "    [ERROR: Failed to capture time/result]"
        fi
    else
        echo "Warning: Folder for test $CURRENT_TEST not found. Skipping..."
    fi

    # Increment the counter and loop back if necessary
    CURRENT_TEST=$((CURRENT_TEST + 11))
    
    if [ $CURRENT_TEST -gt "$NUM_TESTS" ]; then
        echo "--> Reached test $NUM_TESTS. Looping back to test 1!"
        CURRENT_TEST=1
    fi

done

echo "=================================================="
echo "Graceful shutdown complete. Data saved to $SHARED_CSV"
