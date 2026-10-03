# Unified testing harness Makefile.
#
# Cluster only: the direct run_*_test_* targets need mpirun/perf, and the
# Slurm targets need sbatch. student.mk (repo root) provides MPIRUN_FLAGS and
# the OMP_* environment exports.
#
# Paths here are relative to this directory (testing/):
#   binaries   -> ../energy_storms_{seq,mpi_omp}
#   test data  -> test_files/...
# The Slurm/plot rules cd into their subdirectory first, because those scripts
# derive ROOT_DIR/TEST_DIR from SLURM_SUBMIT_DIR and the plotting scripts write
# to plots/ relative to the working directory.

include ../student.mk

PYTHON   ?= python3
TEST_NUM ?= 2

.PHONY: help generate-tests \
        run_seq_test_1 run_seq_test_2 run_seq_test_3 run_seq_test_4 run_seq_test_5 \
        run_seq_test_6 run_seq_test_7 run_seq_test_8 run_seq_test_9 run_seq_test_10 \
        run_mpi_omp_test_1 run_mpi_omp_test_2 run_mpi_omp_test_3 run_mpi_omp_test_4 \
        run_mpi_omp_test_5 run_mpi_omp_test_6 run_mpi_omp_test_7 run_mpi_omp_test_8 \
        run_mpi_omp_test_9 run_mpi_omp_test_10 \
        run_seq_perf_profile_test run_perf_profile_test_2 run_perf_profile_test_heavy \
        run-parallel-default-tests run-parallel-custom-tests run-parallel-fibonacci-tests \
        run-cuda-tests run-cuda-profile \
        plot-heatmap-custom-tests plot-heatmap-fibonacci-tests plot-scaling-custom-tests \
        perf-profile-mpi-omp perf-profile-seq

help:
	@echo "Testing harness (cluster only). Run from testing/:"
	@echo ""
	@echo "  Generation"
	@echo "    make generate-tests              # create custom + fibonacci test suites"
	@echo ""
	@echo "  Direct runs (no Slurm)"
	@echo "    make run_seq_test_1 .. run_seq_test_10   # sequential reference"
	@echo "    make run_mpi_omp_test_1 .. run_mpi_omp_test_10"
	@echo "    make run_seq_perf_profile_test / run_perf_profile_test_2 / run_perf_profile_test_heavy"
	@echo ""
	@echo "  Slurm jobs"
	@echo "    make run-parallel-default-tests  # standard tests 2/7/8 via Slurm"
	@echo "    make run-parallel-custom-tests   # custom suite via Slurm"
	@echo "    make run-parallel-fibonacci-tests"
	@echo "    make run-cuda-tests TEST_NUM=7   # default TEST_NUM=2"
	@echo "    make run-cuda-profile            # nsys"
	@echo ""
	@echo "  Plotting"
	@echo "    make plot-heatmap-custom-tests / plot-heatmap-fibonacci-tests"
	@echo "    make plot-scaling-custom-tests"
	@echo ""
	@echo "  Profiling"
	@echo "    make perf-profile-mpi-omp / perf-profile-seq"

# --- Test generation -------------------------------------------------------

generate-tests:
	$(PYTHON) tests_generators/custom_tests_generator.py

# --- Sequential reference (direct) -----------------------------------------

run_seq_test_1:
		../energy_storms_seq 35 test_files/test_01_a35_p8_w1 test_files/test_01_a35_p7_w2 test_files/test_01_a35_p5_w3 test_files/test_01_a35_p8_w4

run_seq_test_2:
		../energy_storms_seq 20000 test_files/test_02_a30k_p20k_w1 test_files/test_02_a30k_p20k_w2 test_files/test_02_a30k_p20k_w3 test_files/test_02_a30k_p20k_w4 test_files/test_02_a30k_p20k_w5 test_files/test_02_a30k_p20k_w6

run_seq_test_3:
		../energy_storms_seq 20 test_files/test_03_a20_p4_w1

run_seq_test_4:
		../energy_storms_seq 20 test_files/test_04_a20_p4_w1

run_seq_test_5:
		../energy_storms_seq 20 test_files/test_05_a20_p4_w1

run_seq_test_6:
		../energy_storms_seq 20 test_files/test_06_a20_p4_w1

run_seq_test_7:
		../energy_storms_seq 1000000 test_files/test_07_a1M_p5k_w1 test_files/test_07_a1M_p5k_w2 test_files/test_07_a1M_p5k_w3 test_files/test_07_a1M_p5k_w4

run_seq_test_8:
		../energy_storms_seq 100000000 test_files/test_08_a100M_p1_w1 test_files/test_08_a100M_p1_w2 test_files/test_08_a100M_p1_w3

run_seq_test_9:
		../energy_storms_seq 16 test_files/test_09_a16-17_p3_w1

run_seq_test_10:
		../energy_storms_seq 17 test_files/test_09_a16-17_p3_w1

# --- MPI/OpenMP (direct) ---------------------------------------------------

run_mpi_omp_test_1:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 35 test_files/test_01_a35_p8_w1 test_files/test_01_a35_p7_w2 test_files/test_01_a35_p5_w3 test_files/test_01_a35_p8_w4

run_mpi_omp_test_2:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 20000 test_files/test_02_a30k_p20k_w1 test_files/test_02_a30k_p20k_w2 test_files/test_02_a30k_p20k_w3 test_files/test_02_a30k_p20k_w4 test_files/test_02_a30k_p20k_w5 test_files/test_02_a30k_p20k_w6

run_mpi_omp_test_3:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 20 test_files/test_03_a20_p4_w1

run_mpi_omp_test_4:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 20 test_files/test_04_a20_p4_w1

run_mpi_omp_test_5:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 20 test_files/test_05_a20_p4_w1

run_mpi_omp_test_6:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 20 test_files/test_06_a20_p4_w1

run_mpi_omp_test_7:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 1000000 test_files/test_07_a1M_p5k_w1 test_files/test_07_a1M_p5k_w2 test_files/test_07_a1M_p5k_w3 test_files/test_07_a1M_p5k_w4

run_mpi_omp_test_8:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 100000000 test_files/test_08_a100M_p1_w1 test_files/test_08_a100M_p1_w2 test_files/test_08_a100M_p1_w3

run_mpi_omp_test_9:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 16 test_files/test_09_a16-17_p3_w1

run_mpi_omp_test_10:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 17 test_files/test_09_a16-17_p3_w1

# --- Profiling (direct) ----------------------------------------------------

run_seq_perf_profile_test:
		perf stat -e cache-references,cache-misses ../energy_storms_seq 20000 test_files/test_02_a30k_p20k_w1 test_files/test_02_a30k_p20k_w2 test_files/test_02_a30k_p20k_w3 test_files/test_02_a30k_p20k_w4 test_files/test_02_a30k_p20k_w5 test_files/test_02_a30k_p20k_w6

run_perf_profile_test_2:
		mpirun $(MPIRUN_FLAGS) perf stat -e cache-references,cache-misses ../energy_storms_mpi_omp 20000 test_files/test_02_a30k_p20k_w1 test_files/test_02_a30k_p20k_w2 test_files/test_02_a30k_p20k_w3 test_files/test_02_a30k_p20k_w4 test_files/test_02_a30k_p20k_w5 test_files/test_02_a30k_p20k_w6

run_perf_profile_test_heavy:
		mpirun $(MPIRUN_FLAGS) perf stat -e cache-references,cache-misses ../energy_storms_mpi_omp 1048576 test_files/custom_tests/test_100_l1048576_p1048576/*

# --- Slurm jobs ------------------------------------------------------------
# cd into the target subdir so SLURM_SUBMIT_DIR (and the scripts' ../.. paths)
# resolve correctly.

run-parallel-default-tests:
	cd mpi-testing && sbatch scripts/default_tests_run_slurm.sh

run-parallel-custom-tests:
	cd mpi-testing && sbatch scripts/custom_tests_run_slurm.sh custom_tests

run-parallel-fibonacci-tests:
	cd mpi-testing && sbatch scripts/custom_tests_run_slurm.sh fibonacci_tests

run-cuda-tests:
	cd cuda-testing && sbatch --export=ALL,TEST_NUM=$(TEST_NUM) sbatch_run_cuda.sh

run-cuda-profile:
	cd cuda-testing && sbatch sbatch_profile_cuda.sh

# --- Plotting --------------------------------------------------------------
# Plotting scripts write to plots/ and read csv_results/ relative to CWD.

plot-heatmap-custom-tests:
	cd mpi-testing && $(PYTHON) scripts/custom_tests_heatmap_plots.py csv_results/custom_tests_output.csv plots/custom_tests

plot-heatmap-fibonacci-tests:
	cd mpi-testing && $(PYTHON) scripts/custom_tests_heatmap_plots.py csv_results/fibonacci_tests_output.csv plots/fibonacci_tests

plot-scaling-custom-tests:
	cd mpi-testing && $(PYTHON) scripts/custom_tests_scaling_plots.py csv_results/custom_tests_output.csv plots/custom_tests

# --- Profiling (Slurm) -----------------------------------------------------

perf-profile-mpi-omp:
	cd mpi-testing && sbatch scripts/perf_profile_mpi_omp_slurm.sh

perf-profile-seq:
	cd seq-testing && sbatch scripts/perf_profile_seq_slurm.sh
