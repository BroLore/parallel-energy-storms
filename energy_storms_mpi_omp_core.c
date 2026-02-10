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

/* Function to update a single position of the layer */
static void update( float *layer, int k, int pos, float layer_energy, float layer_threshold, int relative_k ) {
    
    // Compute Distance: absolute value of the distance between the impact position and the k-th position of the layer
    int distance = abs(pos - relative_k) + 1;
    
    // Compute Atenuacion: Real world atenuation typically depends on the square of the distance.
    float atenuacion = sqrtf( (float)distance );
    float energy_k = layer_energy / atenuacion;

    // Do not add if its absolute value is lower than the threshold
    if ( energy_k >= layer_threshold || energy_k <= -layer_threshold )
        layer[k] += energy_k;
}

void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions, int my_rank, int comm_sz) {
    
    // - VARIABLES DECLARATION
    float layer_threshold = THRESHOLD / layer_size;

    // - MPI REQUESTS
    float prev_val, next_val;
    MPI_Request requests[4];
 
    // - CHUNK CALCULATIONS (MPI DISTRIBUTION)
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
    int err1 = posix_memalign((void**)&layer_chunk,      64, chunk_size * sizeof(float));
    int err2 = posix_memalign((void**)&layer_chunk_copy, 64, chunk_size * sizeof(float));
    if ( err1 != 0 || err2 != 0 ) {
        perror("Error: Allocating the layer memory\n");
        exit( EXIT_FAILURE );
    }
    memset(layer_chunk, 0, chunk_size * sizeof(float));
    // - COMPUTE LOCAL IMPACTS
    for( int i = 0; i < num_storms; i++ ) {
        #pragma omp parallel
        {
            // - SUB CHUNK CALCULATIONS (OMP DISTRIBUTION)
            int sub_chunk_size; 
            int sub_global_start;   // Starting position of the chunk in the global layer
            int sub_global_end;     // Ending position of the chunk in the global layer
            
            const int my_tid = omp_get_thread_num();
            const int num_threads = omp_get_num_threads();
            const int base_sub_chunk_size = chunk_size/num_threads;
            const int sub_remainder = chunk_size % num_threads;

            if (my_tid < sub_remainder) {
                sub_global_start = my_tid * (base_sub_chunk_size + 1);
                sub_global_end   = sub_global_start + base_sub_chunk_size + 1;
                sub_chunk_size   = sub_global_end - sub_global_start;
            }
            else {
                sub_global_start = sub_remainder * (base_sub_chunk_size + 1) + (my_tid - sub_remainder) * base_sub_chunk_size;
                sub_global_end   = sub_global_start + base_sub_chunk_size;
                sub_chunk_size   = sub_global_end - sub_global_start;
            } 

            for( int k = sub_global_start; k < sub_global_end; k++ ) { //potremmo mettere send/recv non bloccanti qui
                const int relative_k = k + global_start; // Position in the global layer
                
                for( int j=0; j<storms[i].size; j++ ) {
                    float energy = (float)storms[i].posval[j*2+1] * 1000; 
                    float layer_energy = energy / layer_size;
                    int position = storms[i].posval[j*2]; 
                
                    update( layer_chunk, k, position, layer_energy, layer_threshold, relative_k );
                }
            }

            #pragma omp barrier
            #pragma omp master
            {
                // --------- RELAXATION PHASE ---------
                // - Update layer using the ancillary values (average with neighbors)
                // - Skip updating the first and last positions

                // Colone Chunk: copy values to the ancillary array
                memcpy(layer_chunk_copy, layer_chunk, chunk_size * sizeof(float)); 
                
                for ( size_t i = 0; i < 4; i++ ) { 
                    // Since rank 0 and last rank do not do all the send/recive we need to inizialize theb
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
            }
            int tid_start = sub_global_start;
            int tid_end = sub_global_end; 
            if ( my_tid == 0 ) {
                tid_start = 1;
            }
            else if ( my_tid == num_threads - 1 ) {
                tid_end = last_pos;
            }
            for( int k=tid_start; k < tid_end; k++ ) {
                layer_chunk[k] = ( layer_chunk_copy[k-1] + layer_chunk_copy[k] + layer_chunk_copy[k+1] ) / 3;
            }
            
            #pragma omp master
            {
                MPI_Waitall ( 4, requests, MPI_STATUSES_IGNORE );
            }

            #pragma omp barrier            
            #pragma omp single
            {
                if (my_rank != 0) {
                    layer_chunk[0] = ( prev_val + layer_chunk_copy[0] + layer_chunk_copy[1] ) / 3;
                }
                if (my_rank != comm_sz-1) {
                    layer_chunk[last_pos] = (layer_chunk_copy[last_pos-1] + layer_chunk_copy[last_pos] + next_val) / 3;
                }
            }


            #pragma omp master
            {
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
                local.pos = local.pos + global_start;   // Convert local position to global position
                MPI_Reduce( &local, &global, 1, MPI_FLOAT_INT, MPI_MAXLOC, 0, MPI_COMM_WORLD );
                maximum[i]   = global.max;
                positions[i] = global.pos;
            }
        }
    }
}
