`timescale 1ns/1ps
module main_tb;
    reg clk = 0;
    always #10 clk = ~clk; // 50 MHz
    reg [3:0] KEY = 4'b1110;
    reg w = 0, s = 0, space = 0, space_up = 0, game_tick = 0;
    integer test_case = 0;
    integer errors = 0;
    main dut (.CLOCK_50(clk), .PS2_CLK(1'b1), .PS2_DAT(1'b1),
              .SW(10'd0), .KEY(KEY));

    // Drive decoded keyboard signals, not the PS/2 serial interface.
    initial begin
        force dut.w_press = w;
        force dut.s_press = s;
        force dut.w_down = w;
        force dut.s_down = s;
        force dut.space_down = space;
        force dut.space_press = 1'b0;
        force dut.space_release = space_up;
        force dut.tick = game_tick;
    end

    task check;
        input condition;
        input [8*100-1:0] message;
        begin
            if (condition !== 1'b1) begin
                errors = errors + 1;
                $display("FAIL case %0d: %0s", test_case, message);
            end
        end
    endtask

    task tap_angle;
        input use_w;
        input integer count;
        integer i;
        begin
            for (i=0; i<count; i=i+1) begin
                @(negedge clk); w=use_w; s=!use_w;
                @(negedge clk); w=0; s=0;
            end
        end
    endtask

    task jump;
        input integer distance;
        integer i;
        begin
            @(negedge clk); space=1;
            force dut.space_press = 1'b1;
            @(negedge clk);
            force dut.space_press = 1'b0;
            for (i=1; i<distance; i=i+1) begin
                game_tick=1;
                @(negedge clk); game_tick=0;
                @(negedge clk);
            end
            space=0; space_up=1;
            @(negedge clk); space_up=0;
        end
    endtask

    // Shorten only the wait counters; the actual FSM and pixel drawing run normally.
    // 500 cycles for the landing pause, 30 for each slide pause.
    initial forever begin
        @(negedge clk);
        if (dut.state == 4'd8) begin
            if (!dut.sliding && dut.wait_count == 500) begin
                force dut.wait_count = 26'd49999999;
                @(negedge clk); release dut.wait_count;
            end else if (dut.sliding && dut.wait_count == 30) begin
                force dut.wait_count = 26'd499999;
                @(negedge clk); release dut.wait_count;
            end
        end
    end

    task verify_jump;
        input integer expected_angle, expected_dist, expected_x, expected_y;
        input expected_left;
        integer old_x, old_y, x_now, y_now;
        begin
            wait (dut.move_ok === 1'b1); @(negedge clk);
            check(dut.move_angle == expected_angle, "latched jump angle");
            check(dut.move_dist == expected_dist, "latched distance");
            check(dut.jump_side == expected_left, "jump direction");
            check(dut.sprite_x == expected_x && dut.sprite_y == expected_y, "jump endpoint");
            $display("Case %0d: angle=%0d distance=%0d endpoint=(%0d,%0d)",
                     test_case, dut.move_angle, dut.move_dist, dut.sprite_x, dut.sprite_y);
            wait (dut.state == 4'd8); @(negedge clk);
            repeat (100) begin
                @(negedge clk);
                check(dut.state == 4'd8 && dut.sprite_x == expected_x &&
                      dut.sprite_y == expected_y && !dut.sliding, "stationary landing pause");
            end
            old_x=expected_x; old_y=expected_y;
            while (dut.state != 4'd2) begin
                @(negedge clk);
                x_now=dut.sprite_x; y_now=dut.sprite_y;
                if (x_now != old_x || y_now != old_y) begin
                    check(dut.sliding, "movement occurs during slide");
                    check(x_now == (old_x < 78 ? old_x+1 : old_x > 78 ? old_x-1 : 78), "one-pixel X return");
                    check(y_now == (old_y < 56 ? old_y+1 : old_y > 56 ? old_y-1 : 56), "one-pixel Y return");
                end
                old_x=x_now; old_y=y_now;
            end
            check(dut.at_home && !dut.sliding, "returned to center and idle");
        end
    endtask

    initial begin
        repeat (20) @(negedge clk); KEY=4'b1111;
        wait (dut.state == 4'd2); @(negedge clk);
        check(dut.angle == 90, "initial angle 90 degrees");
        test_case=1;
        tap_angle(1,3); check(dut.angle == 111, "W increases angle to 111");
        jump(20); verify_jump(111,20,71,37,1'b1);
        test_case=2;
        tap_angle(0,6); check(dut.angle == 69, "S decreases angle to 69");
        jump(20); verify_jump(69,20,85,37,1'b0);
        test_case=3;
        tap_angle(0,5); check(dut.angle == 34, "S decreases angle to 34");
        jump(45); verify_jump(34,45,115,31,1'b0);
        check(dut.cur_idx == 1 && dut.plat_w[0] == 0, "new platform retained, old platform removed");
        check(dut.plat_x[1] == 69, "new platform slides with sprite");
        if (errors == 0) $display("PASS: all jump and slide checks passed");
        else $display("FAIL: %0d checks failed", errors);
        $finish;
    end
    initial begin
        #10000000;
        $display("FAIL: timeout, case=%0d state=%0d", test_case, dut.state);
        $finish;
    end
endmodule
