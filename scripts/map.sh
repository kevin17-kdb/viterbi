#!/bin/sh
set -eu
mkdir -p results
for q in 1 3; do
  yosys -l results/map$q.log -Q -T -p "read_verilog -sv rtl/trellis64.sv; chparam -set Q $q trellis64; synth_xilinx -family xc7 -top trellis64 -noiopad; check -assert; stat -tech xilinx" >/dev/null
  tail -35 results/map$q.log
done
