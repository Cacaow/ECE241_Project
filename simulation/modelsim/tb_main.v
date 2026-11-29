// ---- Intel megafunction stand-ins -------------------------------------------------------------
// vga_adapter.v / vga_pll.v instantiate Intel's `altsyncram` and `altpll`. If ModelSim does not have
// the Intel simulation libraries linked (error "vsim-3033 Instantiation of 'altsyncram' failed"),
// the simple models at the bottom of this file replace them. If you DO link altera_mf_ver
// (vsim ... -L altera_mf_ver), comment the next line out to use Intel's real models.
`define USE_MEGAFUNCTION_STANDINS
`timescale 1ns / 1ps

// -----------------------------------------------------------------------------
// tb_main.v  -  ONE self-checking testbench for the jump / angle / slide-back logic.
//
// WHERE IT GOES:   <quartus project>/simulation/modelsim/tb_main.v
//   The design files (main.v, jump_calc.v, key_detect.v, ps2.v, GameOver.v, draw_sprite.v, hex.v, vga_*.v)
//   stay where they are in the project; Quartus / ModelSim compile them together with this file.
//   Quartus NativeLink setup:  Assignments > Settings > EDA Tool Settings > Simulation
//        Tool name: ModelSim,  Format: Verilog,  Compile test bench: "More Test Benches..." > New
//        Test bench name: tb_main,  Top level module in test bench: tb_main,  File: simulation/modelsim/tb_main.v
//        (the simulation stops by itself with $stop, so "Run simulation until all vector inputs are processed" is fine)
//   Then:  Tools > Run Simulation Tool > RTL Simulation.
//   The VGA background .mif (white.mif) must be inside simulation/modelsim/ (vsim runs from that folder).
//
// WHAT IT DOES:
//   The PS/2 keyboard is not simulated. The key events key_detect would produce
//   (w_press, s_press, space_down, space_press, space_release) are forced as one-clock pulses.
//   The three timing constants of main are shortened with parameters (the real design keeps its defaults):
//        real hardware                 this testbench
//   tick   100 ms                       1 ms      (a space bar held for N ticks = distance N+1)
//   wait   1 s after landing            20 ms
//   slide  10 ms between slide steps    60 us
//
//   TEST 1  jump trigonometry (jump_calc): every angle the keys can produce x several distances,
//           hardware dx/dy compared with dist*cos / dist*sin (+/-1 px), left/right flag
//   TEST 2  aiming: starts at 90, +7 per W, -7 per S, clamped at 180 / 0,
//           ignored while space is held and while the sprite is jumping / waiting
//   TEST 3  jump at 0 degrees   (flat right jump onto platform 1)
//   TEST 4  jump at 48 degrees  (up and right onto platform 1)
//   TEST 5  jump at 132 degrees (up and LEFT, lands on the same platform)
//   For each jump: landing position, 1 s wait with no movement, slide home (78,56) in
//   max(|dx|,|dy|) steps, platform under the sprite slides with it, previous platform deleted only
//   after landing on a NEW platform.
//
//   A summary (ALL n CHECKS PASSED / n FAILED) is printed at the end.
//   Suggested waveform signals are listed in the comment at the very bottom of this file.
// -----------------------------------------------------------------------------
module tb_main;

	//---------------- shortened timing ----------------
	localparam [25:0] TICK_T  = 26'd49999;		//1 ms
	localparam [25:0] WAIT_T  = 26'd999999;		//20 ms  (stands in for 1 s)
	localparam [25:0] SLIDE_T = 26'd2999;		//60 us  (stands in for 10 ms)

	//FSM state numbers (same as in main.v)
	localparam [3:0] S_IDLE = 4'd2, S_PAUSE = 4'd8, S_SHIFT = 4'd7, S_SLIDE = 4'd9, S_GAMEOVER = 4'd6;

	localparam integer HOME_X = 78, HOME_Y = 56;

	reg CLOCK_50 = 1'b0;
	always #10 CLOCK_50 = ~CLOCK_50;				//50 MHz

	reg key0 = 1'b1;								//KEY[0] = reset (active low)

	wire [6:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
	wire [9:0] LEDR;
	wire [7:0] VGA_R, VGA_G, VGA_B;
	wire       VGA_HS, VGA_VS, VGA_BLANK_N, VGA_SYNC_N, VGA_CLK;

	main #(
		.TICK_COUNT        (TICK_T),
		.WAIT_1S_COUNT     (WAIT_T),
		.SLIDE_DELAY_COUNT (SLIDE_T)
	) dut (
		.CLOCK_50    (CLOCK_50),
		.PS2_CLK     (1'b1),
		.PS2_DAT     (1'b1),
		.SW          (10'b0),
		.KEY         ({3'b111, key0}),
		.HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2), .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5),
		.LEDR        (LEDR),
		.VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
		.VGA_HS(VGA_HS), .VGA_VS(VGA_VS),
		.VGA_BLANK_N(VGA_BLANK_N), .VGA_SYNC_N(VGA_SYNC_N), .VGA_CLK(VGA_CLK)
	);

	//---------------- a second, standalone jump_calc used by TEST 1 ----------------
	reg  [9:0] c_angle = 10'd90;
	reg  [9:0] c_dist  = 10'd0;
	wire [9:0] c_dx, c_dy;
	wire       c_side;

	jump_calc calc_chk (
		.clk     (CLOCK_50),
		.angle   (c_angle),
		.dist    (c_dist),
		.dx_mag  (c_dx),
		.dx_side (c_side),
		.dy_mag  (c_dy)
	);

	//---------------- bookkeeping ----------------
	integer errors = 0;
	integer checks = 0;

	task check;
		input        cond;
		input [8*80-1:0] msg;
		begin
			checks = checks + 1;
			if (cond) $display("   PASS  %0s", msg);
			else begin
				errors = errors + 1;
				$display("   FAIL  %0s   (time %0t)", msg, $time);
			end
		end
	endtask

	//---------------- key events (one clock wide, like key_detect) ----------------
	initial begin
		force dut.w_press       = 1'b0;
		force dut.s_press       = 1'b0;
		force dut.w_down        = 1'b0;
		force dut.s_down        = 1'b0;
		force dut.space_down    = 1'b0;
		force dut.space_press   = 1'b0;
		force dut.space_release = 1'b0;
	end

	task press_w;
		begin
			@(negedge CLOCK_50); force dut.w_press = 1'b1;
			@(negedge CLOCK_50); force dut.w_press = 1'b0;
			repeat (4) @(posedge CLOCK_50);
		end
	endtask

	task press_s;
		begin
			@(negedge CLOCK_50); force dut.s_press = 1'b1;
			@(negedge CLOCK_50); force dut.s_press = 1'b0;
			repeat (4) @(posedge CLOCK_50);
		end
	endtask

	//hold the space bar for `ticks` game ticks, then release it (= the jump)
	task jump;
		input integer ticks;
		begin
			@(negedge CLOCK_50); force dut.space_down = 1'b1; force dut.space_press = 1'b1;
			@(negedge CLOCK_50); force dut.space_press = 1'b0;
			repeat (ticks * (TICK_T + 1)) @(posedge CLOCK_50);
			@(negedge CLOCK_50); force dut.space_down = 1'b0; force dut.space_release = 1'b1;
			@(negedge CLOCK_50); force dut.space_release = 1'b0;
		end
	endtask

	task do_reset;
		begin
			key0 = 1'b0;
			repeat (5) @(posedge CLOCK_50);
			key0 = 1'b1;
			repeat (5) @(posedge CLOCK_50);
			wait (dut.state == S_IDLE);			//screen cleared and everything drawn
			repeat (5) @(posedge CLOCK_50);
		end
	endtask

	//---------------- slide monitor ----------------
	integer slide_steps = 0;		//number of slide steps executed
	integer rel_off     = 0;		//plat_x[cur_idx] - sprite_x measured at the landing
	integer rel_errors  = 0;		//times the platform drifted relative to the sprite while sliding
	reg     track       = 1'b0;
	integer px_i, sx_i;

	reg     watch_wait  = 1'b0;		//1 while the sprite should be standing still (the 1 s wait)
	integer wl_x = 0, wl_y = 0;		//where it landed
	integer wait_moves = 0;			//clocks in which the sprite was NOT where it landed

	always @(posedge CLOCK_50) begin
		if (watch_wait && (dut.sprite_x != wl_x || dut.sprite_y != wl_y))
			wait_moves = wait_moves + 1;
	end

	always @(posedge CLOCK_50) begin
		if (track && dut.state == S_SLIDE && dut.done)
			slide_steps = slide_steps + 1;
		if (track && dut.state == S_PAUSE && dut.sliding) begin
			px_i = dut.plat_x[dut.cur_idx];
			sx_i = dut.sprite_x;
			if (px_i - sx_i != rel_off) rel_errors = rel_errors + 1;
		end
	end

	//---------------- helpers ----------------
	real PI = 3.14159265358979;

	function integer rnd;			//round a real to the nearest integer (any sign)
		input real v;
		begin
			if (v < 0.0) rnd = -$rtoi(-v + 0.5);
			else         rnd = $rtoi(v + 0.5);
		end
	endfunction

	function integer dist_at;		//distances tried in TEST 1
		input integer idx;
		begin
			case (idx)
				0: dist_at = 1;
				1: dist_at = 5;
				2: dist_at = 10;
				3: dist_at = 30;
				4: dist_at = 40;
				5: dist_at = 100;
				default: dist_at = 200;
			endcase
		end
	endfunction

	function integer absi;
		input integer v;
		begin
			absi = (v < 0) ? -v : v;
		end
	endfunction

	function integer maxi;
		input integer a, b;
		begin
			maxi = (a > b) ? a : b;
		end
	endfunction

	//press S until the aim reaches `target` (only works downward from the current angle)
	task aim_down_to;
		input integer target;
		begin
			while (dut.angle > target) press_s;
		end
	endtask

	task aim_up_to;
		input integer target;
		begin
			while (dut.angle < target) press_w;
		end
	endtask

	//---------------- one jump: release the space bar, then watch landing, wait and slide-back ----------------
	//  exp_new_platform = 1: the jump lands on a different platform (old one must be deleted)
	//  exp_cur          = platform index the sprite must be standing on afterwards
	task run_jump;
		input integer hold_ticks;
		input integer exp_new_platform;
		input integer exp_cur;
		integer start_x, start_y;
		integer m_dist, m_angle;
		integer exp_dx, exp_dy, exp_x, exp_y;
		integer land_x, land_y;
		integer ang_before;
		integer steps_expected;
		realtime t_land, t_slide;
		integer wait_clks;
		begin
			start_x = dut.sprite_x;
			start_y = dut.sprite_y;
			track = 1'b0;

			jump(hold_ticks);

			//---- landing ----
			wait (dut.state == S_PAUSE && !dut.sliding);
			t_land  = $realtime;
			land_x  = dut.sprite_x;
			land_y  = dut.sprite_y;
			m_dist  = dut.move_dist;
			m_angle = dut.move_angle;

			exp_dx = rnd(m_dist * $cos(m_angle * PI / 180.0));		//negative = left
			exp_dy = rnd(m_dist * $sin(m_angle * PI / 180.0));		//positive = up
			exp_x  = start_x + exp_dx;
			exp_y  = start_y - exp_dy;

			$display("   jump: distance = %0d px, angle = %0d deg  ->  dx = %0d, dy = %0d (hardware jump_dx=%0d jump_dy=%0d side=%0d)",
				m_dist, m_angle, exp_dx, exp_dy, dut.jump_dx, dut.jump_dy, dut.jump_side);
			$display("   landed at (%0d,%0d)   expected (%0d,%0d)", land_x, land_y, exp_x, exp_y);

			check(absi(land_x - exp_x) <= 1,       "landing x = start + dist*cos(angle)  (+/-1 px)");
			check(absi(land_y - exp_y) <= 1,       "landing y = start - dist*sin(angle)  (+/-1 px)");
			check(dut.cur_idx == exp_cur,          "sprite is standing on the expected platform");

			rel_off = dut.plat_x[dut.cur_idx];
			rel_off = rel_off - land_x;					//platform offset relative to the sprite
			wl_x = land_x;
			wl_y = land_y;
			wait_moves = 0;
			watch_wait = 1'b1;
			slide_steps = 0;
			rel_errors  = 0;
			track = 1'b1;

			//---- angle is locked while the sprite is jumping / waiting ----
			ang_before = dut.angle;
			press_w; press_s; press_w;
			check(dut.angle == ang_before,         "W/S ignored while the sprite is in the air / waiting");

			//---- the sprite must not move during the wait ----
			wait (dut.sliding == 1'b1);
			watch_wait = 1'b0;
			t_slide   = $realtime;
			wait_clks = (t_slide - t_land) / 20.0;
			check(wait_moves == 0,                 "sprite did not move during the wait");
			$display("   waited %0d clocks before sliding (expected about %0d)", wait_clks, WAIT_T + 1);
			check(wait_clks >= WAIT_T + 1 && wait_clks <= WAIT_T + 30, "wait before the slide = WAIT_1S");

			//---- previous platform is deleted at the start of the slide (only for a NEW platform) ----
			if (exp_new_platform) begin
				check(dut.plat_w[0] == 0 && exp_cur == 1, "previous platform deleted (width 0)");
			end else begin
				check(dut.plat_w[0] != 0 && dut.plat_w[1] != 0, "no platform deleted (same platform)");
			end

			//---- slide back ----
			wait (dut.state == S_IDLE);
			track = 1'b0;
			steps_expected = maxi(absi(land_x - HOME_X), absi(land_y - HOME_Y));
			$display("   slide: %0d steps (expected %0d), now at (%0d,%0d)", slide_steps, steps_expected, dut.sprite_x, dut.sprite_y);

			check(dut.sprite_x == HOME_X && dut.sprite_y == HOME_Y, "sprite is back at the start position (78,56)");
			check(slide_steps == steps_expected,   "slide took max(|dx|,|dy|) one-pixel steps");
			check(rel_errors == 0,                 "platform stayed under the sprite during the whole slide");
			$display("   platform %0d is now at x = %0d (sprite x = %0d)", dut.cur_idx, dut.plat_x[dut.cur_idx], dut.sprite_x);
		end
	endtask

	//---------------- main test sequence ----------------
	integer exp_ang, n;
	integer ai, di, ca, cd, ix_dx, ix_dy, c_errors, c_checks;
	real    ex_dx_r, ex_dy_r;
	reg     bad;

	initial begin
		$display("");
		$display("================ tb_main ================");
		wait (dut.state == S_IDLE);					//power-on reset, screen clear, first draw
		repeat (10) @(posedge CLOCK_50);

		//==========================================================
		$display("");
		$display("TEST 1: jump trigonometry  (dx = dist*cos(angle), dy = dist*sin(angle), side 1 = left)");
		//==========================================================
		$display("   angle  dist |  hw dx  side  hw dy | exact dx  exact dy | result");
		c_errors = 0;
		c_checks = 0;
		for (ai = 0; ai < 27; ai = ai + 1) begin		//0, 6, 13 ... 83, 90, 97 ... 174, 180
			if (ai == 0)       ca = 0;
			else if (ai <= 12) ca = 6 + (ai - 1) * 7;
			else if (ai == 13) ca = 90;
			else if (ai <= 25) ca = 97 + (ai - 14) * 7;
			else               ca = 180;

			for (di = 0; di < 7; di = di + 1) begin
				cd = dist_at(di);
				c_angle = ca;
				c_dist  = cd;
				repeat (3) @(posedge CLOCK_50);			//jump_calc output is registered

				ex_dx_r = cd * $cos(ca * PI / 180.0);
				ex_dy_r = cd * $sin(ca * PI / 180.0);
				ix_dx = absi(rnd(ex_dx_r));
				ix_dy = rnd(ex_dy_r);

				bad = 1'b0;
				if (absi(c_dx - ix_dx) > 1) bad = 1'b1;
				if (absi(c_dy - ix_dy) > 1) bad = 1'b1;
				if (ca > 90 && c_side != 1'b1) bad = 1'b1;
				if (ca < 90 && c_side != 1'b0) bad = 1'b1;

				c_checks = c_checks + 1;
				if (bad) c_errors = c_errors + 1;
				$display("   %5d  %4d | %5d  %4d  %5d | %8d  %8d | %0s",
					ca, cd, c_dx, c_side, c_dy, ix_dx, ix_dy, bad ? "FAIL" : "ok");
			end
		end
		checks = checks + c_checks;
		errors = errors + c_errors;
		if (c_errors == 0) $display("   jump_calc: all %0d trig checks passed", c_checks);
		else               $display("   jump_calc: %0d of %0d trig checks FAILED", c_errors, c_checks);

		//==========================================================
		$display("");
		$display("TEST 2: angle aiming (W = +7 deg, S = -7 deg, limits 0..180)");
		//==========================================================
		check(dut.angle == 90,                    "angle starts at 90 (straight up)");

		exp_ang = 90;
		for (n = 0; n < 14; n = n + 1) begin		//14 presses: 97,104,...,174,180,180
			press_w;
			exp_ang = (exp_ang + 7 > 180) ? 180 : exp_ang + 7;
			$display("   W press %0d -> angle %0d (expected %0d)", n + 1, dut.angle, exp_ang);
			checks = checks + 1;
			if (dut.angle != exp_ang) begin errors = errors + 1; $display("   FAIL  angle after W press"); end
		end
		check(dut.angle == 180,                    "angle stops at 180 (no wrap past the limit)");

		for (n = 0; n < 28; n = n + 1) begin		//28 presses: 173 ... 5, 0, 0, ...
			press_s;
			exp_ang = (exp_ang < 7) ? 0 : exp_ang - 7;
			if (n < 3 || n > 23) $display("   S press %0d -> angle %0d (expected %0d)", n + 1, dut.angle, exp_ang);
			checks = checks + 1;
			if (dut.angle != exp_ang) begin errors = errors + 1; $display("   FAIL  angle after S press (%0d)", n + 1); end
		end
		check(dut.angle == 0,                      "angle stops at 0 (no wrap below 0)");

		//angle must not change while the space bar is held
		exp_ang = dut.angle;
		@(negedge CLOCK_50); force dut.space_down = 1'b1;
		repeat (3) @(posedge CLOCK_50);
		press_w; press_w;
		check(dut.angle == exp_ang,                "W ignored while the space bar is held");
		press_s;
		check(dut.angle == exp_ang,                "S ignored while the space bar is held");
		@(negedge CLOCK_50); force dut.space_down = 1'b0;
		repeat (3) @(posedge CLOCK_50);
		press_w;
		check(dut.angle == exp_ang + 7,            "W works again after the space bar is let go");

		//==========================================================
		$display("");
		$display("TEST 3: jump at 0 degrees (flat, to the right)");
		//==========================================================
		do_reset;
		aim_down_to(0);
		check(dut.angle == 0,                      "aimed at 0 degrees");
		run_jump(29, 1, 1);							//hold ~30 ticks = ~30 px -> platform 1
		check(dut.plat_x[1] == 106 - 30 || dut.plat_x[1] == 106 - 29 || dut.plat_x[1] == 106 - 31,
		                                           "platform 1 slid left together with the sprite");
		check({dut.score_tens, dut.score_ones} == 8'h01, "score = 1");

		//==========================================================
		$display("");
		$display("TEST 4: jump at 48 degrees (up and to the right)");
		//==========================================================
		do_reset;
		aim_down_to(48);
		check(dut.angle == 48,                     "aimed at 48 degrees");
		run_jump(39, 1, 1);							//~40 px at 48 deg: dx ~27, dy ~30
		check({dut.score_tens, dut.score_ones} == 8'h01, "score = 1");

		//==========================================================
		$display("");
		$display("TEST 5: jump at 132 degrees (up and to the LEFT, same platform)");
		//==========================================================
		do_reset;
		aim_up_to(132);
		check(dut.angle == 132,                    "aimed at 132 degrees");
		run_jump(7, 0, 0);							//~8 px: dx ~ -5, dy ~ 6, still over platform 0
		check(dut.plat_x[1] == 106,                "platform 1 did not move");
		check({dut.score_tens, dut.score_ones} == 8'h00, "score still 0 (same platform)");

		//==========================================================
		$display("");
		$display("=========================================");
		if (errors == 0) $display("ALL %0d CHECKS PASSED", checks);
		else             $display("%0d CHECK(S) FAILED out of %0d", errors, checks);
		$display("=========================================");
		$display("");
`ifdef BATCH
		$finish;
`else
		$stop;
`endif
	end

	//---------------- watchdog ----------------
	initial begin
		#2000000000;								//2 s of simulated time
		$display("TIMEOUT: simulation did not finish (state = %0d)", dut.state);
`ifdef BATCH
		$finish;
`else
		$stop;
`endif
	end

endmodule

// -----------------------------------------------------------------------------
// Simulation stand-ins for the two Intel megafunctions used by the VGA adapter.
// (Only used in simulation; they are NOT part of the design that is compiled for the FPGA.)
// -----------------------------------------------------------------------------
`ifdef USE_MEGAFUNCTION_STANDINS

//dual-port video memory: written on clock0 (50 MHz), read on clock1 (25 MHz). Starts out white.
module altsyncram (
	wren_a, wren_b, clock0, clock1, clocken0, clocken1,
	address_a, address_b, data_a, q_b
);
	parameter width_a = 9;
	parameter width_b = 9;
	parameter widthad_a = 15;
	parameter widthad_b = 15;
	parameter numwords_a = 19200;
	parameter numwords_b = 19200;
	parameter intended_device_family = "Cyclone V";
	parameter operation_mode = "DUAL_PORT";
	parameter outdata_reg_b = "CLOCK1";
	parameter address_reg_b = "CLOCK1";
	parameter clock_enable_input_a = "BYPASS";
	parameter clock_enable_input_b = "BYPASS";
	parameter clock_enable_output_b = "BYPASS";
	parameter power_up_uninitialized = "FALSE";
	parameter init_file = "";

	input  wire wren_a, wren_b, clock0, clock1, clocken0, clocken1;
	input  wire [widthad_a-1:0] address_a;
	input  wire [widthad_b-1:0] address_b;
	input  wire [width_a-1:0]   data_a;
	output reg  [width_b-1:0]   q_b;

	reg [width_a-1:0] mem [0:numwords_a-1];
	integer i;
	initial begin
		for (i = 0; i < numwords_a; i = i + 1) mem[i] = {width_a{1'b1}};	//white background
		q_b = {width_b{1'b1}};
	end

	always @(posedge clock0)
		if (wren_a && address_a < numwords_a) mem[address_a] <= data_a;

	always @(posedge clock1)
		if (address_b < numwords_b) q_b <= mem[address_b];
endmodule

//50 MHz -> 25 MHz clock
module altpll (inclk, clk);
	parameter operation_mode = "NORMAL";
	parameter intended_device_family = "Cyclone II";
	parameter lpm_type = "altpll";
	parameter pll_type = "FAST";
	parameter inclk0_input_frequency = 20000;
	parameter primary_clock = "INCLK0";
	parameter compensate_clock = "CLK0";
	parameter clk0_phase_shift = "0";
	parameter clk0_divide_by = 2;
	parameter clk0_multiply_by = 1;
	parameter clk0_duty_cycle = 50;

	input  wire [1:0] inclk;
	output wire [5:0] clk;

	reg half = 1'b0;
	always @(posedge inclk[0]) half <= ~half;
	assign clk = {5'b00000, half};
endmodule

`endif

// -----------------------------------------------------------------------------
// Waveform: paste into the ModelSim transcript (or save as wave.do) once the simulation is loaded
// (in NativeLink, after the run finishes at the $stop):
//
//   add wave -divider {keys}
//   add wave /tb_main/dut/w_press /tb_main/dut/s_press /tb_main/dut/space_down /tb_main/dut/space_release
//   add wave -divider {aim and jump}
//   add wave -radix unsigned /tb_main/dut/angle /tb_main/dut/hold_count /tb_main/dut/move_dist /tb_main/dut/move_angle
//   add wave -radix unsigned /tb_main/dut/jump_dx /tb_main/dut/jump_dy
//   add wave /tb_main/dut/jump_side
//   add wave -divider {FSM  2=IDLE 3=ERASE 4=ERASE_WAIT 0/1=DRAW 8=PAUSE 7=SHIFT 9=SLIDE 6=GAMEOVER}
//   add wave -radix unsigned /tb_main/dut/state
//   add wave /tb_main/dut/landed /tb_main/dut/sliding /tb_main/dut/pending_shift
//   add wave -divider {sprite and platforms}
//   add wave -radix unsigned /tb_main/dut/sprite_x /tb_main/dut/sprite_y /tb_main/dut/cur_idx
//   add wave -radix decimal  /tb_main/dut/plat_x
//   add wave -radix unsigned /tb_main/dut/plat_w
//   add wave -divider {TEST 1 (jump_calc)}
//   add wave -radix unsigned /tb_main/c_angle /tb_main/c_dist /tb_main/c_dx /tb_main/c_dy
//   add wave /tb_main/c_side
//   wave zoom full
//
// To re-run from the start:   restart -force ; run -all
// -----------------------------------------------------------------------------
