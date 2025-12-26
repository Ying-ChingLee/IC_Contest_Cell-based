module LCD_CTRL(clk, reset, cmd, cmd_valid, IROM_Q, IROM_rd, IROM_A, IRAM_valid, IRAM_D, IRAM_A, busy, done);
input clk;
input reset;
input [3:0] cmd;
input cmd_valid;
input [7:0] IROM_Q;
output IROM_rd;
output [5:0] IROM_A;
output IRAM_valid;
output [7:0] IRAM_D;
output [5:0] IRAM_A;
output busy;
output done;

  
  localparam S_IDLE     = 3'd0;
  localparam S_RD_IROM  = 3'd1;
  localparam S_EXEC     = 3'd2;
  localparam S_WR_IRAM  = 3'd3;
  localparam S_DONE     = 3'd4;

  
  reg [7:0] image_buffer [0:63];
  reg [2:0] current_X, current_Y;
  reg [6:0] cnt;
  reg [2:0] state, next_state;

  
  assign IROM_rd    = (state == S_RD_IROM) ? 1'b1 : 1'b0;
  assign IROM_A     = (state == S_RD_IROM) ? cnt : 7'd0;
  assign IRAM_valid = (state == S_WR_IRAM) ? 1'b1 : 1'b0;
  assign IRAM_D     = (state == S_WR_IRAM) ? image_buffer[cnt] : 8'd0;
  assign IRAM_A     = (state == S_WR_IRAM) ? cnt : 7'd0;
  assign busy       = (state != S_IDLE);
  assign done       = (state == S_DONE);

  
  wire [5:0] idx0 = (current_Y << 3) + current_X;       
  wire [5:0] idx1 = idx0 + 1;                           
  wire [5:0] idx2 = idx0 + 8;                           
  wire [5:0] idx3 = idx0 + 9;                           

  wire [7:0] val0 = image_buffer[idx0];
  wire [7:0] val1 = image_buffer[idx1];
  wire [7:0] val2 = image_buffer[idx2];
  wire [7:0] val3 = image_buffer[idx3];

 
  wire [9:0] sum = val0 + val1 + val2 + val3;
  wire [7:0] avg_val = sum[9:2];

  
  wire [7:0] max_temp1 = (val0 > val1) ? val0 : val1;
  wire [7:0] max_temp2 = (val2 > val3) ? val2 : val3;
  wire [7:0] max_val   = (max_temp1 > max_temp2) ? max_temp1 : max_temp2;

  
  wire [7:0] min_temp1 = (val0 < val1) ? val0 : val1;
  wire [7:0] min_temp2 = (val2 < val3) ? val2 : val3;
  wire [7:0] min_val   = (min_temp1 < min_temp2) ? min_temp1 : min_temp2;

  
  always @(posedge clk or posedge reset) begin
    if(reset) begin
      state <= S_RD_IROM; 
      cnt <= 0;
      current_X <= 3;
      current_Y <= 3;
    end
    else begin
      state <= next_state;

      
      if(state == S_RD_IROM) begin
       
          if (cnt < 64) begin
              image_buffer[cnt] <= IROM_Q;
              cnt <= cnt + 1;
          end
      end
      else if(state == S_IDLE) begin
          cnt <= 0;
      end
      else if(state == S_EXEC) begin
          case(cmd)
            
            4'd1: if (current_Y > 0) current_Y <= current_Y - 1; // Shift Up
            4'd2: if (current_Y < 6) current_Y <= current_Y + 1; // Shift Down
            4'd3: if (current_X > 0) current_X <= current_X - 1; // Shift Left
            4'd4: if (current_X < 6) current_X <= current_X + 1; // Shift Right

            
            4'd5: begin // Max
                image_buffer[idx0] <= max_val; image_buffer[idx1] <= max_val;
                image_buffer[idx2] <= max_val; image_buffer[idx3] <= max_val;
            end
            4'd6: begin // Min
                image_buffer[idx0] <= min_val; image_buffer[idx1] <= min_val;
                image_buffer[idx2] <= min_val; image_buffer[idx3] <= min_val;
            end
            4'd7: begin // Average
                image_buffer[idx0] <= avg_val; image_buffer[idx1] <= avg_val;
                image_buffer[idx2] <= avg_val; image_buffer[idx3] <= avg_val;
            end

            
            4'd8: begin // Counter-Clockwise
                image_buffer[idx0] <= val1; image_buffer[idx1] <= val3;
                image_buffer[idx2] <= val0; image_buffer[idx3] <= val2;
            end
            4'd9: begin // Clockwise
                image_buffer[idx0] <= val2; image_buffer[idx1] <= val0;
                image_buffer[idx2] <= val3; image_buffer[idx3] <= val1;
            end
            4'd10: begin // Mirror X
                image_buffer[idx0] <= val2; image_buffer[idx1] <= val3;
                image_buffer[idx2] <= val0; image_buffer[idx3] <= val1;
            end
            4'd11: begin // Mirror Y
                image_buffer[idx0] <= val1; image_buffer[idx1] <= val0;
                image_buffer[idx2] <= val3; image_buffer[idx3] <= val2;
            end
          endcase
      end
      else if(state == S_WR_IRAM) begin
          if (cnt < 64) cnt <= cnt + 1;
      end
    end
  end

  always @(*) begin
    next_state = state;
    case(state)
      S_RD_IROM: begin
        if (cnt == 64) next_state = S_IDLE;
        else              next_state = S_RD_IROM;
      end
      S_IDLE: begin
        if (cmd_valid) next_state = (cmd == 4'h0) ? S_WR_IRAM : S_EXEC;
        else           next_state = S_IDLE;
      end
      S_EXEC: begin
        next_state = S_IDLE;
      end
      S_WR_IRAM: begin
        if (cnt == 7'd63) next_state = S_DONE;
        else              next_state = S_WR_IRAM;
      end
      S_DONE: begin
        next_state = S_IDLE;
      end
      default: next_state = S_IDLE;
    endcase
  end

endmodule
