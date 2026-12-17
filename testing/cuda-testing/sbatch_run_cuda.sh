#!/bin/bash

#SBATCH --job-name=cuda_run
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --gres=gpu:1

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00

# Saves the output file into 'testing/cuda-testing/slurm_cuda'
# %x = job name, %j = job ID
#SBATCH --output=slurm_cuda/%x_%j.md

# --- Test Configuration (1-9) ---
# Overridable from testing/ with: make run-cuda-tests TEST_NUM=7 BLOCK_SIZE=256
TEST_NUM="${TEST_NUM:-2}"
BLOCK_SIZE="${BLOCK_SIZE:-128}"

# --- Path Setup ---
# sbatch runs a copy of this script, so locate the repo from the submit dir
# (testing/cuda-testing), not from the script's own path.
SCRIPT_DIR="${SLURM_SUBMIT_DIR:-$PWD}"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
BIN="${ROOT_DIR}/energy_storms_cuda"
TF="${ROOT_DIR}/testing/test_files"

# --- Environment Setup ---
mkdir -p "${SCRIPT_DIR}/slurm_cuda"
source /home/guest/init-hpc.sh

# --- COMPILATION ---
# The block size is a compile-time constant (NUM_THREADS_PER_BLOCK).
echo "Block size: ${BLOCK_SIZE}"
make -C "${ROOT_DIR}" clean
make -C "${ROOT_DIR}" energy_storms_cuda CUDA_EXTRA_CFLAGS="-O3 -DNUM_THREADS_PER_BLOCK=${BLOCK_SIZE}"

print_expected_result() {
    local test_key=$1
    local expected

    # Expected values are the sequential reference results (energy_storms_seq).
    case "$test_key" in
        1)    expected="14 10913.346680 26 14270.079102 10 17167.673828 3 31323.224609" ;;
        2)    expected="17197 1654.755371 17223 3274.642578 17229 5727.363281 17222 8155.511230 15849 11403.597656 15924 14647.188477" ;;
        3)    expected="10 12966.631836" ;;
        4)    expected="16 12966.632812" ;;
        5)    expected="9 12829.288086" ;;
        6)    expected="16 12829.288086" ;;
        7)    expected="507805 12177.071289 400548 23157.615234 511786 34230.769531 511786 44824.339844" ;;
        8)    expected="10 0.000080 658423 0.000081 658423 0.000078" ;;
        9_16) expected="5 189.004868" ;;
        9_17) expected="15 193.299606" ;;
        *)    expected="No expected result configured." ;;
    esac

    echo ""
    echo "Expected result for test ${test_key}: ${expected}"
    echo ""
}

run_cuda() {
    srun -N 1 -n 1 "${BIN}" "$@"
}

run_test() {
    local test_num=$1

    if ! [[ "$test_num" =~ ^[1-9]$ ]]; then
        echo "Error: invalid test number $test_num. Valid range is 1 to 9." >&2
        return 1
    fi

    if [ "$test_num" -eq 9 ]; then
        echo "TEST 9 (16):"
        for i in {1..3}; do
            run_cuda 16 "${TF}/test_09_a16-17_p3_w1"
        done
        print_expected_result 9_16

        echo "TEST 9 (17):"
        for i in {1..3}; do
            run_cuda 17 "${TF}/test_09_a16-17_p3_w1"
        done
        print_expected_result 9_17

        return
    fi

    echo "TEST $test_num"
    echo ""

    for i in {1..3}; do
        case "$test_num" in
            1) run_cuda 35 "${TF}"/test_01_a35_p8_w1 "${TF}"/test_01_a35_p7_w2 "${TF}"/test_01_a35_p5_w3 "${TF}"/test_01_a35_p8_w4 ;;
            2) run_cuda 20000 "${TF}"/test_02_a30k_p20k_w{1,2,3,4,5,6} ;;
            3) run_cuda 20 "${TF}/test_03_a20_p4_w1" ;;
            4) run_cuda 20 "${TF}/test_04_a20_p4_w1" ;;
            5) run_cuda 20 "${TF}/test_05_a20_p4_w1" ;;
            6) run_cuda 20 "${TF}/test_06_a20_p4_w1" ;;
            7) run_cuda 1000000 "${TF}"/test_07_a1M_p5k_w{1,2,3,4} ;;
            8) run_cuda 100000000 "${TF}"/test_08_a100M_p1_w{1,2,3} ;;
        esac
    done

    print_expected_result "$test_num"
}

# --- Execution ---
run_test "$TEST_NUM"
