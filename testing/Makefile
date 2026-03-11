PYTHON ?= python3
SLURM_RUN_SCRIPT := run_cuda_tests_slurm.sh
SEQUENTIAL_RUN_SCRIPT := run_all_tests_sequential.sh
SEQUENTIAL_CUSTOM_RUN_SCRIPT := run_all_custom_tests_sequential.sh
TEST_NUM ?= 2
TESTS ?= 1 2 3 4 5 6 7 8 9 10

.PHONY: help generate-tests run-tests run-tests-sequential parse-results

help:
	@echo "Available testing targets:"
	@echo "  make generate-tests   # Create custom test suite with test_generator.py"
	@echo "  make run-tests  	   # Submit CUDA benchmark job with Slurm"
	@echo "                        # Example: make run-tests TEST_NUM=7"
	@echo "  make run-tests-sequential"
	@echo "                        # Run tests one at a time waiting for squeue completion"
	@echo "                        # Example: make run-tests-sequential TESTS=\"1 2 5\""
	@echo "                        # Optional: POLL_INTERVAL=10 make run-tests-sequential TESTS=\"1 2 5\""
	@echo "  make run-custom-tests-sequential"
	@echo "                        # Run custom tests one at a time waiting for squeue completion"
	@echo "  make parse-results    # Parse latest test_<test>_csv_to_parse_<jobid>.txt"

generate-tests:
	$(PYTHON) test_generator.py

run-tests:
	mkdir -p slurm_cuda
	sbatch --export=ALL,TEST_NUM=$(TEST_NUM) $(SLURM_RUN_SCRIPT)

run-custom-tests-sequential:
	chmod +x $(SEQUENTIAL_CUSTOM_RUN_SCRIPT)
	./$(SEQUENTIAL_CUSTOM_RUN_SCRIPT)

run-tests-sequential:
	chmod +x $(SEQUENTIAL_RUN_SCRIPT)
	./$(SEQUENTIAL_RUN_SCRIPT) $(TESTS)

parse-results:
	$(PYTHON) pythony.py