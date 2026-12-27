# Changelog

## 0.2.0 (unreleased)

Needs elixir_hls 0.4.

- **Renamed:** the package `atomvm_tang25k_rpi_display_35inch` is `ehls_ili9486`, its module `EHLS.RPiDisplay35` is `EHLS.ILI9486`.
- A drawing engine in the FPGA owns the display: it sets the panel up after reset and runs the drawing of the CPU and of circuits, a
  transaction at a time. `:lcd.fill/5` and `:lcd.text/6` return once their drawing is on its way; `:lcd.wait/0` waits for its end (#2).
- Circuits draw: the sinks `lcd_ops()` and `lcd_pixels(x, y, w, h)` in a `definstance`.
- New: `:lcd.ops/1`, any drawing commands, and `:lcd.clock/1`, the display's clock.
- `:lcd` runs on Nerves too, in Erlang; on AtomVM its NIFs take the functions' place. The display's clock follows the SoC's.
- DC and CS keep their levels for 400 ns after a word before they change, which the display's shift registers need.

## 0.1.0 (2026-11-20)

As `atomvm_tang25k_rpi_display_35inch`: `:lcd`, the display and its touch panel from the CPU.
