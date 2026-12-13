`timescale 1ns / 1ps

 module led_memory_game #(
    parameter integer CLK_HZ = 100000000,
    parameter integer DB_CYCLES = 1000000,
    parameter integer TIME_SCALE = 1
)(
    input wire CLK100MHZ,
    input wire CPU_RESETN,
    input wire BTNC,
    input wire BTNL,
    input wire BTNU,
    input wire BTNR,
    input wire BTND,
    input wire [1:0] SW,
    output reg [3:0] LED,
    output reg LED16_R,
    output reg LED16_G,
    output reg LED16_B,
    output wire [7:0] AN,
    output wire CA, CB, CC, CD, CE, CF, CG, DP
);
    // TIME_SCALE=1 on the real FPGA; use 100 in the simulation testbench.
    localparam integer TICK_DIV = (CLK_HZ / 1000 < 1) ? 1 : CLK_HZ / 1000;
    localparam integer DISP_EASY = (700 / TIME_SCALE < 2) ? 2 : 700 / TIME_SCALE;
    localparam integer DISP_MED  = (500 / TIME_SCALE < 2) ? 2 : 500 / TIME_SCALE;
    localparam integer DISP_HARD = (300 / TIME_SCALE < 2) ? 2 : 300 / TIME_SCALE;
    localparam integer GAP_EASY  = (300 / TIME_SCALE < 2) ? 2 : 300 / TIME_SCALE;
    localparam integer GAP_MED   = (250 / TIME_SCALE < 2) ? 2 : 250 / TIME_SCALE;
    localparam integer GAP_HARD  = (150 / TIME_SCALE < 2) ? 2 : 150 / TIME_SCALE;
    localparam integer LIMIT_EASY = (5000 / TIME_SCALE < 2) ? 2 : 5000 / TIME_SCALE;
    localparam integer LIMIT_MED  = (3000 / TIME_SCALE < 2) ? 2 : 3000 / TIME_SCALE;
    localparam integer LIMIT_HARD = (2000 / TIME_SCALE < 2) ? 2 : 2000 / TIME_SCALE;
    localparam integer SUCCESS_MS = (800 / TIME_SCALE < 2) ? 2 : 800 / TIME_SCALE;
    localparam integer FLASH_MS   = (500 / TIME_SCALE < 2) ? 2 : 500 / TIME_SCALE;

    localparam [2:0] ST_IDLE    = 3'd0,
                     ST_SHOW_ON = 3'd1,
                     ST_SHOW_OFF= 3'd2,
                     ST_INPUT   = 3'd3,
                     ST_SUCCESS = 3'd4,
                     ST_FAIL    = 3'd5,
                     ST_WIN     = 3'd6;

    // Fixed 8-symbol sequence. Each entry encodes one of four LEDs/buttons.
    // 0=Left, 1=Up, 2=Right, 3=Down.
    function [1:0] symbol_at;
        input [2:0] index;
        begin
            case (index)
                3'd0: symbol_at = 2'd0;
                3'd1: symbol_at = 2'd2;
                3'd2: symbol_at = 2'd1;
                3'd3: symbol_at = 2'd3;
                3'd4: symbol_at = 2'd0;
                3'd5: symbol_at = 2'd1;
                3'd6: symbol_at = 2'd3;
                default: symbol_at = 2'd2;
            endcase
        end
    endfunction

    reg [2:0] state;
    reg [3:0] level;    // 1..8 symbols in the current level
    reg [3:0] score;    // number of completed levels, 0..8
    reg [2:0] show_index;
    reg [2:0] input_index;
    reg [1:0] difficulty;
    reg [15:0] elapsed_ms;
    reg [31:0] tick_count;
    wire ms_tick = (tick_count == TICK_DIV - 1);
    wire p_center, p_left, p_up, p_right, p_down;
    wire [3:0] press = {p_down, p_right, p_up, p_left};

    button_debounce #(.STABLE_CYCLES(DB_CYCLES)) deb_center
        (.clk(CLK100MHZ), .reset_n(CPU_RESETN), .btn_raw(BTNC), .pressed(p_center));
    button_debounce #(.STABLE_CYCLES(DB_CYCLES)) deb_left
        (.clk(CLK100MHZ), .reset_n(CPU_RESETN), .btn_raw(BTNL), .pressed(p_left));
    button_debounce #(.STABLE_CYCLES(DB_CYCLES)) deb_up
        (.clk(CLK100MHZ), .reset_n(CPU_RESETN), .btn_raw(BTNU), .pressed(p_up));
    button_debounce #(.STABLE_CYCLES(DB_CYCLES)) deb_right
        (.clk(CLK100MHZ), .reset_n(CPU_RESETN), .btn_raw(BTNR), .pressed(p_right));
    button_debounce #(.STABLE_CYCLES(DB_CYCLES)) deb_down
        (.clk(CLK100MHZ), .reset_n(CPU_RESETN), .btn_raw(BTND), .pressed(p_down));

    wire [15:0] display_duration = (difficulty == 2'b00) ? DISP_EASY :
                                   (difficulty == 2'b01) ? DISP_MED : DISP_HARD;
    wire [15:0] gap_duration = (difficulty == 2'b00) ? GAP_EASY :
                               (difficulty == 2'b01) ? GAP_MED : GAP_HARD;
    wire [15:0] response_limit = (difficulty == 2'b00) ? LIMIT_EASY :
                                 (difficulty == 2'b01) ? LIMIT_MED : LIMIT_HARD;

    always @(posedge CLK100MHZ or negedge CPU_RESETN) begin
        if (!CPU_RESETN)
            tick_count <= 0;
        else if (ms_tick)
            tick_count <= 0;
        else
            tick_count <= tick_count + 1'b1;
    end

    always @(posedge CLK100MHZ or negedge CPU_RESETN) begin
        if (!CPU_RESETN) begin
            state <= ST_IDLE;
            level <= 0;
            score <= 0;
            show_index <= 0;
            input_index <= 0;
            difficulty <= 0;
            elapsed_ms <= 0;
        end else if (p_center) begin
            // Center starts/restarts the game at any time.
            difficulty <= SW;
            level <= 1;
            score <= 0;
            show_index <= 0;
            input_index <= 0;
            elapsed_ms <= 0;
            state <= ST_SHOW_ON;
        end else begin
            case (state)
                ST_IDLE: begin
                    elapsed_ms <= 0;
                end
                ST_SHOW_ON: if (ms_tick) begin
                    if (elapsed_ms >= display_duration - 1) begin
                        elapsed_ms <= 0;
                        state <= ST_SHOW_OFF;
                    end else elapsed_ms <= elapsed_ms + 1'b1;
                end
                ST_SHOW_OFF: if (ms_tick) begin
                    if (elapsed_ms >= gap_duration - 1) begin
                        elapsed_ms <= 0;
                        if (show_index + 1 >= level) begin
                            show_index <= 0;
                            input_index <= 0;
                            state <= ST_INPUT;
                        end else begin
                            show_index <= show_index + 1'b1;
                            state <= ST_SHOW_ON;
                        end
                    end else elapsed_ms <= elapsed_ms + 1'b1;
                end
                ST_INPUT: begin
                    if (|press) begin
                        // Exactly one newly pressed direction must match.
                        if (press == (4'b0001 << symbol_at(input_index))) begin
                            elapsed_ms <= 0;
                            if (input_index + 1 >= level) begin
                                score <= score + 1'b1;
                                state <= ST_SUCCESS;
                            end else input_index <= input_index + 1'b1;
                        end else begin
                            elapsed_ms <= 0;
                            state <= ST_FAIL;
                        end
                    end else if (ms_tick) begin
                        if (elapsed_ms >= response_limit - 1) begin
                            elapsed_ms <= 0;
                            state <= ST_FAIL;
                        end else elapsed_ms <= elapsed_ms + 1'b1;
                    end
                end
                ST_SUCCESS: if (ms_tick) begin         
                  if (elapsed_ms >= SUCCESS_MS - 1) begin
                        elapsed_ms <= 0;
                        if (level == 8) begin
                            state <= ST_WIN;
                        end else begin
                            level <= level + 1'b1;
                            show_index <= 0;
                            input_index <= 0;
                            state <= ST_SHOW_ON;
                        end
                    end else elapsed_ms <= elapsed_ms + 1'b1;
                end
                ST_FAIL: if (ms_tick) begin
                    if (elapsed_ms >= FLASH_MS - 1)
                        elapsed_ms <= 0;
                    else elapsed_ms <= elapsed_ms + 1'b1;
                end
                ST_WIN: if (ms_tick) begin
                    if (elapsed_ms >= FLASH_MS - 1)
                        elapsed_ms <= 0;
                    else elapsed_ms <= elapsed_ms + 1'b1;
                end
                default: state <= ST_IDLE;
            endcase
        end
    end

    always @(*) begin
        LED = 4'b0000;
        LED16_R = 1'b0;
        LED16_G = 1'b0;
        LED16_B = 1'b0;
        case (state)
            ST_IDLE: LED16_B = 1'b1;
            ST_SHOW_ON: LED = (4'b0001 << symbol_at(show_index));
            ST_SUCCESS: begin
                LED = 4'b1111;
                LED16_G = 1'b1;
            end
            ST_FAIL: begin
                LED16_R = 1'b1;
                LED = (elapsed_ms < FLASH_MS/2) ? 4'b1111 : 4'b0000;
            end
            ST_WIN: begin
                LED16_G = 1'b1;
                LED = (elapsed_ms < FLASH_MS/2) ? 4'b1111 : 4'b0000;
            end
            default: begin end
        endcase
    end

    seven_seg_display #(.SCAN_DIV((CLK_HZ / 1000 < 2) ? 2 : CLK_HZ / 1000)) digits (
        .clk(CLK100MHZ), .reset_n(CPU_RESETN),
        .level(level), .score(score),
        .AN(AN), .CA(CA), .CB(CB), .CC(CC), .CD(CD),
        .CE(CE), .CF(CF), .CG(CG), .DP(DP)
    );
endmodule
