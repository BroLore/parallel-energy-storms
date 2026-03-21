include ../student.mk

# Targets for testing sequential version of the code

run_seq_test_1:
		./energy_storms_seq 35 test_files/test_01_a35_p8_w1 test_files/test_01_a35_p7_w2 test_files/test_01_a35_p5_w3 test_files/test_01_a35_p8_w4

run_seq_test_2:
		./energy_storms_seq 20000 test_files/test_02_a30k_p20k_w1 test_files/test_02_a30k_p20k_w2 test_files/test_02_a30k_p20k_w3 test_files/test_02_a30k_p20k_w4 test_files/test_02_a30k_p20k_w5 test_files/test_02_a30k_p20k_w6

run_seq_test_3:
		./energy_storms_seq 20 test_files/test_03_a20_p4_w1

run_seq_test_4:
		./energy_storms_seq 20 test_files/test_04_a20_p4_w1

run_seq_test_5:
		./energy_storms_seq 20 test_files/test_05_a20_p4_w1

run_seq_test_6:
		./energy_storms_seq 20 test_files/test_06_a20_p4_w1

run_seq_test_7:
		./energy_storms_seq 1000000 test_files/test_07_a1M_p5k_w1 test_files/test_07_a1M_p5k_w2 test_files/test_07_a1M_p5k_w3 test_files/test_07_a1M_p5k_w4

run_seq_test_8:
		./energy_storms_seq 100000000 test_files/test_08_a100M_p1_w1 test_files/test_08_a100M_p1_w2 test_files/test_08_a100M_p1_w3

run_seq_test_9:
		./energy_storms_seq 16 test_files/test_09_a16-17_p3_w1

run_seq_test_10:
		./energy_storms_seq 17 test_files/test_09_a16-17_p3_w1

# Targets for testing MPI/OpenMP version of the code

run_mpi_omp_test_1:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 35 ../test_files/test_01_a35_p8_w1 ../test_files/test_01_a35_p7_w2 ../test_files/test_01_a35_p5_w3 ../test_files/test_01_a35_p8_w4

run_mpi_omp_test_2:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 20000 ../test_files/test_02_a30k_p20k_w1 ../test_files/test_02_a30k_p20k_w2 ../test_files/test_02_a30k_p20k_w3 ../test_files/test_02_a30k_p20k_w4 ../test_files/test_02_a30k_p20k_w5 ../test_files/test_02_a30k_p20k_w6

run_mpi_omp_test_3:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 20 ../test_files/test_03_a20_p4_w1

run_mpi_omp_test_4:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 20 ../test_files/test_04_a20_p4_w1

run_mpi_omp_test_5:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 20 ../test_files/test_05_a20_p4_w1

run_mpi_omp_test_6:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 20 ../test_files/test_06_a20_p4_w1

run_mpi_omp_test_7:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 1000000 ../test_files/test_07_a1M_p5k_w1 ../test_files/test_07_a1M_p5k_w2 ../test_files/test_07_a1M_p5k_w3 ../test_files/test_07_a1M_p5k_w4

run_mpi_omp_test_8:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 100000000 ../test_files/test_08_a100M_p1_w1 ../test_files/test_08_a100M_p1_w2 ../test_files/test_08_a100M_p1_w3

run_mpi_omp_test_9:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 16 ../test_files/test_09_a16-17_p3_w1

run_mpi_omp_test_10:
		mpirun $(MPIRUN_FLAGS) ../energy_storms_mpi_omp 17 ../test_files/test_09_a16-17_p3_w1

# PROFILING OPENMP/MPI VERSION (SCOREP & SCALASCA)

run_profile_mpi_omp_test_2:
	scalasca -analyze mpirun "--map-by ppr:1:numa:pe=4" "--bind-to core" ../scorep_mpi_omp 20000 ../test_files/test_02_a30k_p20k_w1 ../test_files/test_02_a30k_p20k_w2 ../test_files/test_02_a30k_p20k_w3 ../test_files/test_02_a30k_p20k_w4 ../test_files/test_02_a30k_p20k_w5 ../test_files/test_02_a30k_p20k_w6

run_profile_mpi_omp_test_7:
	scalasca -analyze mpirun "--map-by ppr:1:numa:pe=4" "--bind-to core" ../energy_storms_mpi_omp_optimised 20000 ../test_files/test_02_a30k_p20k_w1 ../test_files/test_02_a30k_p20k_w2 ../test_files/test_02_a30k_p20k_w3 ../test_files/test_02_a30k_p20k_w4 ../test_files/test_02_a30k_p20k_w5 ../test_files/test_02_a30k_p20k_w6	

run_profile_mpi_omp_test_8:
	scalasca -analyze mpirun "--map-by ppr:1:numa:pe=4" "--bind-to core" ../energy_storms_mpi_omp_optimised 100000000 ../test_files/test_08_a100M_p1_w1 ../test_files/test_08_a100M_p1_w2 ../test_files/test_08_a100M_p1_w3