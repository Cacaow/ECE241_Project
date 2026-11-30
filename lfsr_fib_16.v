// 16-bit Fibonacci LFSR, taps 16,14,13,11 (maximal length: 65,535 states). The seed must not be all zeros.
module lfsr_fib_16 #(parameter INITIAL_SEED = 16'hBEEF) (
	input  wire        reset,		// ACTIVE-HIGH (main connects .reset(!resetn))
	input  wire        clk,
	output reg  [15:0] seed
);

	wire next_bit;
	assign next_bit = ((seed[15] ^ seed[13]) ^ seed[12]) ^ seed[10];

	always @(posedge clk) begin
		if (reset) begin
			seed <= INITIAL_SEED;
		end else begin
			seed <= {seed[14:0], next_bit};
		end
	end

endmodule
