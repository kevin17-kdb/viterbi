# Trellis64 | How much is receiver confidence worth?

A digital VLSI project for a convolutionally coded radio link. Two synthesizable SystemVerilog builds use the same 64-state trellis. One keeps only each received sign. The other keeps three bits per observation, so a weak decision is cheaper to overturn. The experiment measures both decoding errors and FPGA resources on identical inputs.

## First run on Windows

1. Extract the archive. Open a Vivado command prompt with xvlog, xelab and xsim on PATH. Change into the extracted Trellis64 folder.
2. Run `scripts\simulate.bat`. Look for PASS and compare the four lines with results/channel.txt. The supplied vectors work without Python or a board.
3. Run `scripts\inspect.bat` after compilation. Zoom to fit. The first three transactions deliberately reset the core. After the last reset, watch phase 0 count up, phase 1 count down, and phase 2 count up again. Set index to unsigned decimal. Compare bs (soft output) with bh (hard output). The simulated clock period is 10 ns.
4. For an optional out-of-context implementation run `vivado -mode batch -source scripts/vivado.tcl`. The example target is xc7a35tcpg236-1. Override it with -tclargs followed by your installed part. Check route status and setup/hold slack in results. The 10 ns clock is a goal. External I/O timing and board pins are unspecified. This flow does not produce a board bitstream.

The Windows/Vivado scripts are provided for local use and have not been run here. The recorded results come from open-source tools.

## Reproduce on Linux

From this directory with GNU Make, Python 3.10+, Icarus Verilog and Yosys with ABC installed, run these separately.

```sh
make vectors
make test
make map
```

For the recorded Verilator 5.054 regression, use `make fast` with Verilator and a C++ compiler, or `make fast VERILATOR=verilator-cli` for that executable name. See results/verilator.txt. The Icarus run may take several minutes.

The vector generator overwrites sim/vectors.hex. Each line holds two padding bits, 768 bits of received pairs (earliest pair at the low end of that field), then three 122-bit strings in order of transmitted data, expected hard output and expected soft output. The earliest data bit is at bit 121 of each string. sim/tb.sv runs both builds together. The Python model expands forward from each reachable predecessor and carries complete messages. The RTL computes each destination in parallel and stores one predecessor choice per state per step.

## Read the circuit

- A rising edge transfers a pair when in_valid and in_ready are both high. A source must hold a pending pair until accepted. Supply exactly 128 pairs per frame. Assert synchronous active-high rst across a rising edge to discard a partial frame. No frame marker is needed.
- Start the encoder in zero. Shift left and insert one data bit at the low end. Send the parity of the seven-bit transition masked by octal 171 then 133, on parallel ports A and B. After 122 payload bits append six zeros. This fixes the final state at zero. For a first bit of one both parities are one.
- Branch cost for observation x is x for expected zero or (2^Q − 1) − x for expected one. Add both observations. With Q=1 this counts mismatches. With Q=3 a pair (6,4) costs 4 against 11 and 10 against 00. The hard build would score these 0 and 2.
- Destination s has predecessors s >> 1 and (s >> 1) + 32. Each add-compare-select unit takes the cheaper accumulated path. Ties choose the smaller predecessor. At reset only state zero has cost zero. Unreachable states retain the all-ones sentinel until reached. Worst finite cost is 128 × 2 × 7 = 1792 (11 bits), or 256 (9 bits) for hard decisions. Neither can reach its sentinel.
- Store 128 × 64 = 8192 decision bits. During traceback read the low state bit as the recovered input and restore the missing oldest state bit from the chosen predecessor. Skip the six tail positions. Write the other bits by index, then send them forward. out_last marks the final payload bit. The output freezes while out_ready is low.
- The core processes one pair per receive cycle. With no stalls a frame occupies 128 receive + 128 traceback + 122 output = 378 cycles. Sustained payload rate is 122/378 times the clock frequency. Upstream buffering is required for continuous radio samples.

## Evidence

| Noise σ | Hard bit errors | Soft bit errors | Tested payload bits per build |
|---|---:|---:|---:|
| 0 | 0 | 0 | 7808 |
| 0.7 | 153 | 0 | 7808 |
| 0.9 | 1689 | 395 | 7808 |
| 1.1 | 3115 | 2108 | 7808 |

Each group contains 64 frames. Symbols are ±1 plus independent Gaussian noise with standard deviation σ. Quantize by clipping floor(4 + 2y) into [0,7]. Hard decisions use the top bit. Seed 640171 fixes this sample. Zero observed errors does not imply a zero underlying error rate. The simulated channel has no fading or synchronization errors. σ is not Eb/N0.

| Yosys 0.52 xc7 mapping | Q=1 | Q=3 |
|---|---:|---:|
| Estimated logic cells | 1844 | 2185 |
| Flip-flops (FDRE + FDSE) | 779 | 907 |
| CARRY4 | 454 | 458 |
| RAMB36E1 | 1 | 1 |

See the final statistics in results/map1.log and map3.log. Both structural checks report zero problems. The logs also show metric registers expanded and block RAM address ports resized. Mapping is an estimate before placement and routing. No silicon area, measured clock, power, board validation or post-map simulation is claimed.

## Make the project yours

1. Draw the two incoming paths for state 5 by hand. Check predecessors 2 and 34. Compute both labels and check which predecessor wins when their metrics tie and the costs match.
2. Make a copy and change the comparison from < to <=. Run the same tests. Find the first divergence and explain why equally good paths can yield different data. Restore the original comparison.
3. Add a Q=2 build. Use the upper two bits of each observation, peak 3 in Python, and extend the scoreboard. Compare all three builds at the same seed. Repeat with several seeds before generalizing.
4. Try splitting the receive and traceback engines with alternating history banks. Sketch what happens if output stalls indefinitely before writing RTL. Measure the new cycle count and memory use.

For an interview, lead with the engineering decision. At σ=0.9 this run had 1294 fewer wrong bits for 341 additional estimated logic cells. Explain why saving confidence helps, where the 8192 bits come from, why one input per receive cycle does not mean one payload bit per clock, and how you verified these conclusions.

### Negative test

In a separate copy with the tie rule reversed and the loop starting at frame 64, Icarus flagged frame 65, bit 110 (zero-based). That checks whether the scoreboard can catch a subtle design change. The delivered comparator uses strict less-than. The Icarus baseline used XOR to count differing bits. The final Verilator run used an equivalent conditional increment to avoid testbench width warnings.
