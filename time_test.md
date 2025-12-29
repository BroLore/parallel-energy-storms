# Test Sequential

**Test:**
```
./energy_storms_seq 20000 \ 
    test_files/test_02_a30k_p20k_w1 \
    test_files/test_02_a30k_p20k_w2 \
    test_files/test_02_a30k_p20k_w3 \
    test_files/test_02_a30k_p20k_w \
```

**Output:** 
```
Time: 13.225224
Result: 17197 1654.755371 17223 3274.642578 17229 5727.363281 17222 8155.511230 15849 11403.597656 15924 14647.188477
```

## Test MPI OMP (original)
**Test:**   
```
mpirun -np 4 --bind-to none ./energy_storms_mpi_omp 20000    
    test_files/test_02_a30k_p20k_w1 \
    test_files/test_02_a30k_p20k_w2 \
    test_files/test_02_a30k_p20k_w3 \
    test_files/test_02_a30k_p20k_w4 \
    test_files/test_02_a30k_p20k_w5 \
    test_files/test_02_a30k_p20k_w6\
```

**Output:**
```
Time: 17.625911
Result: 17197 1654.755371 17223 3274.642578 17229 5727.363281 17222 8155.511230 15849 11403.597656 15924 14647.188477
```


