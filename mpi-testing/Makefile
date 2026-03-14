include tests.mk

PYTHON ?= python3

.PHONY: help generate-tests run-tests run-custom-tests

help:
	@echo "Available testing targets:"
	@echo "  make generate-tests   # Create custom test suite with test_generator.py"
	@echo "  make run-tests        # Run the standard test suite on the cluster (via Slurm)"
	@echo "  make run-custom-tests # Run the custom test suite on the cluster (via Slurm)"

#TODO: add that run-test also parses the output in a csv file and prints a report with times and checks for correctness.

generate-tests:
	$(PYTHON) scripts/custom_test_generator.py

run-tests:
	sbatch scripts/tests_run_slurm.sh

run-custom-tests:
	sbatch scripts/custom_tests_run_slurm.sh