.PHONY: test vectors map

test:
	mkdir -p build results
	iverilog -g2012 -s tb -o build/tb rtl/trellis64.sv sim/tb.sv
	vvp build/tb > results/simulation.txt || (cat results/simulation.txt && exit 1)
	cat results/simulation.txt
	grep -q '^PASS' results/simulation.txt

vectors:
	python3 sim/reference.py > results/channel.txt
	cat results/channel.txt

map:
	sh scripts/map.sh

.PHONY: fast
VERILATOR ?= verilator
fast:
	$(VERILATOR) --binary --timing -Wno-fatal -j 4 --top-module tb rtl/trellis64.sv sim/tb.sv
	obj_dir/Vtb > results/verilator.txt
	cat results/verilator.txt
	grep -q '^PASS' results/verilator.txt
