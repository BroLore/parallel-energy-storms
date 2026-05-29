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

make run-seq-tests:
	sbatch scripts/run_seq_default_tests.sh

# --- Parallel test targets

run-parallel-default-tests:
	sbatch scripts/default_tests_run_slurm.sh

run-parallel-custom-tests:
	sbatch scripts/custom_tests_run_slurm.sh custom_tests

run-parallel-fibonacci-tests:
	sbatch scripts/custom_tests_run_slurm.sh fibonacci_tests

# --- Plotting targets

plot-heatmap-custom-tests:
	$(PYTHON) scripts/custom_tests_heatmap_plots.py csv_results/custom_tests_output.csv plots/custom_tests

plot-heatmap-fibonacci-tests:
	$(PYTHON) scripts/custom_tests_heatmap_plots.py csv_results/fibonacci_tests_output.csv plots/fibonacci_tests

plot-scaling-custom-tests:
	$(PYTHON) scripts/custom_tests_scaling_plots.py csv_results/custom_tests_output.csv plots/custom_tests

# --- Profiling targets
perf-profile-mpi-omp: # For Cache Analysis
	sbatch scripts/perf_profile_mpi_omp_slurm.sh

perf-profile-seq: # For Cache Analysis
	sbatch scripts/perf_profile_seq_slurm.sh