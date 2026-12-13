`timescale 1ns / 1ps
module tb_led_memory_game;
    reg clk = 0;
    always #5 clk = ~clk;

    reg reset_n = 0;
    reg center = 0, left = 0, up = 0, right = 0, down = 0;
    reg [1:0] sw = 0;
    wire [3:0] led;
    wire red, green, blue;
    wire [7:0] an;
    wire ca, cb, cc, cd, ce, cf, cg, dp;

    led_memory_game #(
        .CLK_HZ(1000), .DB_CYCLES(2), .TIME_SCALE(20)
    ) uut (
        .CLK100MHZ(clk), .CPU_RESETN(reset_n),
        .BTNC(center), .BTNL(left), .BTNU(up), .BTNR(right), .BTND(down),
        .SW(sw), .LED(led), .LED16_R(red), .LED16_G(green), .LED16_B(blue),
        .AN(an), .CA(ca), .CB(cb), .CC(cc), .CD(cd), .CE(ce),
        .CF(cf), .CG(cg), .DP(dp)
    );

    // 0=left, 1=up, 2=right, 3=down
    function integer seq;
        input integer index;
        begin
            case(index)
                0:seq=0; 1:seq=2; 2:seq=1; 3:seq=3;
                4:seq=0; 5:seq=1; 6:seq=3; default:seq=2;
            endcase
        end
    endfunction

    task press_center;
        begin
            @(negedge clk); center=1;
            repeat(7) @(negedge clk);
            center=0;
            repeat(7) @(negedge clk);
        end
    endtask

    task press_direction;
        input integer direction;
        begin
            @(negedge clk);
            case(direction)
                0: left=1;
                1: up=1;
                2: right=1;
                3: down=1;
            endcase
            repeat(7) @(negedge clk);
            left=0; up=0; right=0; down=0;
            repeat(7) @(negedge clk);
        end
    endtask

    task expect_state;
        input [2:0] target;
        input [255:0] description;
        begin
            if (uut.state !== target) begin
                $display("TEST FAILED: %s state=%d expected=%d", description, uut.state, target);
                $finish;
            end
        end
    endtask

    integer lvl, idx;
    initial begin
        // Watchdog: avoid indefinite simulation hangs.
        #1000000;
        $display("TEST FAILED: simulation timed out");
        $finish;
    end
    initial begin
        repeat(5) @(negedge clk);
        reset_n=1;
        repeat(5) @(negedge clk);
        expect_state(3'd0, "reset/idle");
        if (!blue) begin $display("TEST FAILED: idle blue indicator"); $finish; end

        // Wrong button test after displaying level 1.
        press_center();
        wait(uut.state == 3'd3);
        press_direction(1); // expected left(0), so this must fail
        expect_state(3'd5, "incorrect input game over");
        if (!red) begin $display("TEST FAILED: failure RGB red"); $finish; end
        $display("PASS: wrong direction triggers game over");

        // Restart; complete all 8 levels using the actual stored sequence.
        press_center();
        for(lvl=1;lvl<=8;lvl=lvl+1) begin
            wait(uut.state == 3'd3);
            for(idx=0;idx<lvl;idx=idx+1)
                press_direction(seq(idx));
            expect_state(3'd4, "level completed");
            if(uut.score !== lvl) begin
                $display("TEST FAILED: score after level %d = %d",lvl,uut.score);
                $finish;
            end
            $display("PASS: level %d completed", lvl);
        end
        wait(uut.state == 3'd6);
        if (!green || uut.score !== 8) begin
            $display("TEST FAILED: win indicator or final score"); $finish;
        end
        $display("PASS: all eight levels and win state");

        // Timeout test on restart: don't press a button.
        press_center();
        wait(uut.state == 3'd3);
        wait(uut.state == 3'd5);
        $display("PASS: response timeout triggers game over");
        $display("ALL TESTS PASSED");
        $finish;
    end
endmodule
