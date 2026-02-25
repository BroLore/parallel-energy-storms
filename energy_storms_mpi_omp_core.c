#include <float.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <stdbool.h>
#include <string.h>

#include "energy_storms.h"

#include <mpi.h>
#include <omp.h>

#define last_pos (chunk_size - 1)

struct max_pos {
    float max;
    int pos;
};

typedef struct {
    float energy;
    int position;
} Particles;

void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions, int my_rank, int comm_sz) {
    float layer_threshold = THRESHOLD / layer_size;
 
    // - CHUNK CALCULATIONS
    int chunk_size; 
    int global_start;   // Starting position of the chunk in the global layer
    int global_end;     // Ending position of the chunk in the global layer

    const int base_chunk_size = layer_size/comm_sz;
    const int remainder = layer_size % comm_sz;
    
    if (my_rank < remainder) {
        global_start = my_rank * (base_chunk_size + 1);
        global_end   = global_start + base_chunk_size + 1;
        chunk_size   = global_end - global_start;
    }
    else {
        global_start = remainder * (base_chunk_size + 1) + (my_rank - remainder) * base_chunk_size;
        global_end   = global_start + base_chunk_size;
        chunk_size   = global_end - global_start;
    }
    
    // - LAYER CHUNK ALLOCATION
    float *layer_chunk, *layer_chunk_copy;
    posix_memalign((void**)&layer_chunk,      64, chunk_size * sizeof(float));
    posix_memalign((void**)&layer_chunk_copy, 64, chunk_size * sizeof(float));
    memset(layer_chunk, 0, chunk_size * sizeof(float));

    // - PARTICLES ALLOCATION
    int max_storm_size = 0;
    for(int i=0; i<num_storms; i++) { 
        if(storms[i].size > max_storm_size) max_storm_size = storms[i].size; 
    }
    Particles *particles_array;
    posix_memalign((void**)&particles_array, 64, max_storm_size * sizeof(Particles));

    // - SQRT TABLE ALLOCATION AND INITIALIZATION
    int table_size = layer_size * 2; 
    float *sqrt_table;
    posix_memalign((void**)&sqrt_table, 64, table_size * sizeof(float));
    
    sqrt_table[0] = 0.0f; // Should not happen, but safe
    for (int d = 1; d < table_size; d++) {
        sqrt_table[d] = sqrtf((float)d);
    }

    // - COMPUTE LOCAL IMPACTS
    for( int i=0; i<num_storms; i++ ) {
        
        for (int j=0; j < storms[i].size; j++) {
            // Precompute energy and position for each particle of the storm to improve cache locality and avoid redundant calculations in the update function
            particles_array[j].energy = ((float)storms[i].posval[j*2+1] * 1000.0f / layer_size);
            particles_array[j].position = storms[i].posval[j*2];
        }
                
        #pragma omp parallel
        {
            // - CHUNK CHUNK CALCULATIONS
            int sub_chunk_size; 
            int sub_global_start;   // Starting position of the sub-chunk in the chunk
            int sub_global_end;     // Ending position of the sub-chunk in the chunk 

            const int my_tid = omp_get_thread_num();
            const int sub_base_chunk_size = chunk_size/omp_get_num_threads();
            const int sub_remainder = chunk_size % omp_get_num_threads();
            
            if (my_tid < sub_remainder) {
                sub_global_start = my_tid * (sub_base_chunk_size + 1);
                sub_global_end   = sub_global_start + sub_base_chunk_size + 1;
                sub_chunk_size   = sub_global_end - sub_global_start;
            }
            else {
                sub_global_start = sub_remainder * (sub_base_chunk_size + 1) + (my_tid - sub_remainder) * sub_base_chunk_size;
                sub_global_end   = sub_global_start + sub_base_chunk_size;
                sub_chunk_size   = sub_global_end - sub_global_start;
            }

            // --- STORM PROCESSING ---
            for(int j=0; j < storms[i].size; j++) {
                int pos = particles_array[j].position;
                float energy = particles_array[j].energy;

                int k_impact = pos - global_start;

                int local_k_impact = k_impact;
                if (local_k_impact < sub_global_start) local_k_impact = sub_global_start;
                if (local_k_impact > sub_global_end)   local_k_impact = sub_global_end;

                #pragma omp simd 
                for(int k = sub_global_start; k < local_k_impact; k++) {
                    int distance = (pos - k - global_start) + 1; 
                    float energy_k = energy / sqrt_table[distance];
                    
                    layer_chunk[k] += energy_k;
                }

                #pragma omp simd
                for(int k = local_k_impact; k < sub_global_end; k++) {
                    int distance = (k + global_start - pos) + 1;
                    float energy_k = energy / sqrt_table[distance];
                    
                    layer_chunk[k] += energy_k;
                }
            }
        }

        // --------- RELAXATION PHASE ---------
        // - Update layer using the ancillary values (average with neighbors)
        // - Skip updating the first and last positions

        // Colone Chunk: copy values to the ancillary array
        memcpy(layer_chunk_copy, layer_chunk, chunk_size * sizeof(float)); 
    
        float prev_val, next_val;
        MPI_Request requests[4];
        
        for ( size_t i = 0; i < 4; i++ ) { 
            // Since rank 0 and last rank do not do all the send/recive we need to inizialize them to null to avoid waiting for non existing messages
            requests[i] = MPI_REQUEST_NULL;
        }
        
        
        if (my_rank != 0) {
            //  recive the last value of the previous chunk
            MPI_Irecv( &prev_val, 1, MPI_FLOAT, my_rank - 1, 0, MPI_COMM_WORLD, &requests[1] ); 
        }
        if (my_rank != comm_sz-1) {
            // receive the first value of next chunk
            MPI_Irecv( &next_val, 1, MPI_FLOAT, my_rank + 1, 0, MPI_COMM_WORLD, &requests[3] );
        }
        if (my_rank != 0) {
            // send first value to prev chunk
            MPI_Isend( &layer_chunk[0], 1, MPI_FLOAT, my_rank - 1, 0, MPI_COMM_WORLD, &requests[0]);
        }
        if (my_rank != comm_sz-1) { 
            // send last value to next chunk
            MPI_Isend( &layer_chunk[last_pos], 1, MPI_FLOAT, my_rank + 1, 0, MPI_COMM_WORLD, &requests[2]);
        }
        
        //# pragma omp parallel for private(k) // forse si può usare simd
        for( int k=1; k < last_pos; k++ ) {
            layer_chunk[k] = ( layer_chunk_copy[k-1] + layer_chunk_copy[k] + layer_chunk_copy[k+1] ) / 3;
        }
        MPI_Waitall ( 4, requests, MPI_STATUSES_IGNORE );

        if (my_rank != 0) {
            layer_chunk[0] = ( prev_val + layer_chunk_copy[0] + layer_chunk_copy[1] ) / 3;
        }
        if (my_rank != comm_sz-1) {
            layer_chunk[last_pos] = (layer_chunk_copy[last_pos-1] + layer_chunk_copy[last_pos] + next_val) / 3;
        }
       
        // ---------  FIND LOCAL CHUNK MAXIMUMS ---------
        // Note: the first and last positions of the layer are not considered for finding maximums

        struct max_pos local, global;

        // Check first position (only if not first chunk)
        if (my_rank != 0) {
            local.max = layer_chunk[0];
            local.pos = 0;
        } else {
            local.max = FLT_MIN;
            local.pos = -1;
        }

        // Check middle positions
        //# pragma omp parallel for private(k) reduction(max : local.max)
        for ( int k=1; k < last_pos; k++ ) {
            if ( layer_chunk[k] > layer_chunk[k-1] && layer_chunk[k] > layer_chunk[k+1] ) { //note: this condition emproves performance since it avoids unnecessary comparisons and takes advatage of lacality (cache)
                if ( layer_chunk[k] > local.max ) {
                    local.max = layer_chunk[k];
                    local.pos = k;
                }
            }
        }
        
        // Check last position (only if not last chunk)
        if ( my_rank != comm_sz-1 ) {
            if ( layer_chunk[last_pos] > layer_chunk[last_pos-1] ) {
                if ( layer_chunk[last_pos] > local.max ) {
                    local.max = layer_chunk[last_pos];
                    local.pos = last_pos;
                }
            }
        }
        
        // --------- FIND GLOBAL MAXIMUM ---------
        if (local.pos != -1) local.pos += global_start;
        MPI_Reduce( &local, &global, 1, MPI_FLOAT_INT, MPI_MAXLOC, 0, MPI_COMM_WORLD );
        maximum[i]   = global.max;
        positions[i] = global.pos;
    }
}