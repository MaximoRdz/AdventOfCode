#include <stdio.h>
#include <stdlib.h>
#include <math.h>

#include <cuda_runtime.h>

#define CUDA_CHECK(call) do {                         \
    cudaError_t cerr = (call);                       \
    if (cerr != cudaSuccess) {                       \
        fprintf(stderr,                              \
            "CUDA error at %s:%d\n"                  \
            "Call: %s\n"                             \
            "Error %d: %s\n",                         \
            __FILE__, __LINE__, #call,                \
            (int)cerr, cudaGetErrorString(cerr));     \
        exit(EXIT_FAILURE);                          \
    }                                                \
} while (0)

// n, a and i are stored in device registers
__global__ void saxpy(int n, float a, float *x, float *y)
{
    int i = blockIdx.x * blockDim.x + threadIdx.x;

    if (i < n) y[i] = a * x[i] + y[i];
}

int main(void)
{

    int nDevices;
    CUDA_CHECK(cudaGetDeviceCount(&nDevices));

    for (int i = 0; i < nDevices; i++) {
        cudaDeviceProp prop;
        CUDA_CHECK(cudaGetDeviceProperties(&prop, i));

        printf("\n========== GPU %d ==========\n", i);

        // General information
        printf("Device name:                 %s\n", prop.name);
        printf("Compute capability:          %d.%d\n", prop.major, prop.minor);
        printf("Integrated GPU:              %d\n", prop.integrated);

        // Memory
        printf("\n--- Memory ---\n");
        printf("Global memory:               %.2f GiB\n",
               prop.totalGlobalMem / (1024.0 * 1024 * 1024));
        printf("Constant memory:             %zu KiB\n",
               prop.totalConstMem / 1024);
        printf("Shared memory per block:     %zu KiB\n",
               prop.sharedMemPerBlock / 1024);
        printf("Shared memory per SM:        %zu KiB\n",
               prop.sharedMemPerMultiprocessor / 1024);
        printf("L2 cache size:               %d KiB\n",
               prop.l2CacheSize / 1024);
        printf("Memory bus width:            %d bits\n",
               prop.memoryBusWidth);

        // Compute resources
        printf("\n--- Compute resources ---\n");
        printf("Streaming multiprocessors:   %d\n",
               prop.multiProcessorCount);
        printf("Warp size:                   %d\n", prop.warpSize);
        printf("Registers per block:         %d\n", prop.regsPerBlock);
        printf("Registers per SM:            %d\n",
               prop.regsPerMultiprocessor);
        printf("Max threads per block:       %d\n",
               prop.maxThreadsPerBlock);
        printf("Max threads per SM:          %d\n",
               prop.maxThreadsPerMultiProcessor);
        printf("Max blocks per SM:           %d\n",
               prop.maxBlocksPerMultiProcessor);

        // Execution dimensions
        printf("\n--- Execution dimensions ---\n");
        printf("Max block dimensions:        (%d, %d, %d)\n",
               prop.maxThreadsDim[0],
               prop.maxThreadsDim[1],
               prop.maxThreadsDim[2]);
        printf("Max grid dimensions:         (%d, %d, %d)\n",
               prop.maxGridSize[0],
               prop.maxGridSize[1],
               prop.maxGridSize[2]);

        // Hardware capabilities
        printf("\n--- Capabilities ---\n");
        printf("Concurrent kernels:          %d\n",
               prop.concurrentKernels);
        printf("Asynchronous engines:        %d\n",
               prop.asyncEngineCount);
        printf("Unified addressing:          %d\n",
               prop.unifiedAddressing);
        printf("Managed memory:              %d\n",
               prop.managedMemory);
        printf("Concurrent managed access:   %d\n",
               prop.concurrentManagedAccess);
        printf("Pageable memory access:      %d\n",
               prop.pageableMemoryAccess);
        printf("Host native atomics:         %d\n",
               prop.hostNativeAtomicSupported);
        printf("Cooperative launch:          %d\n",
               prop.cooperativeLaunch);
        printf("ECC enabled:                 %d\n",
               prop.ECCEnabled);
    }

    int N = 1 << 20;
    float *h_x, *h_y, *d_x, *d_y;

    h_x = (float*)malloc(N * sizeof(float));
    h_y = (float*)malloc(N * sizeof(float));

    CUDA_CHECK(cudaMalloc(&d_x, N * sizeof(float)));
    CUDA_CHECK(cudaMalloc(&d_y, N * sizeof(float)));

    for (int i = 0; i < N; i++) {
        h_x[i] = 1.0f;
        h_y[i] = 2.0f;
    }

    // first destination second source
    CUDA_CHECK(cudaMemcpy(d_y, h_y, N * sizeof(float), cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_x, h_x, N * sizeof(float), cudaMemcpyHostToDevice));

    // <<<num_thread_blocks_in_grid, num_threads_in_block>>>    
    saxpy<<<(N + 255) / 256, 256>>>(N, 2.0f, d_x, d_y);

    CUDA_CHECK(cudaMemcpy(h_y, d_y, N * sizeof(float), cudaMemcpyDeviceToHost));

    float maxError = 0.0f;
    for (int i = 0; i < N; i++){
        maxError = max(maxError, abs(h_y[i] - 4.0f));
    }
    printf("Max error: %f\n", maxError);

    cudaFree(d_x);
    cudaFree(d_y);
    free(h_x);
    free(h_y);
}

