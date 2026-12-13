# FPGA LED Memory Game

Watch a pattern of LEDs, then repeat it with the direction buttons on a Nexys A7-100T. Each round adds one direction. A wrong press or a timeout ends the game. The entire game runs in Verilog on the Artix-7 FPGA.

[Watch the board demo](https://drive.google.com/file/d/1vaw-53kK7VvKuMqYUVwWpyWr6vJelcUS/view?usp=sharing) | [Read the academic report](Academic%20Report.pdf) | [Explore verification results](Verifcation_results/)

## Play on the board

1. Connect a Nexys A7-100T via USB. In Vivado Hardware Manager, open the target and program the FPGA with the [archived bitstream](artifacts/led_memory_game.runs/impl_1/led_memory_game.bit) or rebuild it as described below.
2. Set switches `SW[1:0]` and press the center button. The game samples the difficulty when a game starts.
3. Watch the LEDs. When playback ends, reproduce the pattern using **LED0 = Left**, **LED1 = Up**, **LED2 = Right** and **LED3 = Down**. For example, the first three rounds are Left, Left / Right, then Left / Right / Up.
4. The seven-segment display tracks the level and score. Green indicates success, red indicates a loss and blue indicates idle. Press the center button to play again or use the active-low CPU reset to return to idle.

| Switches | Difficulty | LED on | Gap | Time per response |
| --- | --- | ---: | ---: | ---: |
| 00 | Easy | 700 ms | 300 ms | 5 s |
| 01 | Medium | 500 ms | 250 ms | 3 s |
| 10 or 11 | Hard | 300 ms | 150 ms | 2 s |

## How it works

- [Game controller](rtl/led_memory_game.v) implements a seven-state finite state machine for idle, playback, gaps, input, level completion, loss and win. It uses a fixed eight-symbol sequence and a millisecond tick derived from the 100 MHz board clock.
- [Button debounce](rtl/button_debounce.v) filters mechanical bounce so a single press counts once.
- [Display driver](rtl/seven_seg_display.v) multiplexes the score and level on the board display.
- [Pin and timing constraints](constraints/led_memory_game.xdc) target the Nexys A7-100T, part `xc7a100tcsg324-1`.

## Run the self-checking simulation

From the repository root in a Vivado command prompt, run the following commands. No board is required. The simulation was tested with Vivado 2018.2.

```sh
xvlog rtl/button_debounce.v rtl/seven_seg_display.v rtl/led_memory_game.v sim/tb_led_memory_game.v
xelab tb_led_memory_game -s game_sim
xsim game_sim -runall
```

The [testbench](sim/tb_led_memory_game.v) speeds up the timers and checks a wrong direction, all eight levels, the win state and a timeout. A successful run ends with `ALL TESTS PASSED`.

![Vivado testbench waveform](Verifcation_results/Simulation_Results/Simulation_Waveform.jpeg)

## Rebuild in Vivado

Open [led_memory_game.xpr](led_memory_game/led_memory_game.xpr) with the repository folders intact. Use `led_memory_game` as the design top and `tb_led_memory_game` as the simulation top. Run synthesis, implementation and timing analysis before generating a bitstream. The [archived outputs](artifacts/) are separate from new Vivado runs.

The submitted build used **298 LUTs and 280 registers**, with no block RAM or DSP slices. The [timing report](Verifcation_results/Implementation_Results/Implementation_Report_TimingSummary.txt) shows negative setup and hold slack at 100 MHz (WNS -2.886 ns, WHS -1.068 ns). The board demo shows functional play. Timing closure remains open.

## Team

Digital System Design (CS-431), NED University of Engineering and Technology

Abdul Moazzam, Areeba Khan, Zara Akram and Fahad Navai
