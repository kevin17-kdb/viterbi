@echo off
cd /d "%~dp0.."
call xsim decoder_sim -gui -tclbatch scripts/waves.tcl
