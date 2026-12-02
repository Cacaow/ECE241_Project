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
