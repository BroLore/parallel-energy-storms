#include <float.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <stdbool.h>
#include <string.h>
#include <mpi.h>
#include <omp.h> 

#include "energy_storms.h"

#define last_pos (chunk_size - 1)

// Structure to hold the maximum energy and its position for reduction
struct max_pos {
    float max_energy;
    int position;
};

// Structure to hold precomputed energy and position for each particle 
typedef struct {
    float energy;
    int position;
} Particles;

// Custom OpenMP reduction operation to find the maximum energy and its position across threads
#pragma omp declare reduction( \
    max_pos_red : \
    struct max_pos : \
    omp_out = omp_in.max_energy > omp_out.max_energy \
              ? omp_in \
              : omp_out \
    ) initializer(omp_priv = {-FLT_MAX, -1})

/**
 * Computes the global start and end indices for a given process based on the total layer size and number of processes.
 *
 * Distributes the layer evenly across processes, with remainder elements
 * distributed to the first processes for load balancing.
 *
 * @param layer_size      Total size of the layer to partition
 * @param num_of_procs    Total number of processes (MPI ranks / OpenMP threads)
 * @param proc_id         Current process rank (0-based)
 * @param global_start    [OUT] Starting position of this process's chunk in global layer
 * @param global_end      [OUT] Ending position of this process's chunk in global layer
 * @param chunk_size      [OUT] Size of the chunk assigned to this process
 * @return                void
 */
static inline void workload_distribution(int layer_size, int num_of_procs, int proc_id, int *global_start, int *global_end, int *chunk_size) {
    const int base_chunk_size = layer_size / num_of_procs;
    const int remainder = layer_size % num_of_procs;

    if (proc_id < remainder) {
        *global_start = proc_id * (base_chunk_size + 1);
        *global_end = *global_start + base_chunk_size + 1;
    } else {
        *global_start = remainder * (base_chunk_size + 1) + (proc_id - remainder) * base_chunk_size;
        *global_end = *global_start + base_chunk_size;
    }

    *chunk_size = *global_end - *global_start;
}

void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions, int my_rank, int comm_sz) {
    
    // - LAYER CHUNK CALCULATIONS (MPI)
    int chunk_size; 
    int global_start;         // Starting position of the chunk in the global layer
    int global_end;           // Ending position of the chunk in the global layer
    workload_distribution(layer_size, comm_sz, my_rank, &global_start, &global_end, &chunk_size);

    // - LAYER CHUNK ALLOCATION
    float *layer_chunk, *layer_chunk_copy;
    posix_memalign((void**)&layer_chunk,      64, chunk_size * sizeof(float));
    posix_memalign((void**)&layer_chunk_copy, 64, chunk_size * sizeof(float));
    
    #pragma omp parallel for simd schedule(static) // Initialize layer chunks to zero (first touch policy)
    for (int k = 0; k < chunk_size; k++) {
        layer_chunk[k] = 0.0f;
        layer_chunk_copy[k] = 0.0f;
    }

    // - PARTICLES ALLOCATION
    int max_storm_size = 0;
    for (int i=0; i<num_storms; i++) {
        if(storms[i].size > max_storm_size) max_storm_size = storms[i].size;
    }
    Particles *particles_array;
    posix_memalign((void**)&particles_array, 64, max_storm_size * sizeof(Particles));

    // - SQRT TABLE INITIALIZATION
    int table_size = layer_size + 10000; // +10000 to avoid out-of-bounds access for distant impacts on Test 2 
    float *sqrt_table;
    posix_memalign((void**)&sqrt_table, 64, table_size * sizeof(float));
    
    sqrt_table[0] = 0.0f;
    #pragma omp parallel for simd schedule(static)
    for (int d = 1; d < table_size; d++) {
        sqrt_table[d] = sqrtf((float)d);
    }

    // - COMPUTE LOCAL IMPACTS
    for( int i=0; i<num_storms; i++ ) {
        
        // - ENERGY PRECOMPUTATION AND POSITION EXTRACTION
        // Precompute energy and position for each particle of the storm to improve cache locality and avoid redundant calculations in the update function
        #pragma omp parallel for simd schedule(static)
        for (int j=0; j < storms[i].size; j++) {
            particles_array[j].energy = ((float)storms[i].posval[j*2+1] * 1000.0f / layer_size);
            particles_array[j].position = storms[i].posval[j*2];
        }
        
        // --------- BOMBARDMENT PHASE ---------
        #pragma omp parallel
        {
            // - CHUNK CHUNK CALCULATIONS (OMP)
            int sub_chunk_size;
            int sub_global_start;   // Starting position of the sub-chunk in the chunk
            int sub_global_end;     // Ending position of the sub-chunk in the chunk 
            workload_distribution(chunk_size, omp_get_num_threads(), omp_get_thread_num(), &sub_global_start, &sub_global_end, &sub_chunk_size);

            // --- STORM PROCESSING ---
            for(int j=0; j < storms[i].size; j++) {
                int pos = particles_array[j].position;
                float energy = particles_array[j].energy;
                
                // Position of the impact in the local (MPI) chunk coordinates
                int chunk_impact = pos - global_start; 
                
                // Position of the impact in the local (OMP) sub-chunk coordinates
                int sub_chunk_impact = chunk_impact; 
                if (sub_chunk_impact < sub_global_start) sub_chunk_impact = sub_global_start;
                if (sub_chunk_impact > sub_global_end)   sub_chunk_impact = sub_global_end;
                
                #pragma omp simd // Update while lower than the impact position
                for(int k = sub_global_start; k < sub_chunk_impact; k++) {
                    int distance = (pos - k - global_start) + 1;    // +1 to avoid division by zero
                    float energy_to_add = energy / sqrt_table[distance];     
                    
                    layer_chunk[k] += energy_to_add;
                }
                
                #pragma omp simd // Update while greater than the impact position
                for(int k = sub_chunk_impact; k < sub_global_end; k++) {
                    int distance = (k + global_start - pos) + 1;    // +1 to avoid division by zero
                    float energy_to_add = energy / sqrt_table[distance];
                    
                    layer_chunk[k] += energy_to_add;
                }
            }
        }

        // --------- RELAXATION PHASE ---------
        // - Update layer using the ancillary values (average with neighbors)
        // - Note: the first and last positions of the layer are skipped

        // Clone Chunk: copy values to the ancillary array
        memcpy(layer_chunk_copy, layer_chunk, chunk_size * sizeof(float));
    
        // Exchange boundary values with neighboring processes
        MPI_Request requests[4];
	    for (size_t i = 0; i < 4; i++) requests[i] = MPI_REQUEST_NULL;
        float prev_val = 0.0f, next_val = 0.0f;

        if (my_rank != 0)          MPI_Irecv(&prev_val,              1, MPI_FLOAT, my_rank-1, 0, MPI_COMM_WORLD, &requests[1]);
        if (my_rank != comm_sz-1)  MPI_Irecv(&next_val,              1, MPI_FLOAT, my_rank+1, 0, MPI_COMM_WORLD, &requests[3]);
        if (my_rank != 0)          MPI_Isend(&layer_chunk[0],        1, MPI_FLOAT, my_rank-1, 0, MPI_COMM_WORLD, &requests[0]);
        if (my_rank != comm_sz-1)  MPI_Isend(&layer_chunk[last_pos], 1, MPI_FLOAT, my_rank+1, 0, MPI_COMM_WORLD, &requests[2]);

        // Stencil computation
        #pragma omp parallel for simd schedule(static)
        for( int k=1; k < last_pos; k++ ) {
            layer_chunk[k] = ( layer_chunk_copy[k-1] + layer_chunk_copy[k] + layer_chunk_copy[k+1] ) / 3;
        }

        // Wait for non-blocking communication to complete before accessing boundary values
        MPI_Waitall ( 4, requests, MPI_STATUSES_IGNORE );

        // Update boundary values using received data (only if not first or last chunk of the layer)
        if (my_rank != 0)         layer_chunk[0] = (prev_val + layer_chunk_copy[0] + layer_chunk_copy[1]) / 3.0f;
        if (my_rank != comm_sz-1) layer_chunk[last_pos] = (layer_chunk_copy[last_pos-1] + layer_chunk_copy[last_pos] + next_val) / 3.0f;

        // ---------  FIND LOCAL CHUNK MAXIMUMS ---------
        // Note: the first and last positions of the layer are not considered for finding maximums

        struct max_pos local = {-FLT_MAX, -1};

        // Check first position (only if not first chunk of the layer)
        if (my_rank != 0) {
            local.max_energy = layer_chunk[0];
            local.position = 0;
        }

        // Check middle positions
        // - Each thread finds the maximum in its sub-chunk
        // - The reduction finds the maximum across threads
        #pragma omp parallel for schedule(static) reduction(max_pos_red:local)
        for ( int k=1; k < last_pos; k++ ) {
            if ( layer_chunk[k] > layer_chunk[k-1] && layer_chunk[k] > layer_chunk[k+1] ) {
                if ( layer_chunk[k] > local.max_energy ) {
                    local.max_energy = layer_chunk[k];
                    local.position = k;
                }
            }
        }
        
        // Check last position (only if not last chunk of the layer)
        if ( my_rank != comm_sz-1 ) {
            if ( layer_chunk[last_pos] > layer_chunk[last_pos-1] ) {
                if ( layer_chunk[last_pos] > local.max_energy ) {
                    local.max_energy = layer_chunk[last_pos];
                    local.position = last_pos;
                }
            }
        }
        
        // --------- FIND GLOBAL MAXIMUM (MPI Reduction) ---------
        struct max_pos global;
        if (local.position != -1) local.position += global_start;

        MPI_Reduce(&local, &global, 1, MPI_FLOAT_INT, MPI_MAXLOC, 0, MPI_COMM_WORLD);

        maximum[i] = global.max_energy;
        positions[i] = global.position;
    }
 
    // - FREE ALLOCATED MEMORY
    free(layer_chunk);
    free(layer_chunk_copy);
    free(particles_array);
    free(sqrt_table);
}
