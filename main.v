module main #(
module main (
    parameter TICK_COUNT = 4999999,
    parameter WAIT_1S_COUNT = 49999999,
    parameter SLIDE_DELAY_COUNT = 499999
) (
        input wire CLOCK_50,            // On Board 50 MHz
        input wire CLOCK_50,            // On Board 50 MHz
        input wire PS2_CLK,             // PS/2 keyboard clock
        input wire PS2_CLK,             // PS/2 keyboard clock
        input wire PS2_DAT,             // PS/2 keyboard data
        input wire PS2_DAT,             // PS/2 keyboard data
        input wire [9:0] SW,            // On board Switches
        input wire [9:0] SW,            // On board Switches
        input wire [3:0] KEY,           // On board push buttons
        input wire [3:0] KEY,           // On board push buttons
        output wire [6:0] HEX0,         // HEX displays
        output wire [6:0] HEX0,         // HEX displays
        output wire [6:0] HEX1,
        output wire [6:0] HEX1,
        output wire [6:0] HEX2,
        output wire [6:0] HEX2,
        output wire [6:0] HEX3,
        output wire [6:0] HEX3,
        output wire [6:0] HEX4,
        output wire [6:0] HEX4,
        output wire [6:0] HEX5,
        output wire [6:0] HEX5,
        output wire [9:0] LEDR,         // LEDs
        output wire [9:0] LEDR,         // LEDs
        // VGA pins (driven by the vga_adapter instantiated below)
        // VGA pins (driven by the vga_adapter instantiated below)
        output wire [7:0] VGA_R,
        output wire [7:0] VGA_R,
        output wire [7:0] VGA_G,
        output wire [7:0] VGA_G,
        output wire [7:0] VGA_B,
        output wire [7:0] VGA_B,
        output wire VGA_HS,
        output wire VGA_HS,
        output wire VGA_VS,
        output wire VGA_VS,
        output wire VGA_BLANK_N,
        output wire VGA_BLANK_N,
        output wire VGA_SYNC_N,
        output wire VGA_SYNC_N,
        output wire VGA_CLK
        output wire VGA_CLK
);
);
        //power-on reset: holds everything in reset for ~15 clocks after the FPGA is programmed
        //power-on reset: holds everything in reset for ~15 clocks after the FPGA is programmed
        reg [3:0] por = 4'd0;
        reg [3:0] por = 4'd0;
        always @(posedge CLOCK_50)
        always @(posedge CLOCK_50)
                if (por != 4'hF) por <= por + 4'd1;
                if (por != 4'hF) por <= por + 4'd1;
        wire resetn = KEY[0] & (por == 4'hF);
        wire resetn = KEY[0] & (por == 4'hF);
        //=====================================================================
        //=====================================================================
        //  clocks
        //  clocks
        //=====================================================================
        //=====================================================================
        //100 ms tick: auto-repeat of the angle keys
        //100 ms tick: auto-repeat of the angle keys
        reg [25:0] slow_count;
        reg [25:0] slow_count;
        wire tick = (slow_count == TICK_COUNT);
        wire tick = (slow_count == 26'd4999999);
        always @(posedge CLOCK_50) begin
        always @(posedge CLOCK_50) begin
                if (!resetn || tick)
                if (!resetn || tick)
                        slow_count <= 26'd0;
                        slow_count <= 26'd0;
                else
                else
                        slow_count <= slow_count + 1'b1;
                        slow_count <= slow_count + 1'b1;
        end
        end
        //charge clock: while space is held the jump distance grows by 1 pixel per charge tick
        //charge clock: while space is held the jump distance grows by 1 pixel per charge tick
        localparam [25:0] CHARGE_CYCLES = 26'd999999;        //20 ms  (old behaviour: 4999999 = 100 ms)
        localparam [25:0] CHARGE_CYCLES = 26'd999999;        //20 ms  (old behaviour: 4999999 = 100 ms)
        reg [25:0] charge_count;
        reg [25:0] charge_count;
        wire charge_tick = (charge_count == CHARGE_CYCLES);
        wire charge_tick = (charge_count == CHARGE_CYCLES);
        always @(posedge CLOCK_50) begin
        always @(posedge CLOCK_50) begin
                if (!resetn || charge_tick)
                if (!resetn || charge_tick)
                        charge_count <= 26'd0;
                        charge_count <= 26'd0;
                else
                else
                        charge_count <= charge_count + 1'b1;
                        charge_count <= charge_count + 1'b1;
        end
        end
        //=====================================================================
        //=====================================================================
        //  keyboard
        //  keyboard
        //=====================================================================
        //=====================================================================
        ps2 ps2_inst (
        ps2 ps2_inst (
                .clk            (CLOCK_50),
                .clk            (CLOCK_50),
                .rst_n          (resetn),
                .rst_n          (resetn),
                .ps2_clk        (PS2_CLK),
                .ps2_clk        (PS2_CLK),
                .ps2_data       (PS2_DAT),
                .ps2_data       (PS2_DAT),
                .byte_h_digit_h (HEX3),
                .byte_h_digit_h (HEX3),
                .byte_h_digit_l (HEX2),
                .byte_h_digit_l (HEX2),
                .byte_l_digit_h (HEX1),
                .byte_l_digit_h (HEX1),
                .byte_l_digit_l (HEX0)
                .byte_l_digit_l (HEX0)
        );
        );
        wire space_down, space_press, space_release;
        wire space_down, space_press, space_release;
        wire w_down, w_press, w_release;
        wire w_down, w_press, w_release;
        wire s_down, s_press, s_release;
        wire s_down, s_press, s_release;
        key_detect keys (
        key_detect keys (
                .clk            (CLOCK_50),
                .clk            (CLOCK_50),
                .resetn         (resetn),
                .resetn         (resetn),
                .HEX3           (HEX3),
                .HEX3           (HEX3),
                .HEX2           (HEX2),
                .HEX2           (HEX2),
                .HEX1           (HEX1),
                .HEX1           (HEX1),
                .HEX0           (HEX0),
                .HEX0           (HEX0),
                .space_down     (space_down),
                .space_down     (space_down),
                .space_pressed  (space_press),
                .space_pressed  (space_press),
                .space_released (space_release),
                .space_released (space_release),
                .w_down         (w_down),
                .w_down         (w_down),
                .w_pressed      (w_press),
                .w_pressed      (w_press),
                .w_released     (w_release),
                .w_released     (w_release),
                .s_down         (s_down),
                .s_down         (s_down),
                .s_pressed      (s_press),
                .s_pressed      (s_press),
                .s_released     (s_release)
                .s_released     (s_release)
        );
        );
        //=====================================================================
        //=====================================================================
        //  VGA adapter (160 x 120, 9-bit colour)
        //  VGA adapter (160 x 120, 9-bit colour)
        //=====================================================================
        //=====================================================================
        wire [7:0] scr_x;
        wire [7:0] scr_x;
        wire [6:0] scr_y;
        wire [6:0] scr_y;
        wire [8:0] colour;
        wire [8:0] colour;
        wire plot, done;
        wire plot, done;
        wire sprite_done, platform_done;
        reg draw_is_platform;
        vga_adapter VGA(
        vga_adapter VGA(
                .resetn       (resetn),
                .resetn       (resetn),
                .clock        (CLOCK_50),
                .clock        (CLOCK_50),
                .color        (colour),
                .color        (colour),
                .x            (scr_x),
                .x            (scr_x),
                .y            (scr_y),
                .y            (scr_y),
                .write        (plot),
                .write        (plot),
                .VGA_R        (VGA_R),
                .VGA_R        (VGA_R),
                .VGA_G        (VGA_G),
                .VGA_G        (VGA_G),
                .VGA_B        (VGA_B),
                .VGA_B        (VGA_B),
                .VGA_HS       (VGA_HS),
                .VGA_HS       (VGA_HS),
                .VGA_VS       (VGA_VS),
                .VGA_VS       (VGA_VS),
                .VGA_BLANK_N  (VGA_BLANK_N),
                .VGA_BLANK_N  (VGA_BLANK_N),
                .VGA_SYNC_N   (VGA_SYNC_N),
                .VGA_SYNC_N   (VGA_SYNC_N),
                .VGA_CLK      (VGA_CLK)
                .VGA_CLK      (VGA_CLK)
        );
        );
        //=====================================================================
        //=====================================================================
        //  constants
        //  constants
        //=====================================================================
        //=====================================================================
        localparam [8:0] WHITE      = 9'b111_111_111;
        localparam [8:0] WHITE      = 9'b111_111_111;
        localparam [8:0] BLACK      = 9'b000_000_000;
        localparam [8:0] BLACK      = 9'b000_000_000;
        localparam [8:0] PLAT_TOP_0  = 9'b011_100_101;
        localparam [8:0] PLAT_FILL_0 = 9'b010_011_100;
        localparam [8:0] PLAT_TOP_1  = 9'b100_110_100;
        localparam [8:0] PLAT_COLOR = 9'b100_010_000;                //brown
        localparam [8:0] PLAT_FILL_1 = 9'b010_100_010;
        localparam [8:0] PLAT_TOP_2  = 9'b110_011_100;
        localparam [8:0] PLAT_FILL_2 = 9'b111_101_110;
        localparam integer PLATFORM_SLANT_X = 6;
        localparam integer SLANT_X = 6; // horizontal shift from top edge to bottom edge
        localparam [7:0] SPRITE_W = 8'd4;
        localparam [7:0] SPRITE_W = 8'd4;
        localparam [7:0] SPRITE_H = 8'd8;
        localparam [7:0] SPRITE_H = 8'd8;
        localparam integer SPRITE_HALF_W = 2;                        //integers are signed on purpose
        localparam integer SPRITE_HALF_W = 2;                        //integers are signed on purpose
        localparam integer SPRITE_HALF_H = 4;
        localparam integer SPRITE_HALF_H = 4;
        //the sprite's home position (top-left corner): centre column 80, 20 pixels above the bottom of the screen
        //the sprite's home position (top-left corner): centre column 80, 20 pixels above the bottom of the screen
        localparam signed [9:0] HOME_X = 10'sd78;
        localparam signed [9:0] HOME_X = 10'sd78;
        localparam signed [9:0] HOME_Y = 10'sd92;
        localparam signed [9:0] HOME_Y = 10'sd92;
        localparam [2:0] N_PLAT     = 3'd3;                        //platform slots 0..2
        localparam [2:0] N_PLAT     = 3'd3;                        //platform slots 0..2
        localparam [2:0] IDX_SPRITE = 3'd3;                        //draw_idx value meaning "the sprite"
        localparam [2:0] IDX_SPRITE = 3'd3;                        //draw_idx value meaning "the sprite"
        localparam [2:0] IDX_HUD    = 3'd4;                        //draw_idx value meaning the score/combo HUD
        localparam [9:0] MAX_DIST = 10'd100;                        //longest jump in pixels (100 charge ticks = 2 s)
        localparam [9:0] MAX_DIST = 10'd100;                        //longest jump in pixels (100 charge ticks = 2 s)
        localparam [25:0] WAIT_1S = WAIT_1S_COUNT;                //pause after a landing
        localparam [25:0] WAIT_1S     = 26'd49999999;                //pause after a landing
        localparam [25:0] SLIDE_DELAY = SLIDE_DELAY_COUNT;                //10 ms between slide steps (1 pixel per step)
        localparam [25:0] SLIDE_DELAY = 26'd499999;                //10 ms between slide steps (1 pixel per step)
        //=====================================================================
        //=====================================================================
        //  game state
        //  game state
        //=====================================================================
        //=====================================================================
        localparam S_DRAW        = 4'd0,        //draw platforms 0..2 and then the sprite, one rectangle at a time
        localparam S_DRAW        = 4'd0,        //draw platforms 0..2 and then the sprite, one rectangle at a time
                   S_DRAW_WAIT   = 4'd1,
                   S_DRAW_WAIT   = 4'd1,
                   S_IDLE        = 4'd2,        //wait for a jump
                   S_IDLE        = 4'd2,        //wait for a jump
                   S_ERASE       = 4'd3,        //erase the sprite (a jump) or everything (a slide step)
                   S_ERASE       = 4'd3,        //erase the sprite (a jump) or everything (a slide step)
                   S_ERASE_WAIT  = 4'd4,        //after the sprite is erased: landing check, or move on in a slide
                   S_ERASE_WAIT  = 4'd4,        //after the sprite is erased: landing check, or move on in a slide
                   S_CLEAR       = 4'd5,        //white screen after every reset
                   S_CLEAR       = 4'd5,        //white screen after every reset
                   S_GAMEOVER    = 4'd6,        //GameOver module owns the screen until reset
                   S_GAMEOVER    = 4'd6,        //GameOver module owns the screen until reset
                   S_ROTATE_WAIT = 4'd7,        //wait for the discarded platform to be erased
                   S_ROTATE_WAIT = 4'd7,        //wait for the discarded platform to be erased
                   S_PAUSE       = 4'd8,        //1 s after a landing, then a short pause between slide steps
                   S_PAUSE       = 4'd8,        //1 s after a landing, then a short pause between slide steps
                   S_SLIDE       = 4'd9;        //everything erased: move sprite + platforms 1 pixel, then redraw
                   S_SLIDE       = 4'd9;        //everything erased: move sprite + platforms 1 pixel, then redraw
        reg [3:0] state;
        reg [3:0] state;
        //sprite position (top-left corner, signed screen coordinates)
        //sprite position (top-left corner, signed screen coordinates)
        reg signed [9:0] sprite_x;
        reg signed [9:0] sprite_x;
        reg signed [9:0] sprite_y;
        reg signed [9:0] sprite_y;
        //platforms: top-left corner (signed x AND y) and size. width or height 0 = empty slot
        //platforms: top-left corner (signed x AND y) and size. width or height 0 = empty slot
        reg signed [9:0] plat_x [0:2];
        reg signed [9:0] plat_x [0:2];
        reg signed [9:0] plat_y [0:2];
        reg signed [9:0] plat_y [0:2];
        reg        [7:0] plat_w [0:2];
        reg        [7:0] plat_w [0:2];
        reg        [7:0] plat_h [0:2];
        reg        [7:0] plat_h [0:2];
        reg        [8:0] plat_color [0:2];
        reg        [8:0] plat_fill_color [0:2];
        //Shared geometry/color inputs, with a separate start pulse for each drawer.
        //inputs of the rectangle drawer: the FSM loads these, then pulses draw_start
        reg signed [9:0] d_x;
        reg signed [9:0] d_x;
        reg signed [9:0] d_y;
        reg signed [9:0] d_y;
        reg        [7:0] d_w, d_h;
        reg        [7:0] d_w, d_h;
        reg        [8:0] d_color;
        reg        [8:0] d_color;
        reg        [8:0] d_side_color;
        reg              sprite_start;
        reg              draw_start;
        reg              platform_start;
        reg signed [9:0] d_below_x, d_below_y;
        reg        [7:0] d_below_w, d_below_h;
        reg              d_occlude;
        reg        [2:0] draw_idx;                //0..2 = platform slot, 3 = the sprite
        reg        [2:0] draw_idx;                //0..2 = platform slot, 3 = the sprite
        reg        landed;                        //a jump just landed: wait 1 s before sliding back
        reg        landed;                        //a jump just landed: wait 1 s before sliding back
        reg        sliding;                        //sliding back to the home position
        reg        sliding;                        //sliding back to the home position
        reg        rot_erase;                        //a discarded platform is being erased
        reg        rot_erase;                        //a discarded platform is being erased
        reg [25:0] wait_count;
        reg [25:0] wait_count;
        wire at_home = (sprite_x == HOME_X) && (sprite_y == HOME_Y);
        wire at_home = (sprite_x == HOME_X) && (sprite_y == HOME_Y);
        //Score is capped at 999 for the on-screen three-digit display.
        //score (two BCD digits, shown on HEX5/HEX4 by GameOver)
        reg [9:0] score_value;
        reg [3:0] score_tens, score_ones;
        reg [10:0] combo_multiplier;
        wire [3:0] score_tens = (score_value / 10'd10) % 10'd10;
        wire [3:0] score_ones = score_value % 10'd10;
        //=====================================================================
        //=====================================================================
        //  distance (hold space) and angle (W / S)
        //  distance (hold space) and angle (W / S)
        //=====================================================================
        //=====================================================================
        reg [9:0] hold_count;
        reg [9:0] hold_count;
        reg [9:0] move_dist;
        reg [9:0] move_dist;
        reg       move_req;
        reg       move_req;
        localparam [9:0] MAX_ANGLE = 180;
        localparam [9:0] MAX_ANGLE = 180;
        localparam [9:0] MIN_ANGLE = 0;
        localparam [9:0] MIN_ANGLE = 0;
        reg [9:0] angle = 90;
        reg [9:0] angle = 90;
        reg [9:0] move_angle;
        reg [9:0] move_angle;
        wire angle_up   = w_press || (w_down && tick);
        wire angle_up   = w_press || (w_down && tick);
        wire angle_down = s_press || (s_down && tick);
        wire angle_down = s_press || (s_down && tick);
        always @(posedge CLOCK_50) begin
        always @(posedge CLOCK_50) begin
                if (!resetn) begin
                if (!resetn) begin
                        angle <= 10'd90;
                        angle <= 10'd90;
                end else if ((state == S_IDLE) && !space_down && !space_release && !move_req) begin
                end else if ((state == S_IDLE) && !space_down && !space_release && !move_req) begin
                        if (angle_up && !angle_down) begin
                        if (angle_up && !angle_down) begin
                                if (angle < MAX_ANGLE) begin
                                if (angle < MAX_ANGLE) begin
                                        angle <= (angle + 3'd7 > MAX_ANGLE) ? MAX_ANGLE : angle + 3'd7;        //clamp at 180
                                        angle <= (angle + 3'd7 > MAX_ANGLE) ? MAX_ANGLE : angle + 3'd7;        //clamp at 180
                                end
                                end
                        end else if (angle_down && !angle_up) begin
                        end else if (angle_down && !angle_up) begin
                                if (angle > MIN_ANGLE) begin
                                if (angle > MIN_ANGLE) begin
                                        angle <= (angle < 3'd7) ? MIN_ANGLE : angle - 3'd7;                //clamp at 0
                                        angle <= (angle < 3'd7) ? MIN_ANGLE : angle - 3'd7;                //clamp at 0
                                end
                                end
                        end
                        end
                end
                end
        end
        end
        wire [9:0] jump_dx;
        wire [9:0] jump_dx;
        wire [9:0] jump_dy;
        wire [9:0] jump_dy;
        wire       jump_side;                //1 = left
        wire       jump_side;                //1 = left
        jump_calc calc(
        jump_calc calc(
                .clk     (CLOCK_50),
                .clk     (CLOCK_50),
                .angle   (move_angle),
                .angle   (move_angle),
                .dist    (move_dist),
                .dist    (move_dist),
                .dx_mag  (jump_dx),
                .dx_mag  (jump_dx),
                .dx_side (jump_side),
                .dx_side (jump_side),
                .dy_mag  (jump_dy)
                .dy_mag  (jump_dy)
        );
        );
        always @(posedge CLOCK_50) begin
        always @(posedge CLOCK_50) begin
                move_req <= 1'b0;
                move_req <= 1'b0;
                if (!resetn) begin
                if (!resetn) begin
                        hold_count <= 10'd0;
                        hold_count <= 10'd0;
                        move_dist  <= 10'd0;
                        move_dist  <= 10'd0;
                        move_angle <= 10'd90;
                        move_angle <= 10'd90;
                end else if (space_press) begin
                end else if (space_press) begin
                        hold_count <= 10'd1;
                        hold_count <= 10'd1;
                end else if (space_down) begin
                end else if (space_down) begin
                        if (charge_tick && (hold_count < MAX_DIST))
                        if (charge_tick && (hold_count < MAX_DIST))
                                hold_count <= hold_count + 1'b1;
                                hold_count <= hold_count + 1'b1;
                end else if (space_release) begin
                end else if (space_release) begin
                        move_dist  <= hold_count;
                        move_dist  <= hold_count;
                        move_angle <= angle;
                        move_angle <= angle;
                        move_req   <= (hold_count != 10'd0);
                        move_req   <= (hold_count != 10'd0);
                        hold_count <= 10'd0;
                        hold_count <= 10'd0;
                end
                end
        end
        end
        //=====================================================================
        //=====================================================================
        //  Landing check: the sprite's bottom-center point must be on a platform's
        //  landing check (bird's-eye view): the sprite's CENTRE x and 'foot' (lowest y) must end up inside the platform in x AND y
        //  Everything is signed. (When platforms become parallelograms, this is the only block that changes:
        //  slanted top face. This allows the sprite's upper part to peek above it.
        //  subtract slant * (y - top) from sprite_cx before the x test.)
        //=====================================================================
        //=====================================================================
        wire signed [11:0] jdx = $signed({2'b00, jump_dx});
        wire signed [11:0] jdx = $signed({2'b00, jump_dx});
        wire signed [11:0] jdy = $signed({2'b00, jump_dy});
        wire signed [11:0] jdy = $signed({2'b00, jump_dy});
        //where the sprite's top-left corner lands (jump_dy is "up", so y gets smaller)
        //where the sprite's top-left corner lands (jump_dy is "up", so y gets smaller)
        wire signed [11:0] landing_x = jump_side ? (sprite_x - jdx) : (sprite_x + jdx);
        wire signed [11:0] landing_x = jump_side ? (sprite_x - jdx) : (sprite_x + jdx);
        wire signed [11:0] landing_y = sprite_y - jdy;
        wire signed [11:0] landing_y = sprite_y - jdy;
        
        wire signed [11:0] foot_x = landing_x + SPRITE_HALF_W;
        wire signed [11:0] sprite_cx = landing_x + SPRITE_HALF_W;
        wire signed [11:0] foot_y = landing_y + SPRITE_H - 1;
        wire signed [11:0] sprite_cy = landing_y + SPRITE_H;
        //slot 1: the platform the sprite is on     rectangle = [left, right) x [top, bottom)
        //slot 1: the platform the sprite is on     rectangle = [left, right) x [top, bottom)
        wire signed [11:0] p1_l = plat_x[1];
        wire signed [11:0] p1_l = plat_x[1];
        wire signed [11:0] p1_t = plat_y[1];
        wire signed [11:0] p1_t = plat_y[1];
        wire signed [11:0] p1_r = p1_l + $signed({4'b0000, plat_w[1]});
        wire signed [11:0] p1_b = p1_t + $signed({4'b0000, plat_h[1]});
        wire signed [11:0] p1_b = p1_t + $signed({4'b0000, plat_h[1]});
        wire [7:0] p1_row = foot_y - p1_t;
        wire signed [11:0] p1_shift = (plat_h[1] != 0) ? ((p1_row * PLATFORM_SLANT_X) / plat_h[1]) : 12'sd0;
        wire signed [11:0] p1_foot_l = p1_l + p1_shift;
        wire signed [11:0] p1_foot_r = p1_foot_l + $signed({4'b0000, plat_w[1]});
        //slot 2: the target
        //slot 2: the target
        wire signed [11:0] p2_l = plat_x[2];
        wire signed [11:0] p2_l = plat_x[2];
        wire signed [11:0] p2_t = plat_y[2];
        wire signed [11:0] p2_t = plat_y[2];
        wire signed [11:0] p2_r = p2_l + $signed({4'b0000, plat_w[2]});
        wire signed [11:0] p2_b = p2_t + $signed({4'b0000, plat_h[2]});
        wire signed [11:0] p2_b = p2_t + $signed({4'b0000, plat_h[2]});
        wire [7:0] p2_row = foot_y - p2_t;
        wire signed [11:0] p2_shift = (plat_h[2] != 0) ? ((p2_row * PLATFORM_SLANT_X) / plat_h[2]) : 12'sd0;
        wire signed [11:0] p2_foot_l = p2_l + p2_shift;
        wire signed [11:0] p2_foot_r = p2_foot_l + $signed({4'b0000, plat_w[2]});
        wire hit1 = (plat_w[1] != 8'd0) && (plat_h[1] != 8'd0)
        wire hit1 = (plat_w[1] != 8'd0) && (plat_h[1] != 8'd0)
                 && (sprite_cx >= p1_l) && (sprite_cx < p1_r)
                 && (foot_y >= p1_t) && (foot_y < p1_b)
                 && (sprite_cy >= p1_t) && (sprite_cy < p1_b);
                 && (foot_x >= p1_foot_l) && (foot_x < p1_foot_r);
        wire hit2 = (plat_w[2] != 8'd0) && (plat_h[2] != 8'd0)
        wire hit2 = (plat_w[2] != 8'd0) && (plat_h[2] != 8'd0)
                 && (sprite_cx >= p2_l) && (sprite_cx < p2_r)
                 && (foot_y >= p2_t) && (foot_y < p2_b)
                 && (sprite_cy >= p2_t) && (sprite_cy < p2_b);
                 && (foot_x >= p2_foot_l) && (foot_x < p2_foot_r);
        wire signed [11:0] p2_mid_x = p2_l + $signed({4'b0000, plat_w[2] / 2}) + (PLATFORM_SLANT_X / 2);
        wire signed [11:0] p2_mid_y = p2_t + $signed({4'b0000, plat_h[2] / 2});
        wire center2 = (foot_x >= p2_mid_x - 12'sd3) && (foot_x <= p2_mid_x + 12'sd3)
                     && (foot_y >= p2_mid_y - 12'sd3) && (foot_y <= p2_mid_y + 12'sd3);
        //the landing is decided in S_ERASE_WAIT (not while sliding: jump_dx / jump_dy are stale then)
        //the landing is decided in S_ERASE_WAIT (not while sliding: jump_dx / jump_dy are stale then)
        wire landing_now = (state == S_ERASE_WAIT) && done && (draw_idx == IDX_SPRITE) && !sliding;
        wire landing_now = (state == S_ERASE_WAIT) && done && (draw_idx == IDX_SPRITE) && !sliding;
        wire score_inc   = landing_now && hit2;
        wire score_inc   = landing_now && hit2;
        wire [10:0] award_points = !center2 ? 11'd1
                                : (combo_multiplier == 11'd0) ? 11'd2
                                : (combo_multiplier >= 11'd512) ? 11'd512
                                : (combo_multiplier << 1);
        wire [11:0] score_sum = {2'b00, score_value} + {1'b0, award_points};
        //=====================================================================
        //=====================================================================
        //  new platform (random)
        //  new platform (random)
        //  Made relative to the platform just landed on (old slot 2), at its current position. The whole scene
        //  Made relative to the platform just landed on (old slot 2), at its current position. The whole scene
        //  slides together afterwards, so the new platform usually starts above the top of the screen and slides in.
        //  slides together afterwards, so the new platform usually starts above the top of the screen and slides in.
        //=====================================================================
        //=====================================================================
        wire [15:0] rnd;
        wire [15:0] rnd;
        lfsr_fib_16 rng (.reset(!resetn), .clk(CLOCK_50), .seed(rnd));
        lfsr_fib_16 rng (.reset(!resetn), .clk(CLOCK_50), .seed(rnd));
        // field        bits          range
        // field        bits          range
        // side         rnd[0]        1 = left of the landed platform, 0 = right
        // side         rnd[0]        1 = left of the landed platform, 0 = right
        // width        rnd[3:1]      24..31
        // width        rnd[3:1]      24..31
        // height       rnd[6:4]      24..31
        // height       rnd[6:4]      24..31
        // x offset     rnd[10:7]     16..31   (between the two platform centres)
        // x offset     rnd[10:7]     16..31   (between the two platform centres)
        // y gap        rnd[14:11]    16..31   (between the landed platform's top edge and the new platform's bottom edge)
        // y gap        rnd[14:11]    16..31   (between the landed platform's top edge and the new platform's bottom edge)
        wire [7:0] sp_w    = 8'd24 + {5'b00000, rnd[3:1]};
        wire [7:0] sp_w    = 8'd24 + {5'b00000, rnd[3:1]};
        wire [7:0] sp_h    = 8'd24 + {5'b00000, rnd[6:4]};
        wire [7:0] sp_h    = 8'd24 + {5'b00000, rnd[6:4]};
        wire [7:0] sp_off  = 8'd16 + {4'b0000, rnd[10:7]};
        wire [7:0] sp_off  = 8'd16 + {4'b0000, rnd[10:7]};
        wire [7:0] sp_gap  = 8'd16 + {4'b0000, rnd[14:11]};
        wire [7:0] sp_gap  = 8'd16 + {4'b0000, rnd[14:11]};
        wire       sp_left = rnd[0];
        wire       sp_left = rnd[0];
        wire [8:0] sp_color = (rnd[15:14] == 2'b00) ? PLAT_TOP_0
                            : (rnd[15:14] == 2'b01) ? PLAT_TOP_1 : PLAT_TOP_2;
        wire [8:0] sp_fill_color = (rnd[15:14] == 2'b00) ? PLAT_FILL_0
                                 : (rnd[15:14] == 2'b01) ? PLAT_FILL_1 : PLAT_FILL_2;
        wire signed [9:0] base_x = plat_x[2];
        wire signed [9:0] base_x = plat_x[2];
        wire signed [9:0] base_y = plat_y[2];
        wire signed [9:0] base_y = plat_y[2];
        wire        [7:0] base_w = plat_w[2];
        wire        [7:0] base_w = plat_w[2];
        wire signed [9:0] base_cx = base_x + $signed({3'b000, base_w[7:1]});
        wire signed [9:0] base_cx = base_x + $signed({3'b000, base_w[7:1]});
        wire signed [9:0] sp_cx   = sp_left ? (base_cx - $signed({2'b00, sp_off}))
        wire signed [9:0] sp_cx   = sp_left ? (base_cx - $signed({2'b00, sp_off}))
                                            : (base_cx + $signed({2'b00, sp_off}));
                                            : (base_cx + $signed({2'b00, sp_off}));
        wire signed [9:0] sp_x    = sp_cx - $signed({3'b000, sp_w[7:1]});
        wire signed [9:0] sp_x    = sp_cx - $signed({3'b000, sp_w[7:1]});
        wire signed [9:0] sp_y    = base_y - $signed({2'b00, sp_gap}) - $signed({2'b00, sp_h});
        wire signed [9:0] sp_y    = base_y - $signed({2'b00, sp_gap}) - $signed({2'b00, sp_h});
        //=====================================================================
        //=====================================================================
        //  slide step: 1 pixel per axis towards home (all objects move together)
        //  slide step: 1 pixel per axis towards home (all objects move together)
        //=====================================================================
        //=====================================================================
        wire signed [1:0] step_x = (sprite_x < HOME_X) ? 2'sd1 : ((sprite_x > HOME_X) ? -2'sd1 : 2'sd0);
        wire signed [1:0] step_x = (sprite_x < HOME_X) ? 2'sd1 : ((sprite_x > HOME_X) ? -2'sd1 : 2'sd0);
        wire signed [1:0] step_y = (sprite_y < HOME_Y) ? 2'sd1 : ((sprite_y > HOME_Y) ? -2'sd1 : 2'sd0);
        wire signed [1:0] step_y = (sprite_y < HOME_Y) ? 2'sd1 : ((sprite_y > HOME_Y) ? -2'sd1 : 2'sd0);
        //=====================================================================
        //=====================================================================
        //  white clear (after reset)
        //  white clear (after reset)
        //=====================================================================
        //=====================================================================
        reg [7:0] clr_x;
        reg [7:0] clr_x;
        reg [6:0] clr_y;
        reg [6:0] clr_y;
        wire clr_done = (clr_x == 8'd159) && (clr_y == 7'd119);
        wire clr_done = (clr_x == 8'd159) && (clr_y == 7'd119);
        wire go_active  = (state == S_GAMEOVER);
        wire go_active  = (state == S_GAMEOVER);
        wire clr_active = (state == S_CLEAR);
        wire clr_active = (state == S_CLEAR);
        always @(posedge CLOCK_50) begin
        always @(posedge CLOCK_50) begin
                if (!resetn || !clr_active) begin
                if (!resetn || !clr_active) begin
                        clr_x <= 8'd0;
                        clr_x <= 8'd0;
                        clr_y <= 7'd0;
                        clr_y <= 7'd0;
                end else if (!clr_done) begin
                end else if (!clr_done) begin
                        if (clr_x == 8'd159) begin
                        if (clr_x == 8'd159) begin
                                clr_x <= 8'd0;
                                clr_x <= 8'd0;
                                clr_y <= clr_y + 1'b1;
                                clr_y <= clr_y + 1'b1;
                        end else
                        end else
                                clr_x <= clr_x + 1'b1;
                                clr_x <= clr_x + 1'b1;
                end
                end
        end
        end
        //=====================================================================
        //=====================================================================
        //  rectangle drawer + game over screen + VGA write-port mux
        //  rectangle drawer + game over screen + VGA write-port mux
        //=====================================================================
        //=====================================================================
        wire [7:0] spr_x;
        wire [7:0] spr_x;
        wire [6:0] spr_y;
        wire [6:0] spr_y;
        wire [8:0] spr_color;
        wire [8:0] spr_color;
        wire       spr_plot;
        wire       spr_plot;
        wire [7:0] plat_draw_x;
        wire [6:0] plat_draw_y;
        wire [8:0] plat_draw_color;
        wire       plat_draw_plot;
        wire [7:0] hud_x;
        wire [6:0] hud_y;
        wire [8:0] hud_color;
        wire       hud_plot, hud_done;
        reg        hud_start;
        reg        draw_is_hud;
        draw_sprite sprite_inst (
        draw_sprite sprite_inst (
                .clk          (CLOCK_50),
                .clk          (CLOCK_50),
                .resetn       (resetn),
                .resetn       (resetn),
                .start        (sprite_start),
                .start        (draw_start),
                .px           (d_x),
                .px           (d_x),
                .py           (d_y),
                .py           (d_y),
                .w            (d_w),
                .w            (d_w),
                .h            (d_h),
                .h            (d_h),
                .sprite_color (d_color),
                .sprite_color (d_color),
                .x            (spr_x),
                .x            (spr_x),
                .y            (spr_y),
                .y            (spr_y),
                .color        (spr_color),
                .color        (spr_color),
                .plot         (spr_plot),
                .plot         (spr_plot),
                .done         (sprite_done)
                .done         (done)
        );
        );
        draw_platform #(.SLANT_X(PLATFORM_SLANT_X)) platform_inst (
                .clk       (CLOCK_50),
                .resetn    (resetn),
                .start     (platform_start),
                .px        (d_x),
                .py        (d_y),
                .w         (d_w),
                .h         (d_h),
                .top_color (d_color),
                .side_color(d_side_color),
                .occlude   (d_occlude),
                .below_px  (d_below_x),
                .below_py  (d_below_y),
                .below_w   (d_below_w),
                .below_h   (d_below_h),
                .x         (plat_draw_x),
                .y         (plat_draw_y),
                .color     (plat_draw_color),
                .plot      (plat_draw_plot),
                .done      (platform_done)
        );
        draw_hud hud_inst (
                .clk        (CLOCK_50),
                .resetn     (resetn),
                .start      (hud_start),
                .score      (score_value),
                .multiplier (combo_multiplier),
                .x          (hud_x),
                .y          (hud_y),
                .color      (hud_color),
                .plot       (hud_plot),
                .done       (hud_done)
        );
        assign done = draw_is_hud ? hud_done : draw_is_platform ? platform_done : sprite_done;
        wire [7:0] go_x;
        wire [7:0] go_x;
        wire [6:0] go_y;
        wire [6:0] go_y;
        wire [8:0] go_color;
        wire [8:0] go_color;
        wire       go_plot;
        wire       go_plot;
        GameOver overScreen (
        GameOver overScreen (
                .clk        (CLOCK_50),
                .clk        (CLOCK_50),
                .resetn     (resetn),
                .resetn     (resetn),
                .start      (go_active),
                .start      (go_active),
                .score_tens (score_tens),
                .score_tens (score_tens),
                .score_ones (score_ones),
                .score_ones (score_ones),
                .x          (go_x),
                .x          (go_x),
                .y          (go_y),
                .y          (go_y),
                .color      (go_color),
                .color      (go_color),
                .plot       (go_plot),
                .plot       (go_plot),
                .hex_tens   (HEX5),
                .hex_tens   (HEX5),
                .hex_ones   (HEX4)
                .hex_ones   (HEX4)
        );
        );
        //GameOver > clear > rectangle drawer
        //GameOver > clear > rectangle drawer
        assign scr_x  = go_active ? go_x     : clr_active ? clr_x : draw_is_hud ? hud_x : draw_is_platform ? plat_draw_x : spr_x;
        assign scr_x  = go_active ? go_x     : clr_active ? clr_x : spr_x;
        assign scr_y  = go_active ? go_y     : clr_active ? clr_y : draw_is_hud ? hud_y : draw_is_platform ? plat_draw_y : spr_y;
        assign scr_y  = go_active ? go_y     : clr_active ? clr_y : spr_y;
        assign colour = go_active ? go_color : clr_active ? WHITE : draw_is_hud ? hud_color : draw_is_platform ? plat_draw_color : spr_color;
        assign colour = go_active ? go_color : clr_active ? WHITE : spr_color;
        assign plot   = go_active ? go_plot  : clr_active ? 1'b1  : draw_is_hud ? hud_plot : draw_is_platform ? plat_draw_plot : spr_plot;
        assign plot   = go_active ? go_plot  : clr_active ? 1'b1  : spr_plot;
        //=====================================================================
        //=====================================================================
        //  main FSM
        //  main FSM
        //=====================================================================
        //=====================================================================
        always @(posedge CLOCK_50) begin
        always @(posedge CLOCK_50) begin
                if (!resetn) begin
                if (!resetn) begin
                        sprite_x   <= HOME_X;
                        sprite_x   <= HOME_X;
                        sprite_y   <= HOME_Y;
                        sprite_y   <= HOME_Y;
                        d_x        <= 10'sd0;
                        d_x        <= 10'sd0;
                        d_y        <= 10'sd0;
                        d_y        <= 10'sd0;
                        d_w        <= 8'd0;
                        d_w        <= 8'd0;
                        d_h        <= 8'd0;
                        d_h        <= 8'd0;
                        d_color    <= BLACK;
                        d_color    <= BLACK;
                        d_side_color <= BLACK;
                        sprite_start <= 1'b0;
                        platform_start <= 1'b0;
                        draw_is_platform <= 1'b0;
                        draw_is_hud <= 1'b0;
                        hud_start <= 1'b0;
                        draw_start <= 1'b0;
                        d_below_x <= 10'sd0; d_below_y <= 10'sd0;
                        d_below_w <= 8'd0; d_below_h <= 8'd0; d_occlude <= 1'b0;
                        draw_idx   <= 3'd0;
                        draw_idx   <= 3'd0;
                        landed     <= 1'b0;
                        landed     <= 1'b0;
                        sliding    <= 1'b0;
                        sliding    <= 1'b0;
                        rot_erase  <= 1'b0;
                        rot_erase  <= 1'b0;
                        wait_count <= 26'd0;
                        wait_count <= 26'd0;
                        //slot 0: nothing behind the sprite yet
                        //slot 0: nothing behind the sprite yet
                        plat_x[0] <= 10'sd0;   plat_y[0] <= 10'sd0;   plat_w[0] <= 8'd0;   plat_h[0] <= 8'd0; plat_color[0] <= PLAT_TOP_2; plat_fill_color[0] <= PLAT_FILL_2;
                        plat_x[0] <= 10'sd0;   plat_y[0] <= 10'sd0;   plat_w[0] <= 8'd0;   plat_h[0] <= 8'd0;
                        //slot 1: 32 x 32 block under the sprite (x 64..95, y 84..115; the sprite is at x 78..81, y 92..99)
                        //slot 1: 32 x 32 block under the sprite (x 64..95, y 84..115; the sprite is at x 78..81, y 92..99)
                        plat_x[1] <= 10'sd64;  plat_y[1] <= 10'sd84;  plat_w[1] <= 8'd32;  plat_h[1] <= 8'd32; plat_color[1] <= PLAT_TOP_0; plat_fill_color[1] <= PLAT_FILL_0;
                        plat_x[1] <= 10'sd64;  plat_y[1] <= 10'sd84;  plat_w[1] <= 8'd32;  plat_h[1] <= 8'd32;
                        //slot 2: first target, 28 x 28 (x 100..127, y 30..57)
                        //slot 2: first target, 28 x 28 (x 100..127, y 30..57)
                        plat_x[2] <= 10'sd100; plat_y[2] <= 10'sd30;  plat_w[2] <= 8'd28;  plat_h[2] <= 8'd28; plat_color[2] <= PLAT_TOP_1; plat_fill_color[2] <= PLAT_FILL_1;
                        plat_x[2] <= 10'sd100; plat_y[2] <= 10'sd30;  plat_w[2] <= 8'd28;  plat_h[2] <= 8'd28;
                        state <= S_CLEAR;
                        state <= S_CLEAR;
                end else begin
                end else begin
                        sprite_start <= 1'b0;
                        platform_start <= 1'b0;
                        hud_start <= 1'b0;
                        draw_start <= 1'b0;
                        case (state)
                        case (state)
                                //---------------------------------------------------------------
                                //---------------------------------------------------------------
                                S_CLEAR:
                                S_CLEAR:
                                        if (clr_done) begin
                                        if (clr_done) begin
                                                draw_idx <= 3'd0;
                                                draw_idx <= 3'd0;
                                                state <= S_DRAW;
                                                state <= S_DRAW;
                                        end
                                        end
                                //---------------------------------------------------------------
                                //---------------------------------------------------------------
                                //draw platform draw_idx (skipping empty slots), or the sprite when draw_idx == 3
                                //draw platform draw_idx (skipping empty slots), or the sprite when draw_idx == 3
                                S_DRAW: begin
                                S_DRAW: begin
                                        if (draw_idx < N_PLAT) begin
                                        if (draw_idx < N_PLAT) begin
                                                if (plat_w[draw_idx] == 8'd0 || plat_h[draw_idx] == 8'd0)
                                                if (plat_w[draw_idx] == 8'd0 || plat_h[draw_idx] == 8'd0)
                                                        draw_idx <= draw_idx + 1'b1;
                                                        draw_idx <= draw_idx + 1'b1;
                                                else begin
                                                else begin
                                                        d_x <= plat_x[draw_idx];
                                                        d_x <= plat_x[draw_idx];
                                                        d_y <= plat_y[draw_idx];
                                                        d_y <= plat_y[draw_idx];
                                                        d_w <= plat_w[draw_idx];
                                                        d_w <= plat_w[draw_idx];
                                                        d_h <= plat_h[draw_idx];
                                                        d_h <= plat_h[draw_idx];
                                                        d_color <= plat_color[draw_idx];
                                                        d_color <= PLAT_COLOR;
                                                        d_side_color <= plat_fill_color[draw_idx];
                                                        d_below_x <= (draw_idx == 3'd2) ? plat_x[1] : plat_x[0];
                                                        d_below_y <= (draw_idx == 3'd2) ? plat_y[1] : plat_y[0];
                                                        d_below_w <= (draw_idx == 3'd2) ? plat_w[1] : plat_w[0];
                                                        d_below_h <= (draw_idx == 3'd2) ? plat_h[1] : plat_h[0];
                                                        d_occlude <= (draw_idx != 3'd0);
                                                        draw_is_platform <= 1'b1;
                                                        draw_start <= 1'b1;
                                                        draw_is_hud <= 1'b0;
                                                        platform_start <= 1'b1;
                                                        state <= S_DRAW_WAIT;
                                                        state <= S_DRAW_WAIT;
                                                end
                                                end
                                        end else if (draw_idx == IDX_SPRITE) begin
                                        end else begin
                                                d_x <= sprite_x;
                                                d_x <= sprite_x;
                                                d_y <= sprite_y;
                                                d_y <= sprite_y;
                                                d_w <= SPRITE_W;
                                                d_w <= SPRITE_W;
                                                d_h <= SPRITE_H;
                                                d_h <= SPRITE_H;
                                                d_color <= BLACK;
                                                d_color <= BLACK;
                                                d_side_color <= BLACK;
                                                draw_is_platform <= 1'b0;
                                                draw_is_hud <= 1'b0;
                                                sprite_start <= 1'b1;
                                                state <= S_DRAW_WAIT;
                                        end else begin
                                                draw_is_platform <= 1'b0;
                                                draw_is_hud <= 1'b1;
                                                hud_start <= 1'b1;
                                                draw_start <= 1'b1;
                                                state <= S_DRAW_WAIT;
                                                state <= S_DRAW_WAIT;
                                        end
                                        end
                                end
                                end
                                S_DRAW_WAIT:
                                S_DRAW_WAIT:
                                        if (done) begin
                                        if (done) begin
                                                if (draw_idx == IDX_HUD) begin
                                                if (draw_idx == IDX_SPRITE) begin                        //the sprite is always drawn last
                                                        wait_count <= 26'd0;
                                                        wait_count <= 26'd0;
                                                        state <= (landed || sliding) ? S_PAUSE : S_IDLE;
                                                        state <= (landed || sliding) ? S_PAUSE : S_IDLE;
                                                end else if (draw_idx == IDX_SPRITE) begin
                                                        draw_idx <= IDX_HUD;
                                                        state <= S_DRAW;
                                                end else begin
                                                end else begin
                                                        draw_idx <= draw_idx + 1'b1;
                                                        draw_idx <= draw_idx + 1'b1;
                                                        state <= S_DRAW;
                                                        state <= S_DRAW;
                                                end
                                                end
                                        end
                                        end
                                //---------------------------------------------------------------
                                //---------------------------------------------------------------
                                //1 s after a landing, then a short pause between slide steps
                                //1 s after a landing, then a short pause between slide steps
                                S_PAUSE: begin
                                S_PAUSE: begin
                                        if (wait_count < (sliding ? SLIDE_DELAY : WAIT_1S)) begin
                                        if (wait_count < (sliding ? SLIDE_DELAY : WAIT_1S)) begin
                                                wait_count <= wait_count + 1'b1;
                                                wait_count <= wait_count + 1'b1;
                                        end else begin
                                        end else begin
                                                landed <= 1'b0;
                                                landed <= 1'b0;
                                                if (at_home) begin
                                                if (at_home) begin
                                                        sliding <= 1'b0;
                                                        sliding <= 1'b0;
                                                        state <= S_IDLE;
                                                        state <= S_IDLE;
                                                end else begin
                                                end else begin
                                                        sliding <= 1'b1;
                                                        sliding <= 1'b1;
                                                        draw_idx <= 3'd0;                                //erase everything, then move it
                                                        draw_idx <= 3'd0;                                //erase everything, then move it
                                                        state <= S_ERASE;
                                                        state <= S_ERASE;
                                                end
                                                end
                                        end
                                        end
                                end
                                end
                                //---------------------------------------------------------------
                                //---------------------------------------------------------------
                                S_IDLE:
                                S_IDLE:
                                        if (move_req) begin
                                        if (move_req) begin
                                                draw_idx <= IDX_SPRITE;                                                //a jump only erases the sprite
                                                draw_idx <= IDX_SPRITE;                                                //a jump only erases the sprite
                                                state <= S_ERASE;
                                                state <= S_ERASE;
                                        end
                                        end
                                //erase platform draw_idx (a slide step) or the sprite (draw_idx == 3), in white
                                //erase platform draw_idx (a slide step) or the sprite (draw_idx == 3), in white
                                S_ERASE: begin
                                S_ERASE: begin
                                        if (draw_idx < N_PLAT) begin
                                        if (draw_idx < N_PLAT) begin
                                                if (plat_w[draw_idx] == 8'd0 || plat_h[draw_idx] == 8'd0)
                                                if (plat_w[draw_idx] == 8'd0 || plat_h[draw_idx] == 8'd0)
                                                        draw_idx <= draw_idx + 1'b1;
                                                        draw_idx <= draw_idx + 1'b1;
                                                else begin
                                                else begin
                                                        d_x <= plat_x[draw_idx];
                                                        d_x <= plat_x[draw_idx];
                                                        d_y <= plat_y[draw_idx];
                                                        d_y <= plat_y[draw_idx];
                                                        d_w <= plat_w[draw_idx];
                                                        d_w <= plat_w[draw_idx];
                                                        d_h <= plat_h[draw_idx];
                                                        d_h <= plat_h[draw_idx];
                                                        d_color <= WHITE;
                                                        d_color <= WHITE;
                                                        d_side_color <= WHITE;
                                                        d_below_x <= (draw_idx == 3'd2) ? plat_x[1] : plat_x[0];
                                                        d_below_y <= (draw_idx == 3'd2) ? plat_y[1] : plat_y[0];
                                                        d_below_w <= (draw_idx == 3'd2) ? plat_w[1] : plat_w[0];
                                                        d_below_h <= (draw_idx == 3'd2) ? plat_h[1] : plat_h[0];
                                                        d_occlude <= (draw_idx != 3'd0);
                                                        draw_is_platform <= 1'b1;
                                                        draw_start <= 1'b1;
                                                        draw_is_hud <= 1'b0;
                                                        platform_start <= 1'b1;
                                                        state <= S_ERASE_WAIT;
                                                        state <= S_ERASE_WAIT;
                                                end
                                                end
                                        end else begin
                                        end else begin
                                                d_x <= sprite_x;
                                                d_x <= sprite_x;
                                                d_y <= sprite_y;
                                                d_y <= sprite_y;
                                                d_w <= SPRITE_W;
                                                d_w <= SPRITE_W;
                                                d_h <= SPRITE_H;
                                                d_h <= SPRITE_H;
                                                d_color <= WHITE;
                                                d_color <= WHITE;
                                                d_side_color <= WHITE;
                                                draw_is_platform <= 1'b0;
                                                draw_is_hud <= 1'b0;
                                                sprite_start <= 1'b1;
                                                draw_start <= 1'b1;
                                                state <= S_ERASE_WAIT;
                                                state <= S_ERASE_WAIT;
                                        end
                                        end
                                end
                                end
                                S_ERASE_WAIT:
                                S_ERASE_WAIT:
                                        if (done) begin
                                        if (done) begin
                                                if (draw_idx != IDX_SPRITE) begin                        //slide step: erase the next rectangle
                                                if (draw_idx != IDX_SPRITE) begin                        //slide step: erase the next rectangle
                                                        draw_idx <= draw_idx + 1'b1;
                                                        draw_idx <= draw_idx + 1'b1;
                                                        state <= S_ERASE;
                                                        state <= S_ERASE;
                                                end else if (sliding) begin                                //slide step: everything erased
                                                end else if (sliding) begin                                //slide step: everything erased
                                                        state <= S_SLIDE;
                                                        state <= S_SLIDE;
                                                end else if (hit2) begin                                //jump landed on the NEXT platform
                                                end else if (hit2) begin                                //jump landed on the NEXT platform
                                                        sprite_x <= landing_x[9:0];
                                                        sprite_x <= landing_x[9:0];
                                                        sprite_y <= landing_y[9:0];
                                                        sprite_y <= landing_y[9:0];
                                                        landed <= 1'b1;
                                                        landed <= 1'b1;
                                                        //erase the platform that is about to be discarded (slot 0), if there is one
                                                        //erase the platform that is about to be discarded (slot 0), if there is one
                                                        if (plat_w[0] != 8'd0 && plat_h[0] != 8'd0) begin
                                                        if (plat_w[0] != 8'd0 && plat_h[0] != 8'd0) begin
                                                                d_x <= plat_x[0];
                                                                d_x <= plat_x[0];
                                                                d_y <= plat_y[0];
                                                                d_y <= plat_y[0];
                                                                d_w <= plat_w[0];
                                                                d_w <= plat_w[0];
                                                                d_h <= plat_h[0];
                                                                d_h <= plat_h[0];
                                                                d_color <= WHITE;
                                                                d_color <= WHITE;
                                                                d_side_color <= WHITE;
                                                                d_occlude <= 1'b0;
                                                                draw_is_platform <= 1'b1;
                                                                draw_start <= 1'b1;
                                                                draw_is_hud <= 1'b0;
                                                                platform_start <= 1'b1;
                                                                rot_erase <= 1'b1;
                                                                rot_erase <= 1'b1;
                                                        end else
                                                        end else
                                                                rot_erase <= 1'b0;
                                                                rot_erase <= 1'b0;
                                                        //rotate: 0 <= 1, 1 <= 2, and a new random platform goes into slot 2
                                                        //rotate: 0 <= 1, 1 <= 2, and a new random platform goes into slot 2
                                                        plat_x[0] <= plat_x[1];  plat_y[0] <= plat_y[1];  plat_w[0] <= plat_w[1];  plat_h[0] <= plat_h[1]; plat_color[0] <= plat_color[1]; plat_fill_color[0] <= plat_fill_color[1];
                                                        plat_x[0] <= plat_x[1];  plat_y[0] <= plat_y[1];  plat_w[0] <= plat_w[1];  plat_h[0] <= plat_h[1];
                                                        plat_x[1] <= plat_x[2];  plat_y[1] <= plat_y[2];  plat_w[1] <= plat_w[2];  plat_h[1] <= plat_h[2]; plat_color[1] <= plat_color[2]; plat_fill_color[1] <= plat_fill_color[2];
                                                        plat_x[1] <= plat_x[2];  plat_y[1] <= plat_y[2];  plat_w[1] <= plat_w[2];  plat_h[1] <= plat_h[2];
                                                        plat_x[2] <= sp_x;       plat_y[2] <= sp_y;       plat_w[2] <= sp_w;       plat_h[2] <= sp_h;       plat_color[2] <= sp_color; plat_fill_color[2] <= sp_fill_color;
                                                        plat_x[2] <= sp_x;       plat_y[2] <= sp_y;       plat_w[2] <= sp_w;       plat_h[2] <= sp_h;
                                                        draw_idx <= 3'd0;
                                                        draw_idx <= 3'd0;
                                                        state <= S_ROTATE_WAIT;
                                                        state <= S_ROTATE_WAIT;
                                                end else if (hit1) begin                                //jump landed on the CURRENT platform: stay
                                                end else if (hit1) begin                                //jump landed on the CURRENT platform: stay
                                                        sprite_x <= landing_x[9:0];
                                                        sprite_x <= landing_x[9:0];
                                                        sprite_y <= landing_y[9:0];
                                                        sprite_y <= landing_y[9:0];
                                                        landed <= 1'b1;
                                                        landed <= 1'b1;
                                                        draw_idx <= 3'd0;                                        //redraw everything (also repairs the hole the erase left)
                                                        draw_idx <= 3'd0;                                        //redraw everything (also repairs the hole the erase left)
                                                        state <= S_DRAW;
                                                        state <= S_DRAW;
                                                end else begin
                                                end else begin
                                                        state <= S_GAMEOVER;                                        //landed in a gap, or on the platform behind
                                                        state <= S_GAMEOVER;                                        //landed in a gap, or on the platform behind
                                                end
                                                end
                                        end
                                        end
                                //---------------------------------------------------------------
                                //---------------------------------------------------------------
                                //wait for the discarded platform's erase, then redraw everything
                                //wait for the discarded platform's erase, then redraw everything
                                S_ROTATE_WAIT:
                                S_ROTATE_WAIT:
                                        if (!rot_erase || done) begin
                                        if (!rot_erase || done) begin
                                                rot_erase <= 1'b0;
                                                rot_erase <= 1'b0;
                                                state <= S_DRAW;
                                                state <= S_DRAW;
                                        end
                                        end
                                //---------------------------------------------------------------
                                //---------------------------------------------------------------
                                //everything is erased: move the sprite AND all platforms one step towards home, then redraw
                                //everything is erased: move the sprite AND all platforms one step towards home, then redraw
                                S_SLIDE: begin
                                S_SLIDE: begin
                                        sprite_x <= sprite_x + step_x;
                                        sprite_x <= sprite_x + step_x;
                                        sprite_y <= sprite_y + step_y;
                                        sprite_y <= sprite_y + step_y;
                                        plat_x[0] <= plat_x[0] + step_x;  plat_y[0] <= plat_y[0] + step_y;
                                        plat_x[0] <= plat_x[0] + step_x;  plat_y[0] <= plat_y[0] + step_y;
                                        plat_x[1] <= plat_x[1] + step_x;  plat_y[1] <= plat_y[1] + step_y;
                                        plat_x[1] <= plat_x[1] + step_x;  plat_y[1] <= plat_y[1] + step_y;
                                        plat_x[2] <= plat_x[2] + step_x;  plat_y[2] <= plat_y[2] + step_y;
                                        plat_x[2] <= plat_x[2] + step_x;  plat_y[2] <= plat_y[2] + step_y;
                                        draw_idx <= 3'd0;
                                        draw_idx <= 3'd0;
                                        state <= S_DRAW;
                                        state <= S_DRAW;
                                end
                                end
                                //---------------------------------------------------------------
                                //---------------------------------------------------------------
                                S_GAMEOVER: ;        //stay here until reset
                                S_GAMEOVER: ;        //stay here until reset
                                default: state <= S_CLEAR;
                                default: state <= S_CLEAR;
                        endcase
                        endcase
                end
                end
        end
        end
        //=====================================================================
        //=====================================================================
        //  Score and center-hit combo. A center hit starts at x2, then doubles
        //  score counter (BCD): +1 per jump onto the next platform, cleared on reset
        //  the multiplier for each consecutive center hit. Any off-center target
        //  landing scores one point and resets the combo.
        //=====================================================================
        //=====================================================================
        always @(posedge CLOCK_50) begin
        always @(posedge CLOCK_50) begin
                if (!resetn) begin
                if (!resetn) begin
                        score_value <= 10'd0;
                        score_tens <= 4'd0;
                        combo_multiplier <= 11'd0;
                        score_ones <= 4'd0;
                end else if (score_inc) begin
                end else if (score_inc) begin
                        if (center2) begin
                        if (score_ones == 4'd9) begin
                                if (combo_multiplier == 11'd0)
                                        combo_multiplier <= 11'd2;
                                else if (combo_multiplier < 11'd512)
                                        combo_multiplier <= combo_multiplier << 1;
                                if (score_sum > 12'd999)
                                        score_value <= 10'd999;
                                else
                                        score_value <= score_sum[9:0];
                        end else begin
                                combo_multiplier <= 11'd0;
                                score_ones <= 4'd0;
                                if (score_sum > 12'd999)
                                        score_value <= 10'd999;
                                else
                                        score_value <= score_sum[9:0];
                                score_tens <= score_tens + 1'b1;
                        end
                        end else score_ones <= score_ones + 1'b1;
                end
                end
        end
        end
        assign LEDR = {7'b0, s_down, w_down, space_down};
        assign LEDR = {7'b0, s_down, w_down, space_down};
endmodule
endmodule
`default_nettype wire