`timescale 1ns / 1ps
module button_debounce #(
    parameter integer STABLE_CYCLES = 1000000
)(
    input wire clk,
    input wire reset_n,
    input wire btn_raw,
    output reg pressed
);
    reg sync0, sync1;
    reg stable;
    reg [31:0] count;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            sync0 <= 1'b0;
            sync1 <= 1'b0;
            stable <= 1'b0;
            count <= 0;
            pressed <= 1'b0;
        end else begin
            sync0 <= btn_raw;
            sync1 <= sync0;
            pressed <= 1'b0;
            if (sync1 == stable) begin
                count <= 0;
            end else if (count == STABLE_CYCLES - 1) begin
                stable <= sync1;
                count <= 0;
                if (sync1)
                    pressed <= 1'b1;
            end else begin
                count <= count + 1'b1;
            end
        end
    end
endmodule
