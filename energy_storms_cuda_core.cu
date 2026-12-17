#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <cuda.h>

#include "energy_storms.h"

// Threads per block. Override at compile time for block-size sweeps, e.g.
//   make energy_storms_cuda CUDA_EXTRA_CFLAGS="-O3 -DNUM_THREADS_PER_BLOCK=256"
// Must be a power of two (the max reduction halves it each step).
#ifndef NUM_THREADS_PER_BLOCK
#define NUM_THREADS_PER_BLOCK 128
#endif
#define SHARED_TILE_SIZE 1024 // 1 KB

// Structure to hold precomputed energy and position for each particle 
struct Particle { 
    float energy; 
    int position;  
};

// Structure to hold the maximum energy and its position for reduction
struct max_pos {
    float max;
    int pos;
};

#define MAX_PARTICLES_PER_TILE (SHARED_TILE_SIZE / sizeof(struct Particle))

__global__ void layerUpdateKernel(float* layer, float* layer_copy, int layer_size, struct Particle* d_particles, int num_impacts, float threshold) {
    __shared__ struct Particle s_particles[MAX_PARTICLES_PER_TILE]; // Allocate shared memory for a tile of particles
    
    int global_id = blockIdx.x * blockDim.x + threadIdx.x;   // Global thread ID
    int block_local_id = threadIdx.x;                        // Thread ID within the block
    int num_tiles = (num_impacts + MAX_PARTICLES_PER_TILE - 1) / MAX_PARTICLES_PER_TILE;
    
    // Accumulator for energy contributions to this layer position 
    float total_energy_to_add = 0.0f;     
    // Initialize with current layer value 
    if (global_id < layer_size) {            
        total_energy_to_add = layer[global_id];
    }

    // Loop over tiles of particles
    for (int t = 0; t < num_tiles; t++) {

        // TILE BOUNDARIES CALCULATION
        int tile_start = t * MAX_PARTICLES_PER_TILE;
        //manage last tile with less than MAX_PARTICLES_PER_TILE particles
        int particles_in_tile = (num_impacts - tile_start > MAX_PARTICLES_PER_TILE) 
                                ? MAX_PARTICLES_PER_TILE
                                : (num_impacts - tile_start);

        // COOPERATIVE LOADING
        for (int i = block_local_id; i < particles_in_tile; i += blockDim.x) {
            s_particles[i] = d_particles[tile_start + i]; // Load particle data into shared memory
        }
        __syncthreads();

        // COMPUTATION
        if (global_id < layer_size) {
            // Each thread processes all the particles in the tile
            for (int j = 0; j < particles_in_tile; j++) {
                int position = s_particles[j].position;
                float energy = s_particles[j].energy;

                int distance = abs(position - global_id) + 1;
                float atenuacion = sqrtf((float)distance);
                float energy_k = energy / atenuacion;
                
                total_energy_to_add += energy_k; // Accumulate energy from all particles
            }
        }
        
        __syncthreads();
    }
    // Write the accumulated energy back to the layer
    if (global_id < layer_size) {
        layer_copy[global_id] = total_energy_to_add;
    }
}
// Relaxation Phase: 3-point stencil (average of left, center, right)
__global__ void layer_stencil_kernel(float* layer, float* layer_copy, int layer_size) {
    int global_id = blockIdx.x * blockDim.x + threadIdx.x; // Global thread ID
    int warp_local_id = threadIdx.x % 32;  // Thread ID within the warp (0-31)

    if (global_id >= layer_size) return;

    // --- READ VALUES
    float val = layer_copy[global_id];
    // Use warp shuffle to get left and right neighbors within the warp directly from registers
    float left  = __shfl_up_sync(0xffffffff, val, 1);
    float right = __shfl_down_sync(0xffffffff, val, 1);

    // --- HANDLE BOUNDARIES
    if (warp_local_id == 0 && global_id > 0) { 
        // Read from global memory (thread -1 doesn't exist)
        left = layer_copy[global_id - 1]; 
    }
    
    if (warp_local_id == 31 && global_id < layer_size - 1) { 
        // Read from global memory (thread 32 doesn't exist)
        right = layer_copy[global_id + 1];
    }

    // --- APPLY THE STENCIL
    if (global_id > 0 && global_id < layer_size - 1) {
        layer[global_id] = (left + val + right) / 3.0f;
    }
}

// kernel to pre-compute energy values for particles
__global__ void energy_scale_kernel(int *d_posval, struct Particle* d_particles, int num_particles, int layer_size) {
    int global_id = blockIdx.x * blockDim.x + threadIdx.x; // Global thread ID
    
    // Each thread processes one particle
    if (global_id < num_particles) {
        d_particles[global_id].position = d_posval[global_id*2];
        d_particles[global_id].energy = (float)d_posval[global_id*2+1] * 1000.0f / layer_size;
    }
}

// Kernel to find the maximum value and its position in the layer using parallel reduction
__global__ void local_max_kernel(float* layer, struct max_pos* max_per_block, int layer_size) {
    int global_id = blockIdx.x * blockDim.x + threadIdx.x // Global Thread ID;
    int block_local_id = threadIdx.x;                     // Local thread ID within the block
    int block_size = blockDim.x;

    extern __shared__ struct max_pos local_max[];

    local_max[block_local_id].max = -INFINITY; // Initialize to negative infinity
    local_max[block_local_id].pos = -1;        // Initialize to invalid position

    if (global_id < layer_size) {
        if (layer[global_id] > local_max[block_local_id].max) {
            local_max[block_local_id].max = layer[global_id];
            local_max[block_local_id].pos = global_id;
        }
    }

    __syncthreads();

    // Reduction to find the maximum in the block
    for (int offset = block_size / 2; offset > 0; offset /= 2) {
        if (block_local_id < offset) {
            if (local_max[block_local_id + offset].max > local_max[block_local_id].max) {
                local_max[block_local_id] = local_max[block_local_id + offset];
            }
        }
        __syncthreads();
    }

    // The first thread in the block writes the block's maximum to global memory
    if (block_local_id == 0) {
        max_per_block[blockIdx.x] = local_max[0];
    }
}
// Kernel to perform reduction on block maximum to find the global maximum and its position
// spawns a number of threads equal to the size
__global__ void max_reduction_kernel(struct max_pos* data, int size) {
    int global_id = blockIdx.x * blockDim.x + threadIdx.x; // Global thread ID
    int block_local_id = threadIdx.x;                      // Local thread ID within the block
    int block_size = blockDim.x;                           // Number of threads per block

    extern __shared__ struct max_pos local_max[];    // Shared memory for local maximum

    // Initialize local maximum for this thread
    local_max[block_local_id].max = -INFINITY; 
    local_max[block_local_id].pos = -1;
    
    // Load data into shared memory
    if (global_id < size) {
        local_max[block_local_id] = data[global_id]; 
    }

    __syncthreads();
    // stride-based reduction to find the maximum value and its position among the block's threads
    for (int offset = block_size / 2; offset > 0; offset /= 2) { // Reduce by half each iteration
        if (block_local_id < offset && (global_id + offset) < size) {
            if (local_max[block_local_id + offset].max > local_max[block_local_id].max) {
                local_max[block_local_id] = local_max[block_local_id + offset];
            }
        }
        __syncthreads();
    }
    // The first thread in the block writes the block's maximum to global memory
    if (block_local_id == 0) {
        data[blockIdx.x] = local_max[0]; 
    }
}

void core(int layer_size, int num_storms, Storm *storms, float *maximum, int *positions) {
    float threshold = THRESHOLD / (float)layer_size; // Adjust threshold based on layer size

    // - DEFINE DIMENSIONS
    int blocks_size = NUM_THREADS_PER_BLOCK; 
    int grid_size = (layer_size + blocks_size - 1) / blocks_size; // Calculate blocks needed (ceil division)
    
    // - ALLOCATE DEVICE LAYER
    float *d_layer, *d_layer_copy;
    cudaError_t err1 = cudaMalloc((void**)&d_layer,      sizeof(float) * layer_size);
    cudaError_t err2 = cudaMalloc((void**)&d_layer_copy, sizeof(float) * layer_size);

    if (err1 != cudaSuccess) {
        printf("CUDA Error allocating device layer: %s\n", cudaGetErrorString(err1));
        return;
    }
    if (err2 != cudaSuccess) {
        printf("CUDA Error allocating device layer copy: %s\n", cudaGetErrorString(err2));
        return;
    }
    cudaMemset(d_layer, 0, sizeof(float) * layer_size); // Initialize layer to zero
    
    // - PARTICLES ARRAY ALLOCATION ON DEVICE
    int max_storm_size = 0;
    for(int i=0; i<num_storms; i++) {  
        if(storms[i].size > max_storm_size) max_storm_size = storms[i].size;  
    }
    
    // Allocate device memory for particles, reused for each storm to avoid multiple allocations
    struct Particle *d_particles; 
    cudaError_t err3 = cudaMalloc((void**)&d_particles, max_storm_size * sizeof(struct Particle));
    if (err3 != cudaSuccess) {
        printf("CUDA Error allocating device particles array: %s\n", cudaGetErrorString(err3));
        return;
    }
    // Allocate device memory for posval, reused for each storm to avoid multiple allocations
    int *d_posval;
    cudaError_t err4 = cudaMalloc((void**)&d_posval, max_storm_size * sizeof(int) * 2);
    if (err4 != cudaSuccess) {
        printf("CUDA Error allocating device posval array: %s\n", cudaGetErrorString(err4));
        return;
    }
    
    // Allocate array for block local maximum
    struct max_pos *d_block_local_max;
    cudaError_t err5 = cudaMalloc((void**)&d_block_local_max, sizeof(struct max_pos) * grid_size);
    if (err5 != cudaSuccess) {
        printf("CUDA Error allocating device block local max array: %s\n", cudaGetErrorString(err5));
        return;
    }

    // ------------------------------------------------------------------------------------------

    for( int i=0; i<num_storms; i++) {
        
        // - Move the particles of the current storm to device
        cudaMemcpy(d_posval, storms[i].posval, sizeof(int) * storms[i].size * 2, cudaMemcpyHostToDevice);

        // - Apply energy scaling on device
        int particle_grid_size = (storms[i].size + blocks_size - 1) / blocks_size;
        energy_scale_kernel<<<particle_grid_size, blocks_size>>>(d_posval, d_particles, storms[i].size, layer_size);

        // - Update Layer (with dynamic shared memory)
        layerUpdateKernel<<<grid_size, blocks_size>>>(d_layer, d_layer_copy, layer_size, d_particles, storms[i].size, threshold);
        
        // - Apply stancil (smoothing - 3 points average)
        layer_stencil_kernel<<<grid_size, blocks_size>>>(d_layer, d_layer_copy, layer_size);

        // - FIND MAXIMUM VALUE AND POSITION
        int n_blocks = grid_size;
        int n_blocks_prev = n_blocks;
        local_max_kernel<<<n_blocks, blocks_size, blocks_size * sizeof(struct max_pos)>>>(d_layer, d_block_local_max, layer_size);
        
        // Iteratively reduce the block maximum until we have only one block left, which will contain the global maximum
        while (n_blocks > 1) {
            n_blocks_prev = n_blocks;
            n_blocks = (n_blocks_prev + blocks_size - 1) / blocks_size;

            max_reduction_kernel<<<n_blocks, blocks_size, blocks_size * sizeof(struct max_pos)>>>(d_block_local_max, n_blocks_prev);            
        }        
    
        // Copy the final result (single element) back to host
        struct max_pos global_max;
        cudaMemcpy(&global_max, d_block_local_max, sizeof(struct max_pos), cudaMemcpyDeviceToHost);

        maximum[i] = global_max.max;
        positions[i] = global_max.pos;
    }

    // Cleanup
    cudaFree(d_layer);
    cudaFree(d_layer_copy);
    cudaFree(d_particles);
    cudaFree(d_posval);
    cudaFree(d_block_local_max);
}
