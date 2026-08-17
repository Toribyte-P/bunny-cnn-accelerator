# 6x6 CNN Accelerator 

The purpose of this project is to create an ASIC that computes convolutions for a 6x6 input image and a 3x3 kernel. This repository contains the GDS file required to tapeout this chip, as well as the source files and testbenches used to create it. We acknowledge the MIT BeaverWorks Summer Institute for their guidance and creation of this opportunity. 

Project Contributors: Tori Porat, Han Lu, Sharada Parameswaran, Michael Evans

## Architecture
The primary I/O are the loaded matrices and the computed matrix respectively. 

The loading procedure is as follows: First, the memory bank is selected using a binary selector, with writing `0` selecting the feature map, while writing `1` selects the kernel to be written. Then, `ld_addr` selects the address within the memory bank to write to. Finally, an 8 bit `ld_data` corresponding to the data in that address is loaded. Loading for both the kernel and the feature map completes the loading process. The reading process is simple, with a `rd_addr` to specify matrix element and a 32 bit integer output via `rd_data`.

The convolution computation comprises of 2 main parts: (1) flattening the matrix into column form for use in im2col and (2) using parallel MAC (multiply and accumulate) units to compute the dot products necessary for each shifted frame in the convolution. To achieve step 1, the memory bank was modified to manipulate the address from the transformed matrix into the corresponding address for the original feature map. This way, the MAC units believe that they are accessing an intermediate column matrix, while in reality they are still accessing the matrix that was loaded, thus saving space. Multiply and accumulate units are then instantiated, accessing these memory banks. For this 6x6 case, we elected to use 4 MAC units which balances space and efficiency. An FSM controls the current frame being computed, hence coordinating data flow. 

Optimizations: 
1. Rather than using combinational circuitry to calculate the addresses of the transformed matrix, we calculated them pre-computationally and hard-wired them on the circuit, since the addresses are constant sequentially. 
2. Memory bank multiporting to allow for parallel MAC computation
3. Data resizing to reduce space, eliminating unneeded allocation. 

## Testbench

## Outputs
