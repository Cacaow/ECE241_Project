`timescale 1ns / 1ps
`default_nettype none

// Draws a filled, slanted platform and its filled projection to the bottom
// of the 160 x 120 screen. The platform below can occlude the projection.
module draw_platform #(
    parameter integer SLANT_X = 6
) (
    input wire clk,
    input wire resetn,
    input wire start,
    input wire signed [9:0] px,
    input wire signed [9:0] py,
    input wire [7:0] w,
    input wire [7:0] h,
    input wire [8:0] top_color,
    input wire [8:0] side_color,
    input wire occlude,
    input wire signed [9:0] below_px,
    input wire signed [9:0] below_py,
    input wire [7:0] below_w,
    input wire [7:0] below_h,
    output reg [7:0] x,
    output reg [6:0] y,
    output reg [8:0] color,
    output reg plot,
    output reg done
);
    localparam signed [11:0] SCREEN_BOTTOM = 12'sd119;

    reg busy;
    reg signed [11:0] rx, ry;
    reg signed [11:0] lower_x, lower_y;
    reg [7:0] rw, rh, lower_w, lower_h;
    reg [8:0] top_c, side_c;
    reg clip_lower;
    reg [7:0] row;
    reg signed [11:0] cur_y, cur_x;

    wire signed [11:0] shape_bottom = ry + $signed({4'b0000, rh});
    wire signed [11:0] side_left = rx + SLANT_X;
    wire signed [11:0] top_shift = (rh != 0) ? ((row * SLANT_X) / rh) : 12'sd0;
    wire signed [11:0] top_left = rx + top_shift;

    // In the platform's height, draw the slanted top plus its narrow wedge.
    // Below it, extend the filled block from the original x to the shifted edge.
    wire signed [11:0] row_left = rx;
    wire signed [11:0] row_right = (cur_y < shape_bottom)
                                 ? top_left + $signed({4'b0000, rw})
                                 : side_left + $signed({4'b0000, rw});

    wire signed [11:0] below_bottom = lower_y + $signed({4'b0000, lower_h});
    wire [7:0] below_row = cur_y - lower_y;
    wire signed [11:0] below_shift = (lower_h != 0) ? ((below_row * SLANT_X) / lower_h) : 12'sd0;
    wire signed [11:0] below_left = lower_x + below_shift;
    wire below_top_pixel = clip_lower && (lower_w != 0) && (lower_h != 0)
                        && (cur_y >= lower_y) && (cur_y < below_bottom)
                        && (cur_x >= below_left)
                        && (cur_x < below_left + $signed({4'b0000, lower_w}));

    wire signed [11:0] depth_below_face = cur_y - shape_bottom;
    // One RGB step immediately below the top face, then one more every 8 rows.
    wire [3:0] shade_amount = (cur_y < shape_bottom) ? 4'd1
                            : (depth_below_face >= 12'sd48) ? 4'd7
                            : 4'd1 + depth_below_face[11:3];

    wire current_row_top = (cur_y < shape_bottom) && (cur_x >= top_left);
    wire pixel_in_screen = (cur_x >= 0) && (cur_x < 160)
                        && (cur_y >= 0) && (cur_y <= SCREEN_BOTTOM);

    function [8:0] brighten;
        input [8:0] base;
        input [3:0] amount;
        reg [3:0] r, g, b;
        begin
            r = base[8:6] + amount;
            g = base[5:3] + amount;
            b = base[2:0] + amount;
            if (r > 7) r = 7;
            if (g > 7) g = 7;
            if (b > 7) b = 7;
            brighten = {r[2:0], g[2:0], b[2:0]};
        end
    endfunction

    always @(posedge clk) begin
        if (!resetn) begin
            busy <= 1'b0;
            plot <= 1'b0;
            done <= 1'b0;
            x <= 8'd0;
            y <= 7'd0;
            color <= 9'd0;
            row <= 8'd0;
            cur_x <= 12'sd0;
            cur_y <= 12'sd0;
            rx <= 12'sd0;
            ry <= 12'sd0;
            rw <= 8'd0;
            rh <= 8'd0;
            top_c <= 9'd0;
            side_c <= 9'd0;
            lower_x <= 12'sd0;
            lower_y <= 12'sd0;
            lower_w <= 8'd0;
            lower_h <= 8'd0;
            clip_lower <= 1'b0;
        end else begin
            plot <= 1'b0;
            done <= 1'b0;

            if (start && !busy) begin
                rx <= {{2{px[9]}}, px};
                ry <= {{2{py[9]}}, py};
                rw <= w;
                rh <= h;
                top_c <= top_color;
                side_c <= side_color;
                lower_x <= {{2{below_px[9]}}, below_px};
                lower_y <= {{2{below_py[9]}}, below_py};
                lower_w <= below_w;
                lower_h <= below_h;
                clip_lower <= occlude;
                row <= 8'd0;
                cur_y <= {{2{py[9]}}, py};
                cur_x <= {{2{px[9]}}, px};
                if ((w == 0) || (h == 0) || (py > 10'sd119)) begin
                    busy <= 1'b0;
                    done <= 1'b1;
                end else begin
                    busy <= 1'b1;
                end
            end else if (busy) begin
                x <= cur_x[7:0];
                y <= cur_y[6:0];
                color <= current_row_top ? top_c : brighten(side_c, shade_amount);
                plot <= pixel_in_screen
                     && (cur_x >= row_left) && (cur_x < row_right)
                     && !( !current_row_top && below_top_pixel );

                if (cur_x + 12'sd1 >= row_right) begin
                    if (cur_y >= SCREEN_BOTTOM) begin
                        busy <= 1'b0;
                        done <= 1'b1;
                    end else begin
                        cur_y <= cur_y + 12'sd1;
                        row <= row + 1'b1;
                        cur_x <= rx;
                    end
                end else begin
                    cur_x <= cur_x + 12'sd1;
                end
            end
        end
    end
endmodule

`default_nettype wire
