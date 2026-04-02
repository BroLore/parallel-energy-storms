include tests.mk

PYTHON ?= python3

.PHONY: help generate-tests run-tests run-custom-tests

help:
	@echo "Available testing targets:"
	@echo "  make generate-tests   # Create custom test suite with test_generator.py"
	@echo "  make run-tests        # Run the standard test suite on the cluster (via Slurm)"
	@echo "  make run-custom-tests # Run the custom test suite on the cluster (via Slurm)"

# --- Test generation target

generate-tests:
	$(PYTHON) scripts/custom_tests_generator.py

# --- Sequential test targets

run-sequential-custom-tests:
	sbatch scripts/sequential_run.sh custom_tests

run-sequential-fibonacci-tests:
	sbatch scripts/sequential_run.sh fibonacci_tests

# --- Parallel test targets

run-tests:
	sbatch scripts/tests_run_slurm.sh

run-parallel-custom-tests:
	sbatch scripts/custom_tests_run_slurm.sh custom_tests

run-parallel-fibonacci-tests:
	sbatch scripts/custom_tests_run_slurm.sh fibonacci_tests

# --- Plotting targets

plot-custom-tests:
	$(PYTHON) scripts/custom_tests_plots.py csv_results/custom_tests_output.csv plots/custom_tests

plot-fibonacci-tests:
	$(PYTHON) scripts/custom_tests_plots.py csv_results/fibonacci_tests_output.csv plots/fibonacci_tests

# --- Profiling targets
perf-profile-mpi-omp: # For Cache Analysis
	sbatch scripts/perf_profile_mpi_omp_slurm.sh

perf-profile-seq: # For Cache Analysis
	sbatch scripts/perf_profile_seq_slurm.sh