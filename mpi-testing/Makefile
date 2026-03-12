include tests.mk

PYTHON ?= python3
SLURM_RUN_SCRIPT := run_cuda_tests_slurm.sh

.PHONY: help generate-tests

help:
	@echo "Available testing targets:"
	@echo "  make generate-tests   # Create custom test suite with test_generator.py"
	
generate-tests:
	$(PYTHON) scripts/test_generator.py