#!/bin/bash

# CUDA data collector for the generated custom test suites.
# Submit from testing/ with: make run-cuda-custom-tests [BLOCK_SIZE=128] [FIRST_TEST=1]

#SBATCH --job-name=cuda_custom
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --gres=gpu:1

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00

# Saves the output file into 'testing/cuda-testing/slurm_cuda'
# %x = job name, %j = job ID
#SBATCH --output=slurm_cuda/%x-%j.out

# --- ARGUMENT PARSING ---
TEST_TYPE=$1

if [ "$TEST_TYPE" == "custom_tests" ]; then
    NUM_TESTS=100
    TARGET_TEST_DIR="../test_files/custom_tests"
elif [ "$TEST_TYPE" == "fibonacci_tests" ]; then
    NUM_TESTS=169
    TARGET_TEST_DIR="../test_files/custom_fibonacci_tests"
else
    echo "Usage: sbatch custom_tests_run_slurm.sh <custom_tests|fibonacci_tests>"
    echo "Environment: BLOCK_SIZE (default 128), NUM_ITERATIONS (default 5),"
    echo "             FIRST_TEST (default 1), LAST_TEST (default: whole suite)"
    exit 1
fi

BLOCK_SIZE="${BLOCK_SIZE:-128}"
NUM_ITERATIONS="${NUM_ITERATIONS:-5}"
FIRST_TEST="${FIRST_TEST:-1}"
LAST_TEST="${LAST_TEST:-$NUM_TESTS}"

# --- GET DIRECTORY & FILE PATHS ---
# sbatch runs a copy of this script, so locate the repo from the submit dir
# (testing/cuda-testing), not from the script's own path.
SUBMIT_DIR="${SLURM_SUBMIT_DIR:-$PWD}"
ROOT_DIR="$(cd "${SUBMIT_DIR}/../.." && pwd)"
BIN="${ROOT_DIR}/energy_storms_cuda"

CUSTOM_TESTS_DIR="$(realpath -m "${SUBMIT_DIR}/${TARGET_TEST_DIR}")"
SHARED_CSV="${SUBMIT_DIR}/csv_results/${TEST_TYPE}_output.csv"
mkdir -p "${SUBMIT_DIR}/csv_results"

echo "=================================================="
echo "   CUDA Data Collector (tests ${FIRST_TEST}-${LAST_TEST})"
echo "=================================================="
echo "Test Directory: $CUSTOM_TESTS_DIR"
echo "Output CSV:     $SHARED_CSV"
echo "Block Size:     $BLOCK_SIZE"
echo "Iterations:     $NUM_ITERATIONS"
echo "=================================================="

# --- Environment Setup ---
source /home/guest/init-hpc.sh

if [ ! -f "$SHARED_CSV" ]; then
    echo "type,test_num,layer_size,num_particles,block_size,time,result" > "$SHARED_CSV"
fi

# Stop starting new tests after 29 minutes, inside the 30 minute limit.
MAX_RUNTIME_SEC=1740
START_TIME=$SECONDS

# --- Compilation ---
# The block size is a compile-time constant (NUM_THREADS_PER_BLOCK).
echo "Compiling with NUM_THREADS_PER_BLOCK=${BLOCK_SIZE}..."
make -C "${ROOT_DIR}" clean
make -C "${ROOT_DIR}" energy_storms_cuda CUDA_EXTRA_CFLAGS="-O3 -DNUM_THREADS_PER_BLOCK=${BLOCK_SIZE}" || exit 1

# --- Execution Loop ---
for (( TEST = FIRST_TEST; TEST <= LAST_TEST; TEST++ )); do

    if [ $((SECONDS - START_TIME)) -ge $MAX_RUNTIME_SEC ]; then
        echo "Time budget reached. Resume with: make run-cuda-custom-tests BLOCK_SIZE=${BLOCK_SIZE} FIRST_TEST=${TEST}"
        break
    fi

    FOLDER_PATH=$(ls -d "${CUSTOM_TESTS_DIR}"/test_${TEST}_l*_p* 2>/dev/null | head -n 1)
    if [ -z "$FOLDER_PATH" ]; then
        echo "Warning: Folder for test $TEST not found. Skipping..."
        continue
    fi

    FOLDER_NAME=$(basename "$FOLDER_PATH")
    LAYER_SIZE=$(echo "$FOLDER_NAME" | sed -E 's/.*_l([0-9]+)_p.*/\1/')
    NUM_PARTICLES=$(echo "$FOLDER_NAME" | sed -E 's/.*_p([0-9]+).*/\1/')

    echo "[$(date +'%H:%M:%S')] TEST $TEST (Layer: $LAYER_SIZE, Particles: $NUM_PARTICLES)"

    for (( i = 1; i <= NUM_ITERATIONS; i++ )); do
        RAW_OUTPUT=$(srun -N 1 -n 1 "$BIN" "$LAYER_SIZE" "$FOLDER_PATH"/* 2>&1)

        EXEC_TIME=$(echo "$RAW_OUTPUT" | grep "Time:" | awk '{print $2}')
        EXEC_RESULT=$(echo "$RAW_OUTPUT" | grep "Result:" | sed 's/Result: //')

        if [ -n "$EXEC_TIME" ] && [ -n "$EXEC_RESULT" ]; then
            echo "cuda,${TEST},${LAYER_SIZE},${NUM_PARTICLES},${BLOCK_SIZE},${EXEC_TIME},${EXEC_RESULT}" >> "$SHARED_CSV"
            echo "    [run $i: ${EXEC_TIME}s]"
        else
            echo "    [run $i: ERROR, could not capture time/result]"
            echo "$RAW_OUTPUT"
        fi
    done
done

echo "=================================================="
echo "Done. Data saved to $SHARED_CSV"
