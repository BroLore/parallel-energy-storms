#include <float.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "energy_storms.h"
#include <omp.h>
#include <stdbool.h>
#include <string.h>
#define CACHE_LINE 64
#define N_THREADS 32
/* THIS FUNCTION CAN BE MODIFIED */
/* Function to update a single position of the layer */
static void update( float *chunk, int k, int global_k, int pos, float layer_energy, float layer_threshold) {
    /* 1. Compute the absolute value of the distance between the
        impact position and the k-th position of the layer */
    /* 2. Impact cell has a distance value of 1 */
    int distance = abs(pos - global_k) + 1;
    /* 3. Square root of the distance */
    /* NOTE: Real world attenuation typically depends on the square of the distance.
       We use here a tailored equation that affects a much wider range of cells */
    float attenuation = sqrtf( (float)distance );

    /* 4. Compute attenuated energy */
    float energy_k = layer_energy / attenuation;

    /* 5. Do not add if its absolute value is lower than the threshold */
    if ( energy_k >= layer_threshold|| energy_k <= -layer_threshold ) {
        chunk[k] += energy_k;
    }
}


void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions) {
    int i, j, k;
    float layer_threshold = THRESHOLD / layer_size;

    /* 3. Allocate memory for the layer and initialize to zero */
    float *layer = (float *)aligned_alloc(CACHE_LINE, sizeof(float) * layer_size );
    float *layer_copy = (float *)malloc( sizeof(float) * layer_size );
    if ( layer == NULL || layer_copy == NULL ) {
        fprintf(stderr,"Error: Allocating the layer memory\n");
        exit( EXIT_FAILURE );
    }
    for( k=0; k<layer_size; k++ ) layer[k] = 0.0f;
    for( k=0; k<layer_size; k++ ) layer_copy[k] = 0.0f;
    
    /* 4. Storms simulation */
    for( i=0; i<num_storms; i++) {
        /* 4.1. Add impacts energies to layer cells */
        #pragma omp parallel private(j)
        {

            // 1. Calcolo della dimensione base del blocco e del resto
            long base_chunk_size = layer_size / N_THREADS;
            long remainder = layer_size % N_THREADS;
            long local_start, local_end;
            int rank = omp_get_thread_num();
            if (rank < remainder) {
                local_start = rank * (base_chunk_size + 1);
                local_end   = local_start + base_chunk_size + 1;
            } else {
                local_start = remainder * (base_chunk_size + 1) + (rank - remainder) * base_chunk_size;
                local_end   = local_start + base_chunk_size;
            }
            int chunk_size = local_end - local_start + 1;
            float* chunk = aligned_alloc(CACHE_LINE, chunk_size * sizeof(float));
            for( k = 0; k< chunk_size; k++  ) {
                //float* my_chunk = layer + omp_get_thread_num() * layer_size * sizeof(float) / 64; 
                for( j=0; j<storms[i].size; j++ ) {
                    int position = storms[i].posval[j*2];
                    float energy = (float)storms[i].posval[j*2+1] * 1000;
                    float layer_energy = energy / layer_size;
                    update( chunk, k, local_start+k, position, layer_energy, layer_threshold);
                }
            }

            memcpy(layer+local_start, chunk, chunk_size);
            free(chunk);
        }
        /* 4.2. Energy relaxation between storms */
        /* 4.2.1. Copy values to the ancillary array */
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