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
    TARGET_TEST_DIR="../test_files/custom_tests"
    SHARED_CSV="csv_results/custom_tests_output.csv"
elif [ "$TEST_TYPE" == "fibonacci_tests" ]; then
    NUM_TESTS=169
    TARGET_TEST_DIR="../test_files/fibonacci_tests"
    SHARED_CSV="csv_results/fibonacci_tests_output.csv"
else
    echo "Error: Invalid test type '$TEST_TYPE'. Use 'custom_tests' or 'fibonacci_tests'."
    exit 1
fi

# --- GET DIRECTORY & FILE PATHS ---
# We use SLURM_SUBMIT_DIR as the base to resolve relative paths passed from the Makefile
SUBMIT_DIR="${SLURM_SUBMIT_DIR}"
ROOT_DIR="$(cd "${SUBMIT_DIR}/.." && pwd)"

# Resolve the target directory and CSV path dynamically
CUSTOM_TESTS_DIR="$(realpath -m "${SUBMIT_DIR}/${TARGET_TEST_DIR}")"
SHARED_CSV="$(realpath -m "${SUBMIT_DIR}/${SHARED_CSV}")"

echo "=================================================="
echo "   Sequential MPI Data Collector (1-${NUM_TESTS} Loop)"
echo "=================================================="
echo "Test Directory: $CUSTOM_TESTS_DIR"
echo "Output CSV: $SHARED_CSV"
echo "=================================================="


# --- Environment Setup ---
source /home/guest/init-hpc.sh

if [ ! -f "$SHARED_CSV" ]; then # Initialize the CSV header safely
    echo "test_num,layer_size,num_particles,time,result" > "$SHARED_CSV"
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

# --- OpenMP Environment Settings ---
export OMP_NUM_THREADS=4
export OMP_PLACES=cores
export OMP_PROC_BIND=close

# --- Execution Loop ---
echo "Starting Simulation"
cd "${SUBMIT_DIR}"

while [ $((SECONDS - START_TIME)) -lt $MAX_RUNTIME_SEC ]; do
    
    # Find the folder for the CURRENT_TEST inside the dynamic directory
    FOLDER_PATH=$(ls -d ${CUSTOM_TESTS_DIR}/test_${CURRENT_TEST}_l*_p* 2>/dev/null | head -n 1)
    
    if [ -n "$FOLDER_PATH" ]; then
        FOLDER_NAME=$(basename "$FOLDER_PATH")
        LAYER_SIZE=$(echo "$FOLDER_NAME" | sed -E 's/.*_l([0-9]+)_p.*/\1/')
        NUM_PARTICLES=$(echo "$FOLDER_NAME" | sed -E 's/.*_p([0-9]+).*/\1/')
        
        echo "[$(date +'%H:%M:%S')] Running TEST $CURRENT_TEST (Layer: $LAYER_SIZE, Particles: $NUM_PARTICLES)"
        
        # Run the simulation
        RAW_OUTPUT=$(mpirun --map-by ppr:1:numa:pe=4 --bind-to core "${ROOT_DIR}/energy_storms_mpi_omp" $LAYER_SIZE $FOLDER_PATH/* 2>&1)
        
        # Parse the execution time and result
        EXEC_TIME=$(echo "$RAW_OUTPUT" | grep "Time:" | awk '{print $2}')
        EXEC_RESULT=$(echo "$RAW_OUTPUT" | grep "Result:" | sed 's/Result: //')
        
        # Append to the shared CSV safely
        if [ -n "$EXEC_TIME" ] && [ -n "$EXEC_RESULT" ]; then
            echo "${CURRENT_TEST},${LAYER_SIZE},${NUM_PARTICLES},${EXEC_TIME},${EXEC_RESULT}" >> "$SHARED_CSV"
            echo " -> Completed in ${EXEC_TIME}s"
        else
            echo " -> ERROR: Failed to capture time/result for test $CURRENT_TEST"
        fi
    else
        echo "Warning: Folder for test $CURRENT_TEST not found. Skipping..."
    fi

    # Increment the counter and loop back if necessary
    CURRENT_TEST=$((CURRENT_TEST + 1))
    
    if [ $CURRENT_TEST -gt "$NUM_TESTS" ]; then
        echo "--> Reached test $NUM_TESTS. Looping back to test 1!"
        CURRENT_TEST=1
    fi

done

echo "=================================================="
echo "Time limit reached (29 mins). Shutting down gracefully!"