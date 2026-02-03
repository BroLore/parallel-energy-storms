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
    if ( energy_k >= layer_threshold || energy_k <= -layer_threshold ) {
        layer[k] = energy_k;
    }
}

static void storm_pre_normalization(Storm storm, int layer_size, float* storm_norm_energies, int* storm_positions) {

    #pragma omp parallel for
    for( int i=0; i<storm.size; i++ ) {
        storm_norm_energies[i] = (float)(storm.posval[i*2+1] * 1000) / layer_size; 
        storm_positions[i]     = storm.posval[i*2];
    }
}

void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions, int my_rank, int comm_sz ) {
    
    // - VARIABLES DECLARATION
    int i, j, k, err1, err2;
    float layer_threshold = THRESHOLD / layer_size;

    // - LAYER ALLOCATION
    float *layer, *layer_copy;
    err1 = posix_memalign((void**)&layer,      64, layer_size * sizeof(float));
    err2 = posix_memalign((void**)&layer_copy, 64, layer_size * sizeof(float));
    
    if ( err1 != 0 || err2 != 0 ) {
        perror("Error: Allocating the layer memory\n");
        exit( EXIT_FAILURE );
    }
    memset(layer, 0.0f, layer_size * sizeof(float));
    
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
    float *layer_chunk;
    float *buffer_chunk;
    err1 = posix_memalign((void**)&layer_chunk,  64, proc_chunk_size[my_rank] * sizeof(float));
    err2 = posix_memalign((void**)&buffer_chunk, 64, proc_chunk_size[my_rank] * sizeof(float));
    if ( err1 != 0 || err2 != 0) {
        perror("Error: Allocating the layer memory\n");
        exit( EXIT_FAILURE );
    }
    memset(layer_chunk, 0.0f, proc_chunk_size[my_rank] * sizeof(float));

    // - COMPUTE LOCAL IMPACTS
    for( i=0; i<num_storms; i++) {
        
        int* storm_positions;
        float* storm_norm_energies;
        err1 = posix_memalign((void**)&storm_positions,     64, storms[i].size * sizeof(int));
        err2 = posix_memalign((void**)&storm_norm_energies, 64, storms[i].size * sizeof(float));
        if ( err1 != 0 || err2 != 0 ) {
            perror("Error: Allocating the layer memory\n");
            exit( EXIT_FAILURE );
        }

        storm_pre_normalization(storms[i], layer_size, storm_norm_energies, storm_positions);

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

        for( j=0; j<storms[i].size; j++ ) {

            for( k=0; k<proc_chunk_size[my_rank]; k++ ) {
                int relative_k = k + proc_start[my_rank];
                update( buffer_chunk, k, storm_positions[j], storm_norm_energies[j], layer_threshold, relative_k );                
            }
            
            #pragma parallel omp simd
            for( k=0; k<proc_chunk_size[my_rank]; k++ ) {
                layer_chunk[k] += buffer_chunk[k];
            }
        }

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

        // Energy Relaxation: copy values to the ancillary array
        for( k=0; k<layer_size; k++ )
            layer_copy[k] = layer[k];

        /* 4.2.2. Update layer using the ancillary values.
                  Skip updating the first and last positions */
        for( k=1; k<layer_size-1; k++ )
            layer[k] = ( layer_copy[k-1] + layer_copy[k] + layer_copy[k+1] ) / 3;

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