# Learning lab — Independent UART RX verification (first regression)

**Status: new self-checking testbench committed; no Questa run result has yet been supplied.** Do not claim PASS until the author's simulation produces the expected summary.

## Why test RX without loopback?

The original `tb/test_UART.sv` connects `rx = tx`, so the receiver always sees traffic from the project's own transmitter. A standalone RX testbench drives the input directly and can deliberately produce malformed serial frames. The testbench uses the real `rx_synchronizer` followed by the current `uart_rx`, with no transmitter or baud-generator dependency.

### Configuration

- Clock: 50 MHz, 20 ns period.
- Nominal baud: 115200; 434 clock cycles per bit; 217 cycles for half-bit validation.
- 8N1: one LOW start, eight data bits least significant bit first, one HIGH stop.
- External input changes at falling edges of `clk`, away from the DUT rising sampling edge.
- The receiver's published data is checked only when `rx_valid` asserts. A monitor additionally fails if a malformed frame produces any `rx_valid` pulse.

## Test cases in `tb/test_uart_rx.sv`

| Case | Independent stimulus | Expected behavior |
| --- | --- | --- |
| Valid frame | `0x55`, correct STOP | Exactly one `rx_valid` and `rx_data==0x55` |
| False start | 40-clock LOW pulse followed by HIGH | Reject; return to `STATE_IDLE`; no `rx_valid` |
| Framing error | Full `0x53` payload with LOW STOP | No `rx_valid`, preserve last published `rx_data` |
| Recovery | Valid `0xA6` after malformed traffic | Exactly one `rx_valid` and `rx_data==0xA6` |

The current RTL does **not** expose a framing-error flag. This regression checks that a LOW STOP bit prevents valid data publication, not that an error code is reported.

## How RX start validation works

In `STATE_IDLE`, a sampled LOW transitions RX to `STATE_START`. At `rx_counter == HALF_BIT - 1`, the FSM checks whether `rx_sync` is still LOW. If HIGH, this was a false start, and the FSM returns to IDLE. If LOW, the counter resets and RX enters `STATE_DATA`; the first data-bit sample occurs one complete bit period later. Entering DATA does **not** mean sampling D0 immediately.

## Run in Questa (from repository root)

```tcl
quit -sim
cd {C:/Users/hp/Downloads/UART/UART-SystemVerilog}
do sim/run_uart_rx.do
```

The script compiles `rtl/rx_synchronizer.sv`, `rtl/uart_rx.sv`, and `tb/test_uart_rx.sv` into `work_rx`, opens Wave, adds the serial signal, synchronized signal, RX state, counter, data register and valid/data outputs **before** `run -all`.

**Expected (not yet observed):**

```text
PASS: independent 8N1 frame 55
PASS: 40-clock false start rejected; RX returned IDLE
PASS: invalid STOP bit rejected (no rx_valid)
PASS: independent 8N1 frame a6
RX INDEPENDENT SUMMARY: 2 valid frames passed, 2 rejection tests passed
```

If it fails, record the first assertion message and the corresponding waveform window; fix the root cause before updating the result. The regression is deliberately limited to the default 50 MHz / 115200 baud configuration. The RX counter remains fixed at 9 bits, requiring a later parameter-width fix for slower baud rates.
