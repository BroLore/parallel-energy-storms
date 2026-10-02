TEST_NUM ?= 2

.PHONY: run-tests run-profile

run-tests:
	sbatch --export=ALL,TEST_NUM=$(TEST_NUM) sbatch_run_cuda.sh

run-profile:
	sbatch sbatch_profile_cuda.sh
