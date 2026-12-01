`timescale 1ns / 1ps
`default_nettype none

// Draws the charge bar: a vertical meter that fills from the bottom as the jump charges.
// It is repainted in ONE pass (border, fill and empty part, every pixel gets its final colour), so there is
// no separate erase step and no flicker. A pass is 5 x 52 = 260 pixels, about 5 us.
//
//   BAR_X..BAR_X+BAR_W-1   BAR_Y..BAR_Y+BAR_H-1        (default: x 2..6, y 20..71; the HUD above ends at y = 14)
//   outer border, 1 pixel, dark blue (same blue as the HUD border)
//   inside 3 x 50 pixels: filled from the bottom with level/2 pixels (level 100 = full), the rest white
//   fill colour changes with the charge: green, then yellow, then red
//
// level: the charge 0..100 (hold_count). It is copied when 'start' is accepted, so it cannot change mid-draw.
module draw_charge_bar #(
    parameter [7:0] BAR_X = 8'd2,     // left edge of the border
    parameter [6:0] BAR_Y = 7'd20,    // top edge of the border
    parameter [7:0] BAR_W = 8'd5,     // outer width  = border + 3 inside + border
    parameter [7:0] BAR_H = 8'd52     // outer height = border + 50 inside + border (50 = 100 / 2)
) (
    input  wire       clk,
    input  wire       resetn,
    input  wire       start,
    input  wire [6:0] level,          // 0..100
    output reg  [7:0] x,
    output reg  [6:0] y,
    output reg  [8:0] color,
    output reg        plot,
    output reg        done
);
    localparam [8:0] BORDER    = 9'b000_000_100;   // dark blue
    localparam [8:0] EMPTY     = 9'b111_111_111;   // white (the background)
    localparam [8:0] FILL_LOW  = 9'b000_110_000;   // green
    localparam [8:0] FILL_MID  = 9'b110_110_000;   // yellow
    localparam [8:0] FILL_HIGH = 9'b110_000_000;   // red

    reg       busy;
    reg [7:0] px;                     // 0 .. BAR_W-1
    reg [7:0] py;                     // 0 .. BAR_H-1
    reg [6:0] lvl;                    // copy of level for this pass

    wire [6:0] fill_h    = lvl >> 1;                              // fill height in pixels: 0 .. 50
    wire [7:0] inner_row = (BAR_H - 8'd2) - py;                   // 0 = bottom row of the inside (only used inside the border)

    wire is_border = (px == 8'd0) || (px == BAR_W - 8'd1) || (py == 8'd0) || (py == BAR_H - 8'd1);
    wire [8:0] fill_color = (fill_h < 7'd17) ? FILL_LOW : (fill_h < 7'd34) ? FILL_MID : FILL_HIGH;
    wire [8:0] pixel_color = is_border ? BORDER : ({1'b0, fill_h} > inner_row) ? fill_color : EMPTY;

    always @(posedge clk) begin
        if (!resetn) begin
            busy  <= 1'b0;
            plot  <= 1'b0;
            done  <= 1'b0;
            px    <= 8'd0;
            py    <= 8'd0;
            lvl   <= 7'd0;
            x     <= 8'd0;
            y     <= 7'd0;
            color <= 9'd0;
        end else begin
            done <= 1'b0;
            if (start && !busy) begin
                busy <= 1'b1;
                px   <= 8'd0;
                py   <= 8'd0;
                lvl  <= level;
            end else if (busy) begin
                x     <= BAR_X + px;
                y     <= BAR_Y + py[6:0];
                color <= pixel_color;
                plot  <= 1'b1;
                if (px == BAR_W - 8'd1) begin
                    px <= 8'd0;
                    if (py == BAR_H - 8'd1) begin
                        busy <= 1'b0;
                        done <= 1'b1;
                    end else
                        py <= py + 8'd1;
                end else
                    px <= px + 8'd1;
            end else
                plot <= 1'b0;
        end
    end
endmodule

`default_nettype wire
