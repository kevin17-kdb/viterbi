@echo off
cd /d "%~dp0.."
call xvlog -sv rtl/trellis64.sv sim/tb.sv || exit /b 1
call xelab tb -debug typical -s decoder_sim || exit /b 1
call xsim decoder_sim -runall
