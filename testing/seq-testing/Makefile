include tests.mk

.PHONY: help perf-profile

help:
	@echo "Sequential reference test targets (cluster only):"
	@echo "  make run_seq_test_1 .. run_seq_test_10"
	@echo "  make run_seq_perf_profile_test"
	@echo "  make perf-profile   # submit the perf-profiling Slurm job"

perf-profile:
	sbatch scripts/perf_profile_seq_slurm.sh
