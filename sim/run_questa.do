# Full UART TX/RX loopback regression - run from the repository root.
# This script compiles the RTL and testbench and adds waveforms BEFORE run -all.
# This is not a timing-signoff script; simulation evidence only.
transcript on

# Unload any previous Questa simulation; otherwise library replacement or
# changing directories may fail.
catch {quit -sim}
if {[file exists work]} {
    vdel -lib work -all
}
vlib work
vmap work work

vlog -work work -sv rtl/baud_generator.sv
vlog -work work -sv rtl/uart_tx.sv
vlog -work work -sv rtl/rx_synchronizer.sv
vlog -work work -sv rtl/uart_rx.sv
vlog -work work -sv rtl/UART.sv
vlog -work work -sv tb/test_UART.sv

# +acc retains hierarchy for the Wave viewer; it may emit a benign
# optimization-access warning in Questa.
vsim -t 1ps -voptargs=+acc work.tb_uart

view wave
add wave -divider "Top-level UART testbench"
add wave sim:/tb_uart/clk
add wave sim:/tb_uart/rst
add wave sim:/tb_uart/tx_start
add wave sim:/tb_uart/tx_data
add wave sim:/tb_uart/tx_busy
add wave sim:/tb_uart/tx
add wave sim:/tb_uart/rx
add wave sim:/tb_uart/rx_data
add wave sim:/tb_uart/rx_valid

add wave -divider "Transmitter internals"
add wave sim:/tb_uart/dut/baud_tick
add wave sim:/tb_uart/dut/u_uart_tx/state
add wave sim:/tb_uart/dut/u_uart_tx/bit_idx
add wave sim:/tb_uart/dut/u_uart_tx/data_reg

add wave -divider "Receiver internals"
add wave sim:/tb_uart/dut/rx_sync
add wave sim:/tb_uart/dut/u_uart_rx/state
add wave sim:/tb_uart/dut/u_uart_rx/bit_idx
add wave sim:/tb_uart/dut/u_uart_rx/rx_counter

run -all
wave zoom full
