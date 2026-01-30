#include <float.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "energy_storms.h"
#include <omp.h>
#include <stdbool.h>
#include <mpi.h>

static void update( float *layer, int k, int pos, float layer_energy, float layer_threshold ) {
    int distance = pos - k;
    if ( distance < 0 ) distance = - distance;
    distance = distance + 1;
    
    float atenuacion = sqrtf( (float)distance );

    float energy_k = layer_energy / atenuacion;

    if ( energy_k >= layer_threshold || energy_k <= -layer_threshold )
        layer[k] = layer[k] + energy_k;
}

void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions) {
    int j, k;
    float layer_threshold = THRESHOLD / layer_size;

    float *layer = (float *)calloc(layer_size, sizeof(float));
    float *layer_copy = (float *)calloc(layer_size, sizeof(float));
    if ( layer == NULL || layer_copy == NULL ) {
        fprintf(stderr,"Error: Allocating the layer memory\n");
        exit( EXIT_FAILURE );
    }

    int my_rank, comm_sz;
    MPI_Comm_size(MPI_COMM_WORLD, &comm_sz);
    MPI_Comm_rank(MPI_COMM_WORLD, &my_rank);

    int local_base_num_storms = num_storms/comm_sz;
    int remainder = num_storms % comm_sz;

    int proc_local_num_storms[comm_sz], proc_local_start[comm_sz], proc_local_end[comm_sz];
    
    for (int p=0; p < comm_sz; p++) {
        if (my_rank < remainder) {
            proc_local_start[p] = my_rank * (local_base_num_storms + 1);
            proc_local_end[p]   = proc_local_start[p] + local_base_num_storms + 1;
            proc_local_num_storms[p] = proc_local_end[p] - proc_local_start[p];
        }
        else {
            proc_local_start[p] = remainder * (local_base_num_storms + 1) + (my_rank - remainder) * local_base_num_storms;
            proc_local_end[p]   = proc_local_start[p] + local_base_num_storms;
            proc_local_num_storms[p] = proc_local_end[p] - proc_local_start[p];
        }
    }

    float* local_layers = (float*)calloc(proc_local_num_storms[my_rank] * layer_size, sizeof(float));
    
    for(int i=0; i<proc_local_num_storms[my_rank]; i++) {
        int current_storm = proc_local_start[my_rank] + i;

        for (j=0; j<storms[current_storm].size; j++) {            
            float energy = (float)storms[current_storm].posval[j*2+1] * 1000;
            float layer_energy = energy / layer_size;
            int position = storms[current_storm].posval[j*2]; 
            
            for( k=0; k<layer_size; k++ ) {
                update( local_layers + (i * layer_size), k, position, layer_energy, layer_threshold );
            }
        }
    }

    float* all_layers = NULL;
    if (my_rank == 0) {
        all_layers = (float*)calloc(num_storms*layer_size, sizeof(float)); 
    }

    int proc_send_buff_size[comm_sz];
    for (int p=0; p<comm_sz; p++) {
        proc_send_buff_size[p] = layer_size * proc_local_num_storms[p];
    }
    int proc_send_buff_starts[comm_sz];
    proc_send_buff_starts[0] = 0;
    for (int p=0; p<comm_sz-1; p++) {
        proc_send_buff_starts[p+1] = proc_local_num_storms[p];
    }
    MPI_Gatherv(
        local_layers,
        layer_size * proc_local_num_storms[my_rank],
        MPI_FLOAT,
        all_layers,
        proc_send_buff_size,
        proc_send_buff_starts,
        MPI_FLOAT,
        0,
        MPI_COMM_WORLD
    );

    if (my_rank == 0) {
        for(int h=0; h<num_storms; h++) {
            for(int j=0; j<layer_size; j++)  {
                layer[j] += all_layers[h * layer_size + j];
            }

            for(int k=0; k<layer_size; k++)  {
                layer_copy[k] = layer[k];
            }
            
            for( k=1; k<layer_size-1; k++ ) {
                layer[k] = ( layer_copy[k-1] + layer_copy[k] + layer_copy[k+1] ) / 3;        
            }

            for( k=1; k<layer_size-1; k++ ) {

                if ( layer[k] > layer[k-1] && layer[k] > layer[k+1] ) {
                    if ( layer[k] > maximum[h] ) {
                        maximum[h] = layer[k];
                        positions[h] = k;
                    }
                }
            }
        }
    }
}