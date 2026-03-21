#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "energy_storms.h"

#define last_pos (chunk_size - 1)

typedef struct {
    float energy;
    int position;
} Particles;


void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions, float* layer, float* layer_copy) {
    
    int max_storm_size = 0;
    for(int i=0; i<num_storms; i++) { 
        if(storms[i].size > max_storm_size) max_storm_size = storms[i].size; 
    }
    Particles *particles_array;
    posix_memalign((void**)&particles_array, 64,    max_storm_size * sizeof(Particles));

    // - SQRT TABLE ALLOCATION AND INITIALIZATION
    int table_size = layer_size * 2; 
    float *sqrt_table;
    posix_memalign((void**)&sqrt_table, 64, table_size * sizeof(float));
    
    sqrt_table[0] = 0.0f;
    for (int d = 1; d < table_size; d++) {
        sqrt_table[d] = sqrtf((float)d);
    }
    /* 4. Storms simulation */
    for(int i=0; i<num_storms; i++) {

        for (int j=0; j < storms[i].size; j++) {
            particles_array[j].energy = ((float)storms[i].posval[j*2+1] * 1000.0f / layer_size);
            particles_array[j].position = storms[i].posval[j*2];    
        }
        /* 4.1. Add impacts energies to layer cells */
        /* For each particle */
        for(int j=0; j<storms[i].size; j++ ) {
            /* Get impact energy (expressed in thousandths) */

            int pos = particles_array[j].position;
            float energy = particles_array[j].energy;

            int k_impact = pos;
            if (k_impact < 0)             k_impact = 0;
            if (k_impact >= layer_size)   k_impact = layer_size ;

            /* For each cell in the layer */
            for( int k=0; k < k_impact; k++ ) {
                int distance = (pos - k) + 1;
                float energy_k = energy / sqrt_table[distance];
                
                layer[k] += energy_k;       
            }
            
            for( int k = k_impact; k < layer_size; k++ ) {
                int distance = (k - pos) + 1;
                float energy_k = energy / sqrt_table[distance];

                layer[k] += energy_k;   
            }
        }

        /* 4.2. Energy relaxation between storms */
        /* 4.2.1. Copy values to the ancillary array */
        for( int k=0; k<layer_size; k++ ) 
            layer_copy[k] = layer[k];
        //NOTE: Layer copy è solo in lettura
        /* 4.2.2. Update layer using the ancillary values.
                  Skip updating the first and last positions */
        for( int k=1; k<layer_size-1; k++ )
            layer[k] = ( layer_copy[k-1] + layer_copy[k] + layer_copy[k+1] ) / 3;

        /* 4.3. Locate the maximum value in the layer, and its position */
        for( int k=1; k<layer_size-1; k++ ) {
            /* Check it only if it is a local maximum */
            if ( layer[k] > layer[k-1] && layer[k] > layer[k+1] ) {
                if ( layer[k] > maximum[i] ) {
                    maximum[i] = layer[k];
                    positions[i] = k;
                }
            }
        }
    }
    free(particles_array);
    free(sqrt_table);
}