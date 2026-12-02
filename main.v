`timescale 1ns / 1ps
`default_nettype none

module main #(
    parameter TICK_COUNT = 4999999,
    parameter WAIT_1S_COUNT = 49999999,
    parameter SLIDE_DELAY_COUNT = 499999,
    parameter FLY_DELAY_COUNT = 799999		//16 ms
) (
	input wire CLOCK_50,            // On Board 50 MHz

	input wire PS2_CLK,             // PS/2 keyboard clock
	input wire PS2_DAT,             // PS/2 keyboard data

	input wire [9:0] SW,            // On board Switches
	input wire [3:0] KEY,           // On board push buttons
	output wire [6:0] HEX0,         // HEX displays
	output wire [6:0] HEX1,
	output wire [6:0] HEX2,
	output wire [6:0] HEX3,
	output wire [6:0] HEX4,
	output wire [6:0] HEX5,
	output wire [9:0] LEDR,         // LEDs
	// VGA pins (driven by the vga_adapter instantiated below)
	output wire [7:0] VGA_R,
	output wire [7:0] VGA_G,
	output wire [7:0] VGA_B,
	output wire VGA_HS,
	output wire VGA_VS,
	output wire VGA_BLANK_N,
	output wire VGA_SYNC_N,
	output wire VGA_CLK
);

	//power-on reset
	reg [3:0] por = 4'd0;
	always @(posedge CLOCK_50)
		if (por != 4'hF) por <= por + 4'd1;
	wire resetn = KEY[0] & (por == 4'hF);


	//=====================================================================
	//  clocks
	//=====================================================================
	//100 ms tick
	reg [25:0] slow_count;
	wire tick = (slow_count == TICK_COUNT);
	always @(posedge CLOCK_50) begin
		if (!resetn || tick)
			slow_count <= 26'd0;
		else
			slow_count <= slow_count + 1'b1;
	end

	//charge clock: while space is held the jump distance grows by 1 pixel per charge tick
	localparam [25:0] CHARGE_CYCLES = 26'd999999;	//20 ms
	reg [25:0] charge_count;
	wire charge_tick = (charge_count == CHARGE_CYCLES);
	always @(posedge CLOCK_50) begin
		if (!resetn || charge_tick)
			charge_count <= 26'd0;
		else
			charge_count <= charge_count + 1'b1;
	end


	//=====================================================================
	//  keyboard
	//=====================================================================
	
	//the PS/2 module's 7-segment outputs are no longer shown on HEX0..5 (they show score and combo, see the bottom of the file),
	//but key_detect still decodes the keys from them, so they go to wires instead of pins
	wire [6:0] ps2_h3, ps2_h2, ps2_h1, ps2_h0;
	
	ps2 ps2_inst (
		.clk            (CLOCK_50),
		.rst_n          (resetn),
		.ps2_clk        (PS2_CLK),
		.ps2_data       (PS2_DAT),
		.byte_h_digit_h (ps2_h3),
		.byte_h_digit_l (ps2_h2),
		.byte_l_digit_h (ps2_h1),
		.byte_l_digit_l (ps2_h0)
	);

	wire space_down, space_press, space_release;
	wire w_down, w_press, w_release;
	wire s_down, s_press, s_release;

	key_detect keys (
		.clk            (CLOCK_50),
		.resetn         (resetn),
		.HEX3           (ps2_h3),
		.HEX2           (ps2_h2),
		.HEX1           (ps2_h1),
		.HEX0           (ps2_h0),
		.space_down     (space_down),
		.space_pressed  (space_press),
		.space_released (space_release),
		.w_down         (w_down),
		.w_pressed      (w_press),
		.w_released     (w_release),
		.s_down         (s_down),
		.s_pressed      (s_press),
		.s_released     (s_release)
	);


	//=====================================================================
	//  VGA adapter (160 x 120, 9-bit colour)
	//=====================================================================
	wire [7:0] scr_x;
	wire [6:0] scr_y;
	wire [8:0] colour;
	wire plot, done;
	wire sprite_done, platform_done;
	reg draw_is_platform;

	vga_adapter VGA(
		.resetn       (resetn),
		.clock        (CLOCK_50),
		.color        (colour),
		.x            (scr_x),
		.y            (scr_y),
		.write        (plot),
		.VGA_R        (VGA_R),
		.VGA_G        (VGA_G),
		.VGA_B        (VGA_B),
		.VGA_HS       (VGA_HS),
		.VGA_VS       (VGA_VS),
		.VGA_BLANK_N  (VGA_BLANK_N),
		.VGA_SYNC_N   (VGA_SYNC_N),
		.VGA_CLK      (VGA_CLK)
	);


	//=====================================================================
	//  constants
	//=====================================================================
	localparam [8:0] WHITE      = 9'b111_111_111;
	localparam [8:0] BLACK      = 9'b000_000_000;
	localparam [8:0] SPRITE_BLUE= 9'b000_000_100; //same as HUD blue
	
	localparam [8:0] PLAT_TOP_0  = 9'b011_100_101;
	localparam [8:0] PLAT_FILL_0 = 9'b001_010_011;
	localparam [8:0] PLAT_TOP_1  = 9'b100_110_100;
	localparam [8:0] PLAT_FILL_1 = 9'b010_100_010;
	localparam [8:0] PLAT_TOP_2  = 9'b110_011_100;
	localparam [8:0] PLAT_FILL_2 = 9'b100_001_010; 
	localparam integer PLATFORM_SLANT_X = 6;

	localparam [7:0] SPRITE_W = 8'd4;
	localparam [7:0] SPRITE_H = 8'd8;
	localparam integer SPRITE_HALF_W = 2;			//SPRITE_W / 2: the sprite's centre column = x + 2
	localparam integer SPRITE_HALF_H = 4;

	//the sprite's home position: centre column 80, 20 pixels above the bottom of the screen
	localparam signed [9:0] HOME_X = 10'sd78;
	localparam signed [9:0] HOME_Y = 10'sd92;

	localparam [2:0] N_PLAT     = 3'd3;			//platform slots
	localparam [2:0] IDX_SPRITE = 3'd3;			//sprite location
	localparam [2:0] IDX_HUD    = 3'd4;			//score/combo HUD
	localparam [2:0] IDX_BAR    = 3'd5;			//charge bar

	localparam [9:0] MAX_DIST = 10'd100;			//longest jump in pixels (100 charge ticks = 2 s)

	localparam [25:0] WAIT_1S = WAIT_1S_COUNT;		//pause after a landing
	localparam [25:0] SLIDE_DELAY = SLIDE_DELAY_COUNT;		//10 ms between slide steps (1 pixel per step)


	//=====================================================================
	//  game state
	//=====================================================================

	reg [3:0] state;	
	localparam S_DRAW        = 4'd0,	//draw platforms 0..2, the sprite, the HUD and the charge bar, one at a time
	           S_DRAW_WAIT   = 4'd1,
	           S_IDLE        = 4'd2,	//wait for a jump (also: aim arrow, charge bar updates)
	           S_ERASE       = 4'd3,	//erase the sprite (a jump) or everything (a slide step)
	           S_ERASE_WAIT  = 4'd4,	//after the sprite is erased: landing check, or move on in a slide
	           S_CLEAR       = 4'd5,	//white screen after every reset
	           S_GAMEOVER    = 4'd6,	//GameOver module owns the screen until reset
	           S_ROTATE_WAIT = 4'd7,	//wait for the discarded platform to be erased
	           S_PAUSE       = 4'd8,	//1 s after a landing, then a short pause between slide steps
	           S_SLIDE       = 4'd9,	//everything erased: move sprite + platforms 1 pixel, then redraw
	           S_ARROW       = 4'd10,	//draw or erase the aim arrow, one pixel at a time
	           S_BAR         = 4'd11,	//start a charge bar repaint (idle only)
	           S_BAR_WAIT    = 4'd12,	//wait for it to finish
	           S_FLY         = 4'd13;	//advance the jump animation

	//sprite position (top-left corner, signed screen coordinates)
	reg signed [9:0] sprite_x;
	reg signed [9:0] sprite_y;

	//platforms: position and size. width or height 0 = empty slot
	reg signed [9:0] plat_x [0:2];
	reg signed [9:0] plat_y [0:2];
	reg        [7:0] plat_w [0:2];
	reg        [7:0] plat_h [0:2];
	reg        [8:0] plat_color [0:2];
	reg        [8:0] plat_fill_color [0:2];

	//Shared geometry/color inputs, separate start pulse for each drawer.
	reg signed [9:0] d_x;
	reg signed [9:0] d_y;
	reg        [7:0] d_w, d_h;
	reg        [8:0] d_color;
	reg        [8:0] d_side_color;
	reg              sprite_start;
	reg              platform_start;
	reg        [2:0] draw_idx;		
	wire 		  [2:0] slot = N_PLAT - 3'd1 - draw_idx;

	reg        landed;			//a jump just landed: wait 1 s before sliding back
	reg        sliding;			//sliding back to the home position
	reg        rot_erase;			//a discarded platform is being erased
	reg [25:0] wait_count;

	wire at_home = (sprite_x == HOME_X) && (sprite_y == HOME_Y);


	//=====================================================================
	//  JUMP ANIMATION (projectile motion)
	//=====================================================================
	localparam [25:0] FLY_DELAY = FLY_DELAY_COUNT;
	localparam [5:0]  FLY_STEPS = 6'd32;
	localparam [7:0]  HOP_BASE  = 8'd4;			//hop height = HOP_BASE + distance / 4
	localparam integer BOTTOM_Y = 112;			//120 - SPRITE_H: sprite sitting on the bottom edge of the screen

	reg               flying;				//a jump is being animated 
	reg               falling;				//the arc is over and it missed: falling straight down
	reg               at_bottom;			//the sprite reached the bottom of the screen
	reg        [3:0]  fall_v;				//fall speed in pixels per frame
	reg        [5:0]  fly_k;				//frames of the arc done so far, 0..32
	reg signed [9:0]  fly_x0, fly_y0;		//where the jump started
	reg        [9:0]  fly_ang, fly_dist;	//the jump's angle and distance
											
	//=====================================================================
	//  SCORE
	//=====================================================================
	//Score is capped at 999 for the on-screen three-digit display.
	reg [9:0] score_value;
	reg [10:0] combo_multiplier;
	wire [3:0] score_hund = (score_value / 10'd100) % 10'd10;
	wire [3:0] score_hundreds = score_value / 10'd100;
	wire [3:0] score_tens = (score_value / 10'd10) % 10'd10;
	wire [3:0] score_ones = score_value % 10'd10;

   //combo multiplier (0..512) as three digits
   wire [3:0] combo_hund = (combo_multiplier / 11'd100) % 11'd10;
   wire [3:0] combo_tens = (combo_multiplier / 11'd10) % 11'd10;
   wire [3:0] combo_ones = combo_multiplier % 11'd10;
		  
	//=====================================================================
	//  distance (hold space) and angle (W / S)
	//=====================================================================
	reg [9:0] hold_count;
	reg [9:0] move_dist;
	reg       move_req;

	localparam [9:0] MAX_ANGLE = 180;
	localparam [9:0] MIN_ANGLE = 0;
	reg [9:0] angle = 90;
	reg [9:0] move_angle;

	wire angle_up   = w_press || (w_down && tick);
	wire angle_down = s_press || (s_down && tick);

	always @(posedge CLOCK_50) begin
		if (!resetn) begin
			angle <= 10'd90;
		end else if ((state == S_IDLE) && !space_down && !space_release && !move_req) begin
			if (angle_up && !angle_down) begin
				if (angle < MAX_ANGLE) begin
					angle <= (angle + 3'd7 > MAX_ANGLE) ? MAX_ANGLE : angle + 3'd7;	//clamp at 180
				end
			end else if (angle_down && !angle_up) begin
				if (angle > MIN_ANGLE) begin
					angle <= (angle < 3'd7) ? MIN_ANGLE : angle - 3'd7;		//clamp at 0
				end
			end
		end
	end

	wire [9:0] jump_dx;
	wire [9:0] jump_dy;
	wire       jump_side;		//1 = left

	jump_calc calc(
		.clk     (CLOCK_50),
		.angle   (flying ? fly_ang  : move_angle),
		.dist    (flying ? fly_dist : move_dist),
		.dx_mag  (jump_dx),
		.dx_side (jump_side),
		.dy_mag  (jump_dy)
	);

	//the next frame of the arc (k + 1) and of the fall
	wire [5:0]  fly_k1   = fly_k + 1'b1;
	wire [8:0]  fly_t    = fly_k1 * (6'd32 - fly_k1);					//k * (32 - k): 0 at both ends, 256 in the middle
	wire [15:0] fx_prod  = jump_dx * fly_k1;
	wire [15:0] fy_prod  = jump_dy * fly_k1;
	wire [9:0]  fx_off   = fx_prod[14:5];							//dx * k / 32
	wire [9:0]  fy_off   = fy_prod[14:5];							//dy * k / 32
	wire [7:0]  fly_hop  = fly_dist[9:2] + HOP_BASE;
	wire [16:0] hop_prod = fly_hop * fly_t;
	wire [7:0]  hop_off  = hop_prod[15:8];							//hop * k * (32 - k) / 256

	wire signed [11:0] fly_nx  = jump_side ? (fly_x0 - $signed({2'b00, fx_off})) : (fly_x0 + $signed({2'b00, fx_off}));
	wire signed [11:0] fly_ny0 = fly_y0 - $signed({2'b00, fy_off}) - $signed({4'b0000, hop_off});
	wire signed [11:0] fly_ny  = fly_ny0[11] ? 12'sd0 : fly_ny0;	//the sprite is drawn with a 7-bit y: keep it on screen

	wire signed [11:0] fall_y  = sprite_y + $signed({8'b00000000, fall_v});
	wire               fall_to_bottom = (fall_y >= BOTTOM_Y);

	always @(posedge CLOCK_50) begin
		move_req <= 1'b0;
		if (!resetn) begin
			hold_count <= 10'd0;
			move_dist  <= 10'd0;
			move_angle <= 10'd90;
		end else if (space_press) begin
			hold_count <= 10'd1;
		end else if (space_down) begin
			if (charge_tick && (hold_count < MAX_DIST))
				hold_count <= hold_count + 1'b1;
		end else if (space_release) begin
			move_dist  <= hold_count;
			move_angle <= angle;
			move_req   <= (hold_count != 10'd0);
			hold_count <= 10'd0;
		end
	end


	//=====================================================================
	//  CHARGE BAR  (below the HUD, left edge of the screen)
	//  bar_level follows hold_count (0..100). bar_drawn is what is currently on screen and is the value
	//  handed to the bar drawer, so the picture always matches bar_drawn. In S_IDLE the bar is repainted
	//  whenever bar_level != bar_drawn (it grows while space is held, and empties after the jump).
	//=====================================================================
	wire [6:0] bar_level = (hold_count >= 10'd100) ? 7'd100 : hold_count[6:0];	// 100 = MAX_DIST
	reg  [6:0] bar_drawn;
	reg        bar_start;
	reg        draw_is_bar;
	wire [7:0] bar_x;
	wire [6:0] bar_y;
	wire [8:0] bar_color;
	wire       bar_plot, bar_done;

	draw_charge_bar bar_inst (
		.clk    (CLOCK_50),
		.resetn (resetn),
		.start  (bar_start),
		.level  (bar_drawn),
		.x      (bar_x),
		.y      (bar_y),
		.color  (bar_color),
		.plot   (bar_plot),
		.done   (bar_done)
	);


	//=====================================================================
	//  AIM ARROW
	//=====================================================================
	localparam [8:0] ARROW_COLOR  = 9'b111_011_011;
	localparam [3:0] ARROW_LAST   = 4'd7;		//pixel 0..5 = shaft, 6 and 7 = head

	reg        arrow_on;			
	reg        arrow_erasing;		
	reg  [9:0] arrow_angle;			
	reg  [3:0] arrow_idx;		
	reg  [1:0] arrow_phase;
	reg  [3:0] arrow_after;			
	reg        jump_pend;			

	//angle and distance from the sprite centre
	wire [9:0] head_hi  = (arrow_angle + 10'd12 > MAX_ANGLE) ? MAX_ANGLE : arrow_angle + 10'd12;
	wire [9:0] head_lo  = (arrow_angle < 10'd12) ? 10'd0 : arrow_angle - 10'd12;
	wire [9:0] pt_angle = (arrow_idx == 4'd6) ? head_hi : (arrow_idx == 4'd7) ? head_lo : arrow_angle;
	wire [9:0] pt_dist  = (arrow_idx < 4'd6) ? (10'd7 + arrow_idx) : 10'd10;

	wire [9:0] a_dx, a_dy;
	wire       a_side;

	jump_calc arrow_calc(
		.clk		(CLOCK_50),
		.angle	(pt_angle),
		.dist 	(pt_dist),
		.dx_mag	(a_dx),
		.dx_side	(a_side),
		.dy_mag	(a_dy)
	);

	//screen position of the pixel: sprite centre (x + 2, y + 4) + (dx, -dy)   (dx is negative when a_side = 1)
	wire [9:0] arr_x = a_side ? ({2'b00, sprite_x} + 10'd2 - a_dx) : ({2'b00, sprite_x} + 10'd2 + a_dx);
	wire [9:0] arr_y = {3'b000, sprite_y} + 10'd4 - a_dy;


	//=====================================================================
	//  Landing check
	//=====================================================================
	wire signed [11:0] jdx = $signed({2'b00, jump_dx});
	wire signed [11:0] jdy = $signed({2'b00, jump_dy});

	//where the sprite's top-left corner lands (jump_dy is "up", so y gets smaller)
	wire signed [9:0] org_x = flying ? fly_x0 : sprite_x;		//where the jump started
	wire signed [9:0] org_y = flying ? fly_y0 : sprite_y;
	wire signed [11:0] landing_x = jump_side ? (org_x - jdx) : (org_x + jdx);
	wire signed [11:0] landing_y = org_y - jdy;

	wire signed [11:0] foot_x = landing_x + SPRITE_HALF_W;
	wire signed [11:0] foot_y = landing_y + SPRITE_H - 1;

	//slot 1: the platform the sprite is on     rectangle = [left, right) x [top, bottom)
	wire signed [11:0] p1_l = plat_x[1];
	wire signed [11:0] p1_t = plat_y[1];
	wire signed [11:0] p1_b = p1_t + $signed({4'b0000, plat_h[1]});
	wire [7:0] p1_row = foot_y - p1_t;
	//slant offset at this row (no divider: see slant_shift.v)
	wire [3:0] p1_shift_u;
	slant_shift #(.SLANT(PLATFORM_SLANT_X)) p1_slant (.row(p1_row), .h(plat_h[1]), .shift(p1_shift_u));
	wire signed [11:0] p1_shift = $signed({8'b00000000, p1_shift_u});
	wire signed [11:0] p1_foot_l = p1_l + p1_shift;
	wire signed [11:0] p1_foot_r = p1_foot_l + $signed({4'b0000, plat_w[1]});

	//slot 2: the target
	wire signed [11:0] p2_l = plat_x[2];
	wire signed [11:0] p2_t = plat_y[2];
	wire signed [11:0] p2_b = p2_t + $signed({4'b0000, plat_h[2]});
	wire [7:0] p2_row = foot_y - p2_t;
	wire [3:0] p2_shift_u;
	slant_shift #(.SLANT(PLATFORM_SLANT_X)) p2_slant (.row(p2_row), .h(plat_h[2]), .shift(p2_shift_u));
	wire signed [11:0] p2_shift = $signed({8'b00000000, p2_shift_u});
	wire signed [11:0] p2_foot_l = p2_l + p2_shift;
	wire signed [11:0] p2_foot_r = p2_foot_l + $signed({4'b0000, plat_w[2]});

	wire hit1 = (plat_w[1] != 8'd0) && (plat_h[1] != 8'd0)
	         && (foot_y >= p1_t) && (foot_y < p1_b)
	         && (foot_x >= p1_foot_l) && (foot_x < p1_foot_r);

	wire hit2 = (plat_w[2] != 8'd0) && (plat_h[2] != 8'd0)
	         && (foot_y >= p2_t) && (foot_y < p2_b)
	         && (foot_x >= p2_foot_l) && (foot_x < p2_foot_r);
	wire signed [11:0] p2_mid_x = p2_l + $signed({4'b0000, plat_w[2] / 2}) + (PLATFORM_SLANT_X / 2);
	wire signed [11:0] p2_mid_y = p2_t + $signed({4'b0000, plat_h[2] / 2});
	wire center2 = (foot_x >= p2_mid_x - 12'sd3) && (foot_x <= p2_mid_x + 12'sd3)
	             && (foot_y >= p2_mid_y - 12'sd3) && (foot_y <= p2_mid_y + 12'sd3);

	//the landing is decided in S_ERASE_WAIT, once the arc is over
	wire landing_now = (state == S_ERASE_WAIT) && done && (draw_idx == IDX_SPRITE) && !sliding
	                   && flying && !falling && (fly_k == FLY_STEPS);
	wire score_inc   = landing_now && hit2;
	wire [10:0] award_points = !center2 ? 11'd1
	                        : (combo_multiplier == 11'd0) ? 11'd2
	                        : (combo_multiplier >= 11'd512) ? 11'd512
	                        : (combo_multiplier << 1);
	wire [11:0] score_sum = {2'b00, score_value} + {1'b0, award_points};


	//=====================================================================
	//  new platform (random)
	//  Made relative to the platform just landed on (old slot 2), at its current position. The whole scene
	//  slides together afterwards, so the new platform usually starts above the top of the screen and slides in.
	//=====================================================================
	wire [15:0] rnd;
	lfsr_fib_16 rng (.reset(!resetn), .clk(CLOCK_50), .seed(rnd));

	// field        bits          range
	// side         rnd[0]        1 = left of the landed platform, 0 = right
	// width        rnd[3:1]      24..31
	// height       rnd[6:4]      24..31
	// x offset     rnd[10:7]     16..31   (between the two platform centres)
	// y gap        rnd[14:11]    16..31   (between the landed platform's top edge and the new platform's bottom edge)
	wire [7:0] sp_w    = 8'd24 + {5'b00000, rnd[3:1]};
	wire [7:0] sp_h    = 8'd24 + {5'b00000, rnd[6:4]};
	wire [7:0] sp_off  = 8'd16 + {4'b0000, rnd[10:7]};
	wire [7:0] sp_gap  = 8'd16 + {4'b0000, rnd[14:11]};
	wire       sp_left = rnd[0];
	wire [8:0] sp_color = (rnd[15:14] == 2'b00) ? PLAT_TOP_0
	                    : (rnd[15:14] == 2'b01) ? PLAT_TOP_1 : PLAT_TOP_2;
	wire [8:0] sp_fill_color = (rnd[15:14] == 2'b00) ? PLAT_FILL_0
	                         : (rnd[15:14] == 2'b01) ? PLAT_FILL_1 : PLAT_FILL_2;

	wire signed [9:0] base_x = plat_x[2];
	wire signed [9:0] base_y = plat_y[2];
	wire        [7:0] base_w = plat_w[2];

	wire signed [9:0] base_cx = base_x + $signed({3'b000, base_w[7:1]});
	wire signed [9:0] sp_cx   = sp_left ? (base_cx - $signed({2'b00, sp_off}))
	                                    : (base_cx + $signed({2'b00, sp_off}));
	wire signed [9:0] sp_x    = sp_cx - $signed({3'b000, sp_w[7:1]});
	wire signed [9:0] sp_y    = base_y - $signed({2'b00, sp_gap}) - $signed({2'b00, sp_h});


	//=====================================================================
	//  slide step: 1 pixel per axis towards home (all objects move together)
	//=====================================================================
	wire signed [1:0] step_x = (sprite_x < HOME_X) ? 2'sd1 : ((sprite_x > HOME_X) ? -2'sd1 : 2'sd0);
	wire signed [1:0] step_y = (sprite_y < HOME_Y) ? 2'sd1 : ((sprite_y > HOME_Y) ? -2'sd1 : 2'sd0);


	//=====================================================================
	//  white clear (after reset)
	//=====================================================================
	reg [7:0] clr_x;
	reg [6:0] clr_y;
	wire clr_done = (clr_x == 8'd159) && (clr_y == 7'd119);

	wire go_active  = (state == S_GAMEOVER);
	wire clr_active = (state == S_CLEAR);

	always @(posedge CLOCK_50) begin
		if (!resetn || !clr_active) begin
			clr_x <= 8'd0;
			clr_y <= 7'd0;
		end else if (!clr_done) begin
			if (clr_x == 8'd159) begin
				clr_x <= 8'd0;
				clr_y <= clr_y + 1'b1;
			end else
				clr_x <= clr_x + 1'b1;
		end
	end


	//=====================================================================
	//  Draw components
	//=====================================================================
	wire [7:0] spr_x;
	wire [6:0] spr_y;
	wire [8:0] spr_color;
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
		.clk          (CLOCK_50),
		.resetn       (resetn),
		.start        (sprite_start),
		.px           (d_x),
		.py           (d_y),
		.w            (d_w),
		.h            (d_h),
		.sprite_color (d_color),
		.x            (spr_x),
		.y            (spr_y),
		.color        (spr_color),
		.plot         (spr_plot),
		.done         (sprite_done)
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
	assign done = draw_is_bar ? bar_done : draw_is_hud ? hud_done : draw_is_platform ? platform_done : sprite_done;

	wire [7:0] go_x;
	wire [6:0] go_y;
	wire [8:0] go_color;
	wire       go_plot;
	wire [6:0] go_hex_hund, go_hex_tens, go_hex_ones;        //blinking score from the game over screen
	
	
	GameOver overScreen (
		.clk        (CLOCK_50),
		.resetn     (resetn),
		.start      (go_active),
      .score_hund (score_hund),
		.score_tens (score_tens),
		.score_ones (score_ones),
		.x          (go_x),
		.y          (go_y),
		.color      (go_color),
		.plot       (go_plot),
		.hex_hund   (go_hex_hund),
		.hex_tens   (go_hex_tens),
		.hex_ones   (go_hex_ones)
	);

	//Mux for vga writing
	//GameOver > clear > charge bar > HUD > platform drawer > rectangle drawer
	assign scr_x  = go_active ? go_x     : clr_active ? clr_x : draw_is_bar ? bar_x     : draw_is_hud ? hud_x     : draw_is_platform ? plat_draw_x     : spr_x;
	assign scr_y  = go_active ? go_y     : clr_active ? clr_y : draw_is_bar ? bar_y     : draw_is_hud ? hud_y     : draw_is_platform ? plat_draw_y     : spr_y;
	assign colour = go_active ? go_color : clr_active ? WHITE : draw_is_bar ? bar_color : draw_is_hud ? hud_color : draw_is_platform ? plat_draw_color : spr_color;
	assign plot   = go_active ? go_plot  : clr_active ? 1'b1  : draw_is_bar ? bar_plot  : draw_is_hud ? hud_plot  : draw_is_platform ? plat_draw_plot  : spr_plot;


	//=====================================================================
	//  main FSM
	//=====================================================================
	always @(posedge CLOCK_50) begin
		if (!resetn) begin
			sprite_x   <= HOME_X;
			sprite_y   <= HOME_Y;
			d_x        <= 10'sd0;
			d_y        <= 10'sd0;
			d_w        <= 8'd0;
			d_h        <= 8'd0;
			d_color    <= BLACK;
			d_side_color <= BLACK;
			sprite_start <= 1'b0;
			platform_start <= 1'b0;
			draw_is_platform <= 1'b0;
			draw_is_hud <= 1'b0;
			hud_start <= 1'b0;
			draw_is_bar <= 1'b0;
			bar_start   <= 1'b0;
			bar_drawn   <= 7'd0;
			draw_idx   <= 3'd0;
			landed     <= 1'b0;
			sliding    <= 1'b0;
			rot_erase  <= 1'b0;
			wait_count <= 26'd0;
			flying     <= 1'b0;
			falling    <= 1'b0;
			at_bottom  <= 1'b0;
			fall_v     <= 4'd1;
			fly_k      <= 6'd0;
			fly_x0     <= 10'sd0;
			fly_y0     <= 10'sd0;
			fly_ang    <= 10'd90;
			fly_dist   <= 10'd0;
			arrow_on      <= 1'b0;
			arrow_erasing <= 1'b0;
			arrow_angle   <= 10'd90;
			arrow_idx     <= 4'd0;
			arrow_phase   <= 2'd0;
			arrow_after   <= S_IDLE;
			jump_pend     <= 1'b0;

			//slot 0: nothing behind the sprite yet
			plat_x[0] <= 10'sd0;   
			plat_y[0] <= 10'sd0;   
			plat_w[0] <= 8'd0;   
			plat_h[0] <= 8'd0; 
			plat_color[0] <= PLAT_TOP_2; 
			plat_fill_color[0] <= PLAT_FILL_2;
			//slot 1: 32 x 32 block under the sprite (x 64..95, y 84..115; the sprite is at x 78..81, y 92..99)
			plat_x[1] <= 10'sd64;  
			plat_y[1] <= 10'sd84;  
			plat_w[1] <= 8'd32;  
			plat_h[1] <= 8'd32; 
			plat_color[1] <= PLAT_TOP_0; 
			plat_fill_color[1] <= PLAT_FILL_0;
			//slot 2: first target, 28 x 28 (x 100..127, y 30..57)
			plat_x[2] <= 10'sd100; 
			plat_y[2] <= 10'sd30;  
			plat_w[2] <= 8'd28;  
			plat_h[2] <= 8'd28; 
			plat_color[2] <= PLAT_TOP_1; 
			plat_fill_color[2] <= PLAT_FILL_1;

			state <= S_CLEAR;
		end else begin
			sprite_start <= 1'b0;
			platform_start <= 1'b0;
			hud_start <= 1'b0;
			bar_start <= 1'b0;

			// Keep a jump request that arrives while the idle-time drawing is busy (arrow erase / scene redraw /
			// charge bar repaint), so releasing space at that moment is not lost. Presses during the landing pause
			// and the slide-back are still ignored.
			if (move_req && !landed && !sliding && !flying &&
			    ((state == S_ARROW && arrow_after != S_ERASE) ||
			     state == S_DRAW || state == S_DRAW_WAIT || state == S_BAR || state == S_BAR_WAIT))
				jump_pend <= 1'b1;

			case (state)
				S_CLEAR:
					if (clr_done) begin
						draw_idx <= 3'd0;
						state <= S_DRAW;
					end

				//---------------------------------------------------------------
				//one rectangle per visit: platform slots (far to near), the sprite, the HUD, the charge bar
				S_DRAW: begin
					if (draw_idx < N_PLAT) begin
						if (plat_w[slot] == 8'd0 || plat_h[slot] == 8'd0)
							draw_idx <= draw_idx + 1'b1;
						else begin
							d_x <= plat_x[slot];
							d_y <= plat_y[slot];
							d_w <= plat_w[slot];
							d_h <= plat_h[slot];
							d_color <= plat_color[slot];
							d_side_color <= plat_fill_color[slot];
							draw_is_platform <= 1'b1;
							draw_is_hud <= 1'b0;
							platform_start <= 1'b1;
							state <= S_DRAW_WAIT;
						end
					end else if (draw_idx == IDX_SPRITE) begin
						d_x <= sprite_x;
						d_y <= sprite_y;
						d_w <= SPRITE_W;
						d_h <= SPRITE_H;
						d_color <= SPRITE_BLUE;
						d_side_color <= SPRITE_BLUE;
						draw_is_platform <= 1'b0;
						draw_is_hud <= 1'b0;
						sprite_start <= 1'b1;
						state <= S_DRAW_WAIT;
					end else if (draw_idx == IDX_HUD) begin
						draw_is_platform <= 1'b0;
						draw_is_hud <= 1'b1;
						hud_start <= 1'b1;
						state <= S_DRAW_WAIT;
					end else begin						//draw_idx == IDX_BAR
						bar_drawn <= bar_level;				//the bar drawer copies this value
						draw_is_bar <= 1'b1;
						bar_start <= 1'b1;
						state <= S_DRAW_WAIT;
					end
				end

				S_DRAW_WAIT:
					if (done) begin
						if (draw_idx == IDX_BAR) begin
							draw_is_bar <= 1'b0;
							wait_count <= 26'd0;
							state <= (landed || sliding || flying) ? S_PAUSE : S_IDLE;
						end else if (draw_idx == IDX_HUD) begin
							draw_idx <= IDX_BAR;
							state <= S_DRAW;
						end else if (draw_idx == IDX_SPRITE) begin
							draw_idx <= IDX_HUD;
							state <= S_DRAW;
						end else begin
							draw_idx <= draw_idx + 1'b1;
							state <= S_DRAW;
						end
					end

				//1 s after a landing and short pause between slide steps
				S_PAUSE: begin
					if (wait_count < (flying ? FLY_DELAY : sliding ? SLIDE_DELAY : WAIT_1S)) begin
						wait_count <= wait_count + 1'b1;
					end else if (flying) begin
						draw_idx <= IDX_SPRITE;							
						state <= at_bottom ? S_GAMEOVER : S_ERASE;
					end else begin
						landed <= 1'b0;
						if (at_home) begin
							sliding <= 1'b0;
							state <= S_IDLE;
						end else begin
							sliding <= 1'b1;
							draw_idx <= 3'd0;			
							state <= S_ERASE;
						end
					end
				end

				//idle: jump > aim arrow > charge bar
				S_IDLE:
					if (move_req || jump_pend) begin
						jump_pend <= 1'b0;
						draw_idx  <= IDX_SPRITE;				//a jump only erases the sprite
						if (arrow_on) begin				//the jump starts: hide the arrow first
							arrow_erasing <= 1'b1;
							arrow_idx     <= 4'd0;
							arrow_phase   <= 2'd0;
							arrow_after   <= S_ERASE;
							state         <= S_ARROW;
						end else
							state <= S_ERASE;				
					end else if (arrow_on && arrow_angle != angle) begin
						arrow_erasing <= 1'b1;				//the angle changed: erase the old arrow...
						arrow_idx     <= 4'd0;
						arrow_phase   <= 2'd0;
						arrow_after   <= S_DRAW;			//...then repaint the platforms, sprite, HUD and bar over it
						draw_idx      <= 3'd0;				//(the white erase also whitened the platform pixels under the arrow)
						state         <= S_ARROW;
					end else if (!arrow_on) begin
						arrow_angle   <= angle;				//draw the arrow for the current angle
						arrow_erasing <= 1'b0;
						arrow_idx     <= 4'd0;
						arrow_phase   <= 2'd0;
						arrow_after   <= S_IDLE;
						state         <= S_ARROW;
					end else if (bar_level != bar_drawn) begin
						state <= S_BAR;					//the charge changed: repaint the bar
					end

				//draw or erase the arrow, one pixel at a time
				S_ARROW: begin
					case (arrow_phase)
						2'd0: arrow_phase <= 2'd1;			//jump_calc's output is registered: wait one clock
						2'd1: begin					//load the drawer with a 1x1 rectangle
							d_x     <= arr_x;
							d_y     <= arr_y[6:0];
							d_w     <= 8'd1;
							d_h     <= 8'd1;
							d_color <= arrow_erasing ? WHITE : ARROW_COLOR;
							draw_is_platform <= 1'b0;
							draw_is_hud      <= 1'b0;
							sprite_start     <= 1'b1;
							arrow_phase <= 2'd2;
						end
						default: if (done) begin
							if (arrow_idx == ARROW_LAST) begin
								arrow_on <= !arrow_erasing;
								state    <= arrow_after;
							end else begin
								arrow_idx   <= arrow_idx + 1'b1;
								arrow_phase <= 2'd0;
							end
						end
					endcase
				end

				//---------------------------------------------------------------
				//repaint the charge bar (idle only)
				S_BAR: begin
					bar_drawn   <= bar_level;
					draw_is_bar <= 1'b1;
					bar_start   <= 1'b1;
					state       <= S_BAR_WAIT;
				end

				S_BAR_WAIT:
					if (done) begin
						draw_is_bar <= 1'b0;
						state       <= S_IDLE;
					end

				//---------------------------------------------------------------
				//erase platform draw_idx (a slide step) or the sprite (draw_idx == 3), in white
				S_ERASE: begin
					if (draw_idx < N_PLAT) begin			//erase the platforms
						if (plat_w[draw_idx] == 8'd0 || plat_h[draw_idx] == 8'd0)
							draw_idx <= draw_idx + 1'b1;
						else begin
							d_x <= plat_x[draw_idx];
							d_y <= plat_y[draw_idx];
							d_w <= plat_w[draw_idx];
							d_h <= plat_h[draw_idx];
							d_color <= WHITE;
							d_side_color <= WHITE;
							draw_is_platform <= 1'b1;
							draw_is_hud <= 1'b0;
							platform_start <= 1'b1;
							state <= S_ERASE_WAIT;
						end
					end else begin				//erase the sprite
						d_x <= sprite_x;
						d_y <= sprite_y;
						d_w <= SPRITE_W;
						d_h <= SPRITE_H;
						d_color <= WHITE;
						d_side_color <= WHITE;
						draw_is_platform <= 1'b0;
						draw_is_hud <= 1'b0;
						sprite_start <= 1'b1;
						state <= S_ERASE_WAIT;
					end
				end

				S_ERASE_WAIT:
					if (done) begin
						if (draw_idx != IDX_SPRITE) begin			//slide step: erase the next rectangle
							draw_idx <= draw_idx + 1'b1;
							state <= S_ERASE;
						end else if (sliding) begin				//slide step: everything erased
							state <= S_SLIDE;
						end else if (!flying) begin				//a jump starts
							flying    <= 1'b1;
							falling   <= 1'b0;
							at_bottom <= 1'b0;
							fall_v    <= 4'd1;
							fly_k     <= 6'd0;
							fly_x0    <= sprite_x;
							fly_y0    <= sprite_y;
							fly_ang   <= move_angle;
							fly_dist  <= move_dist;
							state     <= S_FLY;
						end else if (falling || (fly_k != FLY_STEPS)) begin	//next frame of the arc, or of the fall
							state <= S_FLY;
						end else if (hit2) begin				//jump landed on the NEXT platform
							sprite_x <= landing_x[9:0];
							sprite_y <= landing_y[9:0];
							landed <= 1'b1;
							flying <= 1'b0;
							//erase the platform that is about to be discarded (slot 0), if there is one
							if (plat_w[0] != 8'd0 && plat_h[0] != 8'd0) begin
								d_x <= plat_x[0];
								d_y <= plat_y[0];
								d_w <= plat_w[0];
								d_h <= plat_h[0];
								d_color <= WHITE;
								d_side_color <= WHITE;
								draw_is_platform <= 1'b1;
								draw_is_hud <= 1'b0;
								platform_start <= 1'b1;
								rot_erase <= 1'b1;
							end else
								rot_erase <= 1'b0;
							//rotate: 0 <= 1, 1 <= 2, and a new random platform goes into slot 2
							plat_x[0] <= plat_x[1];  plat_y[0] <= plat_y[1];  plat_w[0] <= plat_w[1];  plat_h[0] <= plat_h[1]; plat_color[0] <= plat_color[1]; plat_fill_color[0] <= plat_fill_color[1];
							plat_x[1] <= plat_x[2];  plat_y[1] <= plat_y[2];  plat_w[1] <= plat_w[2];  plat_h[1] <= plat_h[2]; plat_color[1] <= plat_color[2]; plat_fill_color[1] <= plat_fill_color[2];
							plat_x[2] <= sp_x;       plat_y[2] <= sp_y;       plat_w[2] <= sp_w;       plat_h[2] <= sp_h;       plat_color[2] <= sp_color; plat_fill_color[2] <= sp_fill_color;
							draw_idx <= 3'd0;
							state <= S_ROTATE_WAIT;
						end else if (hit1) begin				//jump landed on the CURRENT platform: stay
							sprite_x <= landing_x[9:0];
							sprite_y <= landing_y[9:0];
							landed <= 1'b1;
							flying <= 1'b0;
							draw_idx <= 3'd0;					//redraw everything
							state <= S_DRAW;
						end else begin
							falling <= 1'b1;					//landed in a gap, or on the platform behind
							fall_v  <= 4'd1;					
							state   <= S_FLY;
						end
					end

				//wait for the discarded platform's erase, then redraw everything
				S_ROTATE_WAIT:
					if (!rot_erase || done) begin
						rot_erase <= 1'b0;
						state <= S_DRAW;
					end

				//everything is erased: move the sprite AND all platforms one step towards home, then redraw
				S_SLIDE: begin
					sprite_x <= sprite_x + step_x;
					sprite_y <= sprite_y + step_y;
					plat_x[0] <= plat_x[0] + step_x;  plat_y[0] <= plat_y[0] + step_y;
					plat_x[1] <= plat_x[1] + step_x;  plat_y[1] <= plat_y[1] + step_y;
					plat_x[2] <= plat_x[2] + step_x;  plat_y[2] <= plat_y[2] + step_y;
					draw_idx <= 3'd0;
					state <= S_DRAW;
				end
				
				//move the sprite one step along the arc (or down), then redraw everything
				S_FLY: begin
					if (falling) begin
						sprite_y  <= fall_to_bottom ? BOTTOM_Y : fall_y[9:0];
						at_bottom <= fall_to_bottom;
						if (fall_v != 4'd15) fall_v <= fall_v + 1'b1;
					end else begin
						sprite_x <= fly_nx[9:0];
						sprite_y <= fly_ny[9:0];
						fly_k    <= fly_k1;
					end
					draw_idx <= 3'd0;
					state <= S_DRAW;
				end

				S_GAMEOVER: ;	//stay here until reset

				default: state <= S_CLEAR;
			endcase
		end
	end


	//=====================================================================
	//  Score and center-hit combo
	//=====================================================================
	always @(posedge CLOCK_50) begin
		if (!resetn) begin
			score_value <= 10'd0;
			combo_multiplier <= 11'd0;
		end else if (score_inc) begin
			if (center2) begin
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
				if (score_sum > 12'd999)
					score_value <= 10'd999;
				else
					score_value <= score_sum[9:0];
			end
		end
	end
	
	//=====================================================================
	//  HEX displays:  HEX5 HEX4 HEX3 = score (hundreds, tens, ones)
	//                 HEX2 HEX1 HEX0 = combo multiplier
	//  On the game over screen the score digits are driven by GameOver (blinking) instead.
	
	//LED displays: works similarly to the charge bar: one led turns on every charge tick, up to 100 ticks (2 seconds)
	// full charge is 2 seconds, where all LEDS are turned on
	//=====================================================================
  wire [6:0] seg_s2, seg_s1, seg_s0, seg_c2, seg_c1, seg_c0;
        hex hs2 (.in(score_hund), .out(seg_s2));
        hex hs1 (.in(score_tens), .out(seg_s1));
        hex hs0 (.in(score_ones), .out(seg_s0));
		  hex hc2 (.in(combo_hund), .out(seg_c2));
		  hex hc1 (.in(combo_tens), .out(seg_c1));
		  hex hc0 (.in(combo_ones), .out(seg_c0));
		  
	assign HEX5 = go_active ? go_hex_hund : seg_s2;
	assign HEX4 = go_active ? go_hex_tens : seg_s1;
	assign HEX3 = go_active ? go_hex_ones : seg_s0;
	assign HEX2 = seg_c2;
	assign HEX1 = seg_c1;
	assign HEX0 = seg_c0;
	
	assign LEDR = (hold_count >= 10'd10)  ? 10'b0000000001 :
              (hold_count >= 10'd20)  ? 10'b0000000011 :
              (hold_count >= 10'd30)  ? 10'b0000000111 :
              (hold_count >= 10'd40)  ? 10'b0000001111 :
              (hold_count >= 10'd50)  ? 10'b0000011111 :
              (hold_count >= 10'd60)  ? 10'b0000111111 :
              (hold_count >= 10'd70)  ? 10'b0001111111 :
              (hold_count >= 10'd80)  ? 10'b0011111111 :
              (hold_count >= 10'd90)  ? 10'b0111111111 :
              (hold_count >= 10'd100) ? 10'b1111111111 :
                                         10'b0000000000;

endmodule

`default_nettype wire