# Unified testing harness Makefile.
#
# Cluster only: the direct run_*_test_* targets need mpirun/perf, and the
# Slurm targets need sbatch. student.mk (repo root) provides MPIRUN_FLAGS and
# the OMP_* environment exports.
#
# Paths here are relative to this directory (testing/):
#   binaries   -> ../energy_storms_{seq,mpi_omp,cuda}
#   test data  -> test_files/...
# The Slurm/plot rules cd into their subdirectory first, because those scripts
# derive ROOT_DIR/TEST_DIR from SLURM_SUBMIT_DIR and the plotting scripts read
# csv_results/ and write plots/ relative to the working directory. Slurm opens
# the job's --output file before the script runs, so each Slurm rule creates
# that directory first.

include ../student.mk

# Use the repo's .venv if there is one (see requirements.txt). The path is made
# absolute because the plot rules cd into a subdirectory before running it.
PYTHON     ?= $(if $(wildcard ../.venv/bin/python),$(abspath ../.venv/bin/python),python3)
TEST_NUM   ?= 2
BLOCK_SIZE ?= 128
FIRST_TEST ?= 1

.PHONY: help generate-tests \
        run_seq_test_1 run_seq_test_2 run_seq_test_3 run_seq_test_4 run_seq_test_5 \
        run_seq_test_6 run_seq_test_7 run_seq_test_8 run_seq_test_9 run_seq_test_10 \
        run_mpi_omp_test_1 run_mpi_omp_test_2 run_mpi_omp_test_3 run_mpi_omp_test_4 \
        run_mpi_omp_test_5 run_mpi_omp_test_6 run_mpi_omp_test_7 run_mpi_omp_test_8 \
        run_mpi_omp_test_9 run_mpi_omp_test_10 \
        run_cuda_test_1 run_cuda_test_2 run_cuda_test_3 run_cuda_test_4 run_cuda_test_5 \
        run_cuda_test_6 run_cuda_test_7 run_cuda_test_8 run_cuda_test_9 run_cuda_test_10 \
        run_seq_perf_profile_test run_perf_profile_test_2 run_perf_profile_test_heavy \
        run-mpi-omp-default-tests run-mpi-omp-custom-tests run-mpi-omp-fibonacci-tests \
        run-cuda-tests run-cuda-custom-tests run-cuda-fibonacci-tests run-cuda-profile \
        plot-heatmap-custom-tests plot-heatmap-fibonacci-tests plot-scaling-custom-tests \
        plot-cuda-heatmap-custom-tests plot-cuda-scaling-custom-tests plot-seq-treemap \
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
	@echo "    make run_cuda_test_1 .. run_cuda_test_10     # via srun"
	@echo "    make run_seq_perf_profile_test / run_perf_profile_test_2 / run_perf_profile_test_heavy"
	@echo ""
	@echo "  Slurm jobs"
	@echo "    make run-mpi-omp-default-tests     # standard tests 2/7/8"
	@echo "    make run-mpi-omp-custom-tests      # custom suite"
	@echo "    make run-mpi-omp-fibonacci-tests   # fibonacci suite"
	@echo "    make run-cuda-tests TEST_NUM=7 [BLOCK_SIZE=256]   # default TEST_NUM=2, BLOCK_SIZE=128"
	@echo "    make run-cuda-custom-tests [BLOCK_SIZE=..] [FIRST_TEST=..]"
	@echo "    make run-cuda-fibonacci-tests [BLOCK_SIZE=..] [FIRST_TEST=..]"
	@echo "    make run-cuda-profile            # nsys"
	@echo ""
	@echo "  Plotting (needs the packages in requirements.txt, e.g. in ../.venv)"
	@echo "    make plot-heatmap-custom-tests / plot-heatmap-fibonacci-tests"
	@echo "    make plot-scaling-custom-tests"
	@echo "    make plot-cuda-heatmap-custom-tests [BLOCK_SIZE=..] / plot-cuda-scaling-custom-tests"
	@echo "    make plot-seq-treemap            # needs plotly + kaleido"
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

# --- CUDA (direct, via srun) -----------------------------------------------

run_cuda_test_1:
		srun -N 1 -n 1 ../energy_storms_cuda 35 test_files/test_01_a35_p8_w1 test_files/test_01_a35_p7_w2 test_files/test_01_a35_p5_w3 test_files/test_01_a35_p8_w4

run_cuda_test_2:
		srun -N 1 -n 1 ../energy_storms_cuda 20000 test_files/test_02_a30k_p20k_w1 test_files/test_02_a30k_p20k_w2 test_files/test_02_a30k_p20k_w3 test_files/test_02_a30k_p20k_w4 test_files/test_02_a30k_p20k_w5 test_files/test_02_a30k_p20k_w6

run_cuda_test_3:
		srun -N 1 -n 1 ../energy_storms_cuda 20 test_files/test_03_a20_p4_w1

run_cuda_test_4:
		srun -N 1 -n 1 ../energy_storms_cuda 20 test_files/test_04_a20_p4_w1

run_cuda_test_5:
		srun -N 1 -n 1 ../energy_storms_cuda 20 test_files/test_05_a20_p4_w1

run_cuda_test_6:
		srun -N 1 -n 1 ../energy_storms_cuda 20 test_files/test_06_a20_p4_w1

run_cuda_test_7:
		srun -N 1 -n 1 ../energy_storms_cuda 1000000 test_files/test_07_a1M_p5k_w1 test_files/test_07_a1M_p5k_w2 test_files/test_07_a1M_p5k_w3 test_files/test_07_a1M_p5k_w4

run_cuda_test_8:
		srun -N 1 -n 1 ../energy_storms_cuda 100000000 test_files/test_08_a100M_p1_w1 test_files/test_08_a100M_p1_w2 test_files/test_08_a100M_p1_w3

run_cuda_test_9:
		srun -N 1 -n 1 ../energy_storms_cuda 16 test_files/test_09_a16-17_p3_w1

run_cuda_test_10:
		srun -N 1 -n 1 ../energy_storms_cuda 17 test_files/test_09_a16-17_p3_w1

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

run-mpi-omp-default-tests:
	mkdir -p mpi-testing/sbatch_results
	cd mpi-testing && sbatch scripts/default_tests_run_slurm.sh

run-mpi-omp-custom-tests:
	mkdir -p mpi-testing/sbatch_results mpi-testing/csv_results
	cd mpi-testing && sbatch scripts/custom_tests_run_slurm.sh custom_tests

run-mpi-omp-fibonacci-tests:
	mkdir -p mpi-testing/sbatch_results mpi-testing/csv_results
	cd mpi-testing && sbatch scripts/custom_tests_run_slurm.sh fibonacci_tests

run-cuda-tests:
	mkdir -p cuda-testing/slurm_cuda
	cd cuda-testing && sbatch --export=ALL,TEST_NUM=$(TEST_NUM),BLOCK_SIZE=$(BLOCK_SIZE) sbatch_run_cuda.sh

run-cuda-custom-tests:
	mkdir -p cuda-testing/slurm_cuda
	cd cuda-testing && sbatch --export=ALL,BLOCK_SIZE=$(BLOCK_SIZE),FIRST_TEST=$(FIRST_TEST) scripts/custom_tests_run_slurm.sh custom_tests

run-cuda-fibonacci-tests:
	mkdir -p cuda-testing/slurm_cuda
	cd cuda-testing && sbatch --export=ALL,BLOCK_SIZE=$(BLOCK_SIZE),FIRST_TEST=$(FIRST_TEST) scripts/custom_tests_run_slurm.sh fibonacci_tests

run-cuda-profile:
	mkdir -p cuda-testing/slurm_cuda
	cd cuda-testing && sbatch sbatch_profile_cuda.sh

# --- Plotting --------------------------------------------------------------
# Plotting scripts write to plots/ and read csv_results/ relative to CWD.

plot-heatmap-custom-tests:
	cd mpi-testing && $(PYTHON) scripts/custom_tests_heatmap_plots.py csv_results/custom_tests_output.csv plots/custom_tests

plot-heatmap-fibonacci-tests:
	cd mpi-testing && $(PYTHON) scripts/custom_tests_heatmap_plots.py csv_results/fibonacci_tests_output.csv plots/fibonacci_tests

plot-scaling-custom-tests:
	cd mpi-testing && $(PYTHON) scripts/custom_tests_scaling_plots.py csv_results/custom_tests_output.csv plots

plot-cuda-heatmap-custom-tests:
	cd cuda-testing && $(PYTHON) scripts/custom_tests_heatmap_plots.py csv_results/custom_tests_output.csv plots $(BLOCK_SIZE)

plot-cuda-scaling-custom-tests:
	cd cuda-testing && $(PYTHON) scripts/custom_tests_scaling_plots.py csv_results/custom_tests_output.csv plots

plot-seq-treemap:
	cd seq-testing && $(PYTHON) scripts/treemap_plot_generator.py

# --- Profiling (Slurm) -----------------------------------------------------

perf-profile-mpi-omp:
	mkdir -p mpi-testing/sbatch_results
	cd mpi-testing && sbatch scripts/perf_profile_mpi_omp_slurm.sh

perf-profile-seq:
	mkdir -p seq-testing/sbatch_results
	cd seq-testing && sbatch scripts/perf_profile_seq_slurm.sh
