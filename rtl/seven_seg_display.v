`timescale 1ns / 1ps
module seven_seg_display #(
    parameter integer SCAN_DIV = 100000
)(
    input wire clk,
    input wire reset_n,
    input wire [3:0] level,
    input wire [3:0] score,
    output reg [7:0] AN,
    output wire CA, CB, CC, CD, CE, CF, CG, DP
);
    reg [31:0] scan_count;
    reg select_digit;
    reg [3:0] digit;
    reg [6:0] seg;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            scan_count <= 0;
            select_digit <= 0;
        end else if (scan_count == SCAN_DIV - 1) begin
            scan_count <= 0;
            select_digit <= ~select_digit;
        end else begin
            scan_count <= scan_count + 1'b1;
        end
    end

    always @(*) begin
        AN = 8'b11111111; // active-low anodes
        if (!select_digit) begin
            AN[0] = 1'b0; // rightmost: current level
            digit = level;
        end else begin
            AN[1] = 1'b0; // next digit: completed levels (score)
            digit = score;
        end

        // Segment order: {CA, CB, CC, CD, CE, CF, CG}; active low
        case (digit)
            4'd0: seg = 7'b0000001;
            4'd1: seg = 7'b1001111;
            4'd2: seg = 7'b0010010;
            4'd3: seg = 7'b0000110;
            4'd4: seg = 7'b1001100;
            4'd5: seg = 7'b0100100;
            4'd6: seg = 7'b0100000;
            4'd7: seg = 7'b0001111;
            4'd8: seg = 7'b0000000;
            4'd9: seg = 7'b0000100;
            default: seg = 7'b1111111;
        endcase
    end

    assign {CA, CB, CC, CD, CE, CF, CG} = seg;
    assign DP = 1'b1; // decimal point off
endmodule
