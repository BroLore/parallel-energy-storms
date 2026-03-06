#!/bin/bash

#SBATCH --job-name=cuda_run
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --gres=gpu:1

# --- Job Settings ---
#SBATCH --qos=students_limit
#SBATCH --time=00:30:00

# Saves the output file into the directory 'testing/slurm_cuda'
# %x = job name, %j = job ID
#SBATCH --output=testing/slurm_cuda/%x_%j.md

# --- Test Configuration (0-9) ---
TEST_NUM=2

# --- Environment Setup ---
mkdir -p testing/slurm_cuda
source /home/guest/init-hpc.sh

# --- COMPILATION ---
make clean
make energy_storms_cuda

print_expected_result() {
    local test_key=$1
    local expected

    case "$test_key" in
        1)    expected="14 19098.357422 14 24859.306641 10 30043.429688 3 54815.644531" ;;
        2)    expected="17197 1654.755371 17223 3274.642578 17229 5727.363281 17222 8155.511230 15849 11403.597656 15924 14647.188477" ;;
        3)    expected="10 12966.631836" ;;
        4)    expected="16 12966.632812" ;;
        5)    expected="9 12829.288086" ;;
        6)    expected="16 12829.288086" ;;
        7)    expected="14 12177.071289 14 23157.615234 14 34230.769531 14 44824.339844" ;;
        8)    expected="10 0.000080 10 0.000081 10 0.000078" ;;
        9_16) expected="5 189.004868" ;;
        9_17) expected="15 193.299606" ;;
        *)    expected="No expected result configured." ;;
    esac

    echo ""
    echo "Expected result for test ${test_key}: ${expected}"
    echo ""
}

run_test() {
    local test_num=$1

    if ! [[ "$test_num" =~ ^-?[1-9]+$ ]]; then
        echo "Error: test number must be an integer (1-9). Received: $test_num" >&2
        return 1
    fi

    if [ "$test_num" -lt 1 ] || [ "$test_num" -gt 9 ]; then
        echo "Error: invalid test number $test_num. Valid range is 1 to 9." >&2
        return 1
    fi

    if [ "$test_num" -eq 9 ]; then
        echo "TEST 9 (16):"
        for i in {1..3}; do
            make run_cuda_test_9_size_16
        done
        print_expected_result 9_16

        echo "TEST 9 (17):"
        for i in {1..3}; do
            make run_cuda_test_9_size_17
        done
        print_expected_result 9_17

        return
    fi

    echo "TEST $test_num"
    echo ""
    
    for i in {1..3}; do
        make run_cuda_test_$test_num
    done

    print_expected_result "$test_num"
}

# --- Execution ---
run_test $TEST_NUM