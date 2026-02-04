#include <float.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <stdbool.h>
#include <string.h>

#include "energy_storms.h"

#include <mpi.h>
#include <omp.h>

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

void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions) {
    
    // - VARIABLES DECLARATION
    int i, j, k, err1, err2;
    float layer_threshold = THRESHOLD / layer_size;

    int my_rank, comm_sz;
    MPI_Comm_size(MPI_COMM_WORLD, &comm_sz);
    MPI_Comm_rank(MPI_COMM_WORLD, &my_rank);

    // - LAYER ALLOCATION (only in root)
    float *layer = NULL;
    if (my_rank == 0) {
        err1 = posix_memalign((void**)&layer, 64, layer_size * sizeof(float));
        if ( err1 != 0 ) {
            perror("Error: Allocating the layer memory\n");
            exit( EXIT_FAILURE );
        }
        memset(layer, 0.0f, layer_size * sizeof(float));
    }
    
    // - CHUNK CALCULATIONS
    int proc_chunk_size[comm_sz], proc_start[comm_sz], proc_end[comm_sz];

    const int base_chunk_size = layer_size/comm_sz;
    const int remainder = layer_size % comm_sz;
    
    for (int p=0; p < comm_sz; p++) {
        if (p < remainder) {
            proc_start[p]      = p * (base_chunk_size + 1);
            proc_end[p]        = proc_start[p] + base_chunk_size + 1;
            proc_chunk_size[p] = proc_end[p] - proc_start[p];
        }
        else {
            proc_start[p]      = remainder * (base_chunk_size + 1) + (p - remainder) * base_chunk_size;
            proc_end[p]        = proc_start[p] + base_chunk_size;
            proc_chunk_size[p] = proc_end[p] - proc_start[p];
        }
    }
    
    // - LAYER CHUNK ALLOCATION
    float *layer_chunk, *layer_chunk_copy;
    err1 = posix_memalign((void**)&layer_chunk, 64, proc_chunk_size[my_rank] * sizeof(float));
    err2 = posix_memalign((void**)&layer_chunk_copy, 64, proc_chunk_size[my_rank] * sizeof(float));
    if ( err1 != 0 || err2 != 0 ) {
        perror("Error: Allocating the layer memory\n");
        exit( EXIT_FAILURE );
    }
    memset(layer_chunk,      0.0f, proc_chunk_size[my_rank] * sizeof(float));
    memset(layer_chunk_copy, 0.0f, proc_chunk_size[my_rank] * sizeof(float));
     
    // - COMPUTE LOCAL IMPACTS
    for( i=0; i<num_storms; i++) {
        MPI_Scatterv(
            layer,
            proc_chunk_size,
            proc_start,                 //displacement
            MPI_FLOAT,
            layer_chunk,
            proc_chunk_size[my_rank],   //recvcount quanti elementi riceve *questo* processo
            MPI_FLOAT,
            0,                          //root
            MPI_COMM_WORLD
        );

        #pragma omp parallel for private(k, j)
        for( k=0; k<proc_chunk_size[my_rank]; k++ ) { //potremmo mettere send/recv non bloccanti qui
            const int relative_k = k + proc_start[my_rank];
            
            for( j=0; j<storms[i].size; j++ ) {
                float energy = (float)storms[i].posval[j*2+1] * 1000; 
                float layer_energy = energy / layer_size;
                int position = storms[i].posval[j*2]; 
            
                update( layer_chunk, k, position, layer_energy, layer_threshold, relative_k );
            }
        }

        // Colone Chunk: copy values to the ancillary array
        memcpy(layer_chunk_copy, layer_chunk, proc_chunk_size[my_rank] * sizeof(float)); 
    
        /* 4.2.2. Update layer using the ancillary values.
                  Skip updating the first and last positions */
        float prev_val, next_val;
        if (my_rank != 0) {
            
            //send first value to prev chunk
            MPI_Send(
                &layer_chunk[0],
                1,
                MPI_FLOAT,
                my_rank - 1,
                0,
                MPI_COMM_WORLD
            );
            //receive the first value from next chunk
            MPI_Recv(
                &prev_val,
                1,
                MPI_FLOAT,
                my_rank - 1,
                0,
                MPI_COMM_WORLD,
                NULL
            );
        }

        if (my_rank != comm_sz-1) {
            //send last value to next chunk
            MPI_Send(
                &layer_chunk[proc_chunk_size[my_rank]-1],
                1,
                MPI_FLOAT,
                my_rank + 1,
                0,
                MPI_COMM_WORLD
            );

            MPI_Recv(
                &next_val,
                1,
                MPI_FLOAT,
                my_rank + 1,
                0,
                MPI_COMM_WORLD,
                NULL
            );
        }

        if ( my_rank != 0 ) {
            layer_chunk[0] = ( prev_val + layer_chunk_copy[0] + layer_chunk_copy[1] ) / 3;
        }
        if ( my_rank != comm_sz-1 ) {
            int last = proc_chunk_size[my_rank]-1;
            layer_chunk[last] = (layer_chunk_copy[last-1] + layer_chunk_copy[last] + next_val) / 3;
        }
        
        for( k=1; k < proc_chunk_size[my_rank]-1; k++ )
            layer_chunk[k] = ( layer_chunk_copy[k-1] + layer_chunk_copy[k] + layer_chunk_copy[k+1] ) / 3;

        MPI_Gatherv(
            layer_chunk,
            proc_chunk_size[my_rank],
            MPI_FLOAT,
            layer,
            proc_chunk_size,
            proc_start,
            MPI_FLOAT,
            0,
            MPI_COMM_WORLD
        );
        
        if (my_rank == 0) {
            /* 4.3. Locate the maximum value in the layer, and its position */
            for( k=1; k<layer_size-1; k++ ) {
                /* Check it only if it is a local maximum */
                if ( layer[k] > layer[k-1] && layer[k] > layer[k+1] ) {
                    if ( layer[k] > maximum[i] ) {
                        maximum[i] = layer[k];
                        positions[i] = k;
                    }
                }
            }
        }
    }
}