// shift = floor(row * SLANT / h)  for row < h  (so shift is 0 .. SLANT-1), and 0 when h == 0.
//
// This replaces the expression "(row * SLANT) / h" in main.v and draw_platform.v. Dividing by a signal is
// a big, slow circuit in an FPGA (and with an 'integer' parameter in the expression it is even built 32 bits
// wide). Because the answer is always a small number, it is the same as counting how many of
// h, 2h, 3h, ... (SLANT-1)h fit into row*SLANT, which is a handful of comparators.
// (Checked against the real division for every SLANT 2..9, h 1..255 and row 0..h-1: identical.)
module slant_shift #(
	parameter integer SLANT = 6
) (
	input  wire [7:0] row,
	input  wire [7:0] h,
	output reg  [3:0] shift
);
	integer k;
	reg [15:0] row_s;		// row * SLANT
	reg [15:0] k_h;			// k * h

	always @(*) begin
		row_s = row * SLANT;
		shift = 4'd0;
		if (h != 8'd0) begin
			for (k = 1; k < SLANT; k = k + 1) begin
				k_h = k * h;
				if (row_s >= k_h)
					shift = shift + 4'd1;
			end
		end
	end
endmodule
