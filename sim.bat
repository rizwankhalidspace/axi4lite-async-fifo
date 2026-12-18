@echo off
call D:\fpga_asic\oss-cad-suite\environment.bat

echo === Compiling RTL and Testbench ===
iverilog -g2012 -Wall -o sim.vvp rtl\sync_2ff.sv rtl\async_fifo.sv tb\tb_async_fifo.sv
if errorlevel 1 exit /b 1

echo === Running 200-Word CDC Stress Test ===
vvp sim.vvp
