#include <float.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "energy_storms.h"
#include <omp.h>
#include <stdbool.h>
#include <mpi.h>

/* THIS FUNCTION CAN BE MODIFIED */
/* Function to update a single position of the layer */
static void update( float *layer, int k, int pos, float layer_energy, float layer_threshold ) {
    /* 1. Compute the absolute value of the distance between the
        impact position and the k-th position of the layer */
    int distance = pos - k;
    if ( distance < 0 ) distance = - distance;

    /* 2. Impact cell has a distance value of 1 */
    distance = distance + 1;
    
    /* 3. Square root of the distance */
    /* NOTE: Real world atenuation typically depends on the square of the distance.
       We use here a tailored equation that affects a much wider range of cells */
    float atenuacion = sqrtf( (float)distance );

    /* 4. Compute attenuated energy */
    float energy_k = layer_energy / atenuacion;

    /* 5. Do not add if its absolute value is lower than the threshold */
    if ( energy_k >= layer_threshold || energy_k <= -layer_threshold )
        layer[k] = layer[k] + energy_k;
}


void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions) {
    int i, j, k;
    float layer_threshold = THRESHOLD / layer_size;


    float *layer = (float *)malloc( sizeof(float) * layer_size );
    float *layer_copy = (float *)malloc( sizeof(float) * layer_size );
    if ( layer == NULL || layer_copy == NULL ) {
        fprintf(stderr,"Error: Allocating the layer memory\n");
        exit( EXIT_FAILURE );
    }
    for( k=0; k<layer_size; k++ ) layer[k] = 0.0f;
    for( k=0; k<layer_size; k++ ) layer_copy[k] = 0.0f;
    
    int my_rank, comm_sz;
    MPI_Comm_size(MPI_COMM_WORLD, &comm_sz);
    MPI_Comm_rank(MPI_COMM_WORLD, &my_rank);

    //for( i=0; i<num_storms; i++) {
    i=my_rank;
    {
        //#pragma omp parallel for private(k) reduction(+:layer[:layer_size])
        for( j=0; j<storms[i].size; j++ ) {
            float energy = (float)storms[i].posval[j*2+1] * 1000; 
            float layer_energy = energy / layer_size;
            int position = storms[i].posval[j*2]; 

            for( k=0; k<layer_size; k++ ) {
                update( layer, k, position, layer_energy, layer_threshold );
            }
        }
        /* 4.2. Energy relaxation between storms */
        /* 4.2.1. Copy values to the ancillary array */
        for( k=0; k<layer_size; k++ )
            layer_copy[k] = layer[k];
        /* 4.2.2. Update layer using the ancillary values.
        Skip updating the first and last positions */
        for( k=1; k<layer_size-1; k++ )
            layer[k] = ( layer_copy[k-1] + layer_copy[k] + layer_copy[k+1] ) / 3;        
    
    
        if(my_rank!=2) MPI_Reduce(layer_copy, layer, layer_size, MPI_FLOAT, MPI_SUM, 1, MPI_COMM_WORLD);
        if(my_rank!=0) MPI_Reduce(layer_copy, layer, layer_size, MPI_FLOAT, MPI_SUM, 2, MPI_COMM_WORLD);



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
        /*
        if (my_rank == 0) {
            MPI_Recv(&maximum[1], 1, MPI_FLOAT, 1, 0, MPI_COMM_WORLD, MPI_STATUS_IGNORE);//from 1
            MPI_Recv(&maximum[2], 1, MPI_FLOAT, 2, 0, MPI_COMM_WORLD, MPI_STATUS_IGNORE);//from 2
            MPI_Recv(&positions[1], 1, MPI_INT, 1, 0, MPI_COMM_WORLD, MPI_STATUS_IGNORE);//from 1
            MPI_Recv(&positions[2], 1, MPI_INT, 2, 0, MPI_COMM_WORLD, MPI_STATUS_IGNORE);//from 2
        }else{
            MPI_Send(&maximum[i], 1, MPI_FLOAT, 0, 0, MPI_COMM_WORLD);
            MPI_Send(&positions[i], 1, MPI_FLOAT, 0, 0, MPI_COMM_WORLD);
        }
        */
    }
}