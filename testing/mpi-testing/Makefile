include tests.mk

PYTHON ?= python3

.PHONY: help generate-tests run-parallel-default-tests run-parallel-custom-tests \
        run-parallel-fibonacci-tests plot-heatmap-custom-tests plot-heatmap-fibonacci-tests \
        plot-scaling-custom-tests perf-profile-mpi-omp perf-profile-seq

help:
	@echo "Available MPI/OpenMP testing targets (cluster only):"
	@echo "  make run_mpi_omp_test_1 .. run_mpi_omp_test_10"
	@echo "  make generate-tests              # create custom + fibonacci test suites"
	@echo "  make run-parallel-default-tests  # standard tests 2/7/8 via Slurm"
	@echo "  make run-parallel-custom-tests   # custom suite via Slurm"
	@echo "  make run-parallel-fibonacci-tests"
	@echo "  make plot-heatmap-custom-tests / plot-heatmap-fibonacci-tests"
	@echo "  make plot-scaling-custom-tests"
	@echo "  make perf-profile-mpi-omp / perf-profile-seq"

# --- Test generation target

generate-tests:
	$(PYTHON) scripts/custom_tests_generator.py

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

perf-profile-seq: # For Cache Analysis (delegates to ../seq-testing)
	$(MAKE) -C ../seq-testing perf-profile
