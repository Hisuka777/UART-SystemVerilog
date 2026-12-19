# Standalone UART RX regression (real synchronizer, independent serial driver).
# Execute from the repository root using: do sim/run_uart_rx.do
catch {quit -sim}
if {![file exists work_rx]} {
    vlib work_rx
}
vlog -sv -work work_rx rtl/rx_synchronizer.sv
vlog -sv -work work_rx rtl/uart_rx.sv
vlog -sv -work work_rx tb/test_uart_rx.sv

vsim -t 1ps -voptargs=+acc work_rx.test_uart_rx
view wave
add wave -divider "External serial input and outputs"
add wave sim:/test_uart_rx/clk
add wave sim:/test_uart_rx/rst
add wave sim:/test_uart_rx/rx_line
add wave sim:/test_uart_rx/rx_sync
add wave sim:/test_uart_rx/rx_data
add wave sim:/test_uart_rx/rx_valid

add wave -divider "RX FSM internals"
add wave sim:/test_uart_rx/u_uart_rx/state
add wave sim:/test_uart_rx/u_uart_rx/rx_counter
add wave sim:/test_uart_rx/u_uart_rx/bit_idx
add wave sim:/test_uart_rx/u_uart_rx/data_reg

add wave -divider "Self-checking regression"
add wave sim:/test_uart_rx/valid_frames
add wave sim:/test_uart_rx/rejects
add wave sim:/test_uart_rx/expecting_valid
run -all
wave zoom full
