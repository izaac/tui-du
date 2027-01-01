with Ada.Characters.Latin_1;
with Du_Calc;
with Fuzz_Support;

procedure Fuzz_Du_Calc is
   package Latin_1 renames Ada.Characters.Latin_1;

   use type Du_Calc.Format_Kind;
   use type Du_Calc.Shade_Level;

   Data : String (1 .. Fuzz_Support.Max_Input) := [others => ' '];
   Len  : Natural;
   Pos  : Natural := 1;

   function Byte return Natural;
   function Nat_From_Bytes return Natural;
   function Bounded (Limit : Natural) return Natural;
   function Size_From_Bytes return Du_Calc.Size_Value;
   function Signed_From_Bytes return Long_Long_Integer;
   function Bool_From_Bytes return Boolean;
   function Format_From_Bytes return Du_Calc.Format_Kind;

   procedure Check_Parse_Size (S : String);
   procedure Check_Parse_Format (S : String);
   procedure Check_Text (First, Last : Natural);
   procedure Check_Size_Ops;
   procedure Check_Depth_Funcs;
   procedure Check_Layout;
   procedure Check_Nats;

   function Byte return Natural is
      B : Natural := 0;
   begin
      if Len = 0 then
         return 0;
      end if;
      if Pos > Len then
         Pos := 1;
      end if;
      B := Character'Pos (Data (Pos));
      Pos := Pos + 1;
      return B;
   end Byte;

   function Nat_From_Bytes return Natural is
      V       : Long_Long_Integer := 0;
      Modulus : constant Long_Long_Integer :=
        Long_Long_Integer (Natural'Last) + 1;
   begin
      for K in 1 .. 4 loop
         V := V * 256 + Long_Long_Integer (Byte);
      end loop;
      return Natural (V mod Modulus);
   end Nat_From_Bytes;

   function Bounded (Limit : Natural) return Natural is
   begin
      return Natural
        (Long_Long_Integer (Nat_From_Bytes)
         mod (Long_Long_Integer (Limit) + 1));
   end Bounded;

   function Size_From_Bytes return Du_Calc.Size_Value is
      V : Long_Long_Integer := 0;
      C : constant Natural := Byte;
   begin
      for K in 1 .. 7 loop
         V := V * 256 + Long_Long_Integer (Byte);
      end loop;
      case C mod 12 is
         when 0 =>
            return 0;
         when 1 =>
            return 1;
         when 2 =>
            return 2;
         when 3 =>
            return 1_000;
         when 4 =>
            return 1_024;
         when 5 =>
            return Du_Calc.Max_Size;
         when 6 =>
            return Du_Calc.Max_Size - 1;
         when 7 =>
            return Du_Calc.Max_Size / 2;
         when 8 =>
            return Du_Calc.Max_Size / 512;
         when 9 =>
            return Du_Calc.Max_Size / 512 + 1;
         when 10 =>
            return Du_Calc.Size_Value (V);
         when others =>
            return Du_Calc.Size_Value (V / 2);
      end case;
   end Size_From_Bytes;

   function Signed_From_Bytes return Long_Long_Integer is
      C   : constant Natural := Byte;
      Mag : Long_Long_Integer := 0;
   begin
      for K in 1 .. 7 loop
         Mag := Mag * 256 + Long_Long_Integer (Byte);
      end loop;
      case C mod 10 is
         when 0 =>
            return 0;
         when 1 =>
            return -1;
         when 2 =>
            return Long_Long_Integer'Last;
         when 3 =>
            return Long_Long_Integer'First;
         when 4 =>
            return 1;
         when 5 =>
            return Du_Calc.Max_Size;
         when 6 =>
            return Du_Calc.Max_Size / 512;
         when 7 =>
            return Du_Calc.Max_Size / 512 + 1;
         when 8 =>
            return -Mag;
         when others =>
            return Mag;
      end case;
   end Signed_From_Bytes;

   function Bool_From_Bytes return Boolean is
   begin
      return Byte mod 2 = 1;
   end Bool_From_Bytes;

   function Format_From_Bytes return Du_Calc.Format_Kind is
      Count : constant :=
        Du_Calc.Format_Kind'Pos (Du_Calc.Format_Kind'Last) + 1;
   begin
      return Du_Calc.Format_Kind'Val (Byte mod Count);
   end Format_From_Bytes;

   procedure Check_Parse_Size (S : String) is
      V  : Du_Calc.Size_Value := 1;
      Ok : Boolean := True;
   begin
      Du_Calc.Parse_Size (S, V, Ok);
      if not Ok and then V /= 0 then
         Fuzz_Support.Fail ("Parse_Size not Ok left nonzero value");
      end if;
   end Check_Parse_Size;

   procedure Check_Parse_Format (S : String) is
      F  : Du_Calc.Format_Kind := Du_Calc.Auto;
      Ok : Boolean := True;
   begin
      Du_Calc.Parse_Format (S, F, Ok);
      if not Ok and then F /= Du_Calc.Auto then
         Fuzz_Support.Fail ("Parse_Format not Ok left Fmt non-Auto");
      end if;
   end Check_Parse_Format;

   procedure Check_Text (First, Last : Natural) is
      Max_Chunk : constant := 64;
      S : String (1 .. Max_Chunk) := [others => ' '];
      A : constant Natural := First;
      B : Natural := Last;
      N : Natural := 0;
   begin
      if A <= B and then B <= Len and then Data (B) = Latin_1.CR then
         B := B - 1;
      end if;
      if A <= B and then B <= Len then
         N := Natural'Min (B - A + 1, Max_Chunk);
         S (1 .. N) := Data (A .. A + N - 1);
      end if;
      Check_Parse_Size (S (1 .. N));
      Check_Parse_Format (S (1 .. N));
   end Check_Text;

   procedure Check_Size_Ops is
      A           : constant Du_Calc.Size_Value := Size_From_Bytes;
      B           : constant Du_Calc.Size_Value := Size_From_Bytes;
      Total       : constant Du_Calc.Size_Value := Size_From_Bytes;
      Cap         : constant Natural := Bounded (Du_Calc.Max_Capacity);
      Apparent    : constant Boolean := Bool_From_Bytes;
      Filecount   : constant Boolean := Bool_From_Bytes;
      Is_Regular  : constant Boolean := Bool_From_Bytes;
      Is_Top      : constant Boolean := Bool_From_Bytes;
      Stat_Size   : constant Long_Long_Integer := Signed_From_Bytes;
      Stat_Blocks : constant Long_Long_Integer := Signed_From_Bytes;
      Blocks      : constant Long_Long_Integer := Signed_From_Bytes;
      Buf         : Du_Calc.Text_Buffer;
   begin
      declare
         Res      : constant Du_Calc.Size_Value :=
           Du_Calc.Add_Saturating (A, B);
         Expected : Du_Calc.Size_Value;
      begin
         if A <= Du_Calc.Max_Size - B then
            Expected := A + B;
         else
            Expected := Du_Calc.Max_Size;
         end if;
         if Res /= Expected or else Res < A or else Res < B then
            Fuzz_Support.Fail ("Add_Saturating mismatch");
         end if;
      end;

      declare
         Res      : constant Du_Calc.Size_Value :=
           Du_Calc.Block_Bytes (Blocks);
         Expected : Du_Calc.Size_Value;
      begin
         if Blocks <= 0 then
            Expected := 0;
         elsif Blocks <= Du_Calc.Max_Size / 512 then
            Expected := Du_Calc.Size_Value (Blocks * 512);
         else
            Expected := Du_Calc.Max_Size;
         end if;
         if Res /= Expected then
            Fuzz_Support.Fail ("Block_Bytes mismatch");
         end if;
      end;

      declare
         Res      : constant Du_Calc.Size_Value :=
           Du_Calc.Dir_Cost
             (Apparent, Filecount, Stat_Size, Stat_Blocks);
         Expected : Du_Calc.Size_Value;
      begin
         if Filecount then
            Expected := 0;
         elsif Apparent then
            if Stat_Size < 0 then
               Expected := 0;
            else
               Expected := Du_Calc.Size_Value (Stat_Size);
            end if;
         else
            Expected := Du_Calc.Block_Bytes (Stat_Blocks);
         end if;
         if Res /= Expected then
            Fuzz_Support.Fail ("Dir_Cost mismatch");
         end if;
      end;

      declare
         Res      : constant Du_Calc.Size_Value :=
           Du_Calc.Non_Dir_Cost
             (Apparent, Filecount, Is_Regular, Is_Top,
              Stat_Size, Stat_Blocks);
         Step     : constant Du_Calc.Size_Value :=
           Du_Calc.Filecount_Step (Is_Regular, Is_Top);
         Expected : Du_Calc.Size_Value;
      begin
         if Filecount then
            Expected := Step;
         elsif Apparent then
            if Stat_Size < 0 then
               Expected := 0;
            else
               Expected := Du_Calc.Size_Value (Stat_Size);
            end if;
         else
            Expected := Du_Calc.Block_Bytes (Stat_Blocks);
         end if;
         if Res /= Expected then
            Fuzz_Support.Fail ("Non_Dir_Cost mismatch");
         end if;
         if Is_Regular and then not Is_Top then
            if Step /= 1 then
               Fuzz_Support.Fail ("Filecount_Step should be 1");
            end if;
         elsif Step /= 0 then
            Fuzz_Support.Fail ("Filecount_Step should be 0");
         end if;
      end;

      if Du_Calc.Percent_Rounded (A, B) > 100 then
         Fuzz_Support.Fail ("Percent_Rounded above 100");
      end if;
      if Du_Calc.Bar_Solid (A, Total, Cap) > Cap then
         Fuzz_Support.Fail ("Bar_Solid above capacity");
      end if;
      for F in Du_Calc.Format_Kind loop
         Du_Calc.Format_Size (A, F, Buf);
         if Buf.Len not in 1 .. Du_Calc.Max_Text then
            Fuzz_Support.Fail ("Format_Size Len out of range");
         end if;
      end loop;
      declare
         F : constant Du_Calc.Format_Kind := Format_From_Bytes;
      begin
         Du_Calc.Format_Size (B, F, Buf);
         if Buf.Len not in 1 .. Du_Calc.Max_Text then
            Fuzz_Support.Fail ("Format_Size Len out of range");
         end if;
      end;
   end Check_Size_Ops;

   procedure Check_Depth_Funcs is
      Depth  : constant Natural :=
        Natural'Max (1, Bounded (Du_Calc.Max_Width));
      Shade  : constant Du_Calc.Shade_Level :=
        Du_Calc.Shade_For_Depth (Depth);
      Inner  : constant Natural := Bounded (Du_Calc.Max_Capacity);
      Outer  : constant Natural := Bounded (Du_Calc.Max_Capacity);
      Growth : constant Natural :=
        Du_Calc.Extent_Growth (Inner, Outer);
      Expected : Natural;
   begin
      if Depth = 1 then
         if Shade /= Du_Calc.Shade_Light then
            Fuzz_Support.Fail ("Shade depth 1 not light");
         end if;
      elsif Depth = 2 then
         if Shade /= Du_Calc.Shade_Medium then
            Fuzz_Support.Fail ("Shade depth 2 not medium");
         end if;
      elsif Shade /= Du_Calc.Shade_Dark then
         Fuzz_Support.Fail ("Shade deep not dark");
      end if;
      if Outer > Inner then
         Expected := Outer - Inner;
      else
         Expected := 0;
      end if;
      if Growth /= Expected then
         Fuzz_Support.Fail ("Extent_Growth mismatch");
      end if;
   end Check_Depth_Funcs;

   procedure Check_Layout is
      Width        : constant Natural := Bounded (Du_Calc.Max_Width);
      Size_W       : constant Natural := Bounded (Du_Calc.Max_Width);
      Tree_W       : constant Natural := Bounded (Du_Calc.Max_Width);
      Name_W       : constant Natural := Bounded (Du_Calc.Max_Width);
      Depth_W      : constant Natural := Bounded (Du_Calc.Max_Width);
      Name_Len     : constant Natural := Bounded (Du_Calc.Max_Width);
      Depth        : constant Natural := Bounded (Du_Calc.Max_Width);
      Shift        : constant Natural := Bounded (Depth);
      Rel          : constant Natural := Bounded (Du_Calc.Max_Width);
      Tree_X       : constant Natural := Bounded (Du_Calc.Max_Width);
      Left_W       : constant Natural := Bounded (Du_Calc.Max_Width);
      Cap          : constant Natural := Bounded (Du_Calc.Max_Capacity);
      Right_Bar    : constant Natural := Bounded (Du_Calc.Max_Width);
      Max_Text_Len : constant Natural := Bounded (Du_Calc.Max_Width);
      Text_Len     : constant Natural := Bounded (Du_Calc.Max_Width);
      Field_W      : constant Natural := Bounded (Du_Calc.Max_Width);
      TB           : constant Natural :=
        Du_Calc.Tree_Budget (Width, Size_W);
      Left         : constant Natural := Size_W + 1 + Tree_W;
      Res          : Natural;
      Expected     : Natural;
   begin
      declare
         N   : constant Natural := Bounded (Du_Calc.Max_Width);
         D   : constant Natural := Du_Calc.Digit_Count (N);
         Exp : Natural := 1;
         Tmp : Natural := N;
      begin
         while Tmp >= 10 loop
            Tmp := Tmp / 10;
            Exp := Exp + 1;
         end loop;
         if D /= Exp or else D not in 1 .. 7 then
            Fuzz_Support.Fail ("Digit_Count mismatch");
         end if;
      end;

      Res := Du_Calc.Size_Column_Width (Max_Text_Len);
      if Max_Text_Len < 1 then
         Expected := 1;
      else
         Expected := Max_Text_Len;
      end if;
      if Res /= Expected then
         Fuzz_Support.Fail ("Size_Column_Width mismatch");
      end if;

      if Du_Calc.Tree_Cell_Width (Depth, Name_Len)
        /= 2 * Depth + 4 + Name_Len
      then
         Fuzz_Support.Fail ("Tree_Cell_Width mismatch");
      end if;

      if Du_Calc.Connector_Rel (Depth, Shift)
        /= 2 * (Depth - Shift)
      then
         Fuzz_Support.Fail ("Connector_Rel mismatch");
      end if;

      if Du_Calc.Prefix_Length (Rel) /= Rel + 4 then
         Fuzz_Support.Fail ("Prefix_Length mismatch");
      end if;

      if Du_Calc.Left_Width (Size_W, Tree_W) /= Left then
         Fuzz_Support.Fail ("Left_Width mismatch");
      end if;

      if Width > Size_W + 1 then
         Expected := Width - Size_W - 1;
      else
         Expected := 0;
      end if;
      if TB /= Expected then
         Fuzz_Support.Fail ("Tree_Budget mismatch");
      end if;

      Res := Du_Calc.Bar_Capacity (Width, Size_W, Tree_W);
      if Res > 0 then
         if Res /= Width - Left - 8 then
            Fuzz_Support.Fail ("Bar_Capacity mismatch");
         end if;
      elsif Width >= Left + 9 then
         Fuzz_Support.Fail ("Bar_Capacity should be positive");
      end if;

      Res := Du_Calc.Name_Budget (TB, Rel);
      if TB > Rel + 4 then
         Expected := TB - Rel - 4;
      else
         Expected := 0;
      end if;
      if Res /= Expected then
         Fuzz_Support.Fail ("Name_Budget mismatch");
      end if;

      Res := Du_Calc.Pad_Count (Text_Len, Field_W);
      if Field_W > Text_Len then
         Expected := Field_W - Text_Len;
      else
         Expected := 0;
      end if;
      if Res /= Expected then
         Fuzz_Support.Fail ("Pad_Count mismatch");
      end if;

      Res := Du_Calc.Field_Width (Text_Len, Field_W);
      if Text_Len > Field_W then
         Expected := Text_Len;
      else
         Expected := Field_W;
      end if;
      if Res /= Expected then
         Fuzz_Support.Fail ("Field_Width mismatch");
      end if;

      if Du_Calc.Screen_Reader_Line_Width (Name_W, Depth_W, Size_W)
        /= Name_W + Depth_W + Size_W + 7
      then
         Fuzz_Support.Fail ("Screen_Reader_Line_Width mismatch");
      end if;

      if Du_Calc.Tree_Column_Pos (Size_W) /= Size_W + 1 then
         Fuzz_Support.Fail ("Tree_Column_Pos mismatch");
      end if;
      if Du_Calc.Name_Column_Pos (Tree_X, Rel)
        /= Tree_X + Rel + 4
      then
         Fuzz_Support.Fail ("Name_Column_Pos mismatch");
      end if;
      if Du_Calc.Bar_Left_Pos (Left_W) /= Left_W then
         Fuzz_Support.Fail ("Bar_Left_Pos mismatch");
      end if;
      if Du_Calc.Bar_Right_Pos (Left_W, Cap) /= Left_W + Cap + 2 then
         Fuzz_Support.Fail ("Bar_Right_Pos mismatch");
      end if;
      if Du_Calc.Pct_Pos (Right_Bar) /= Right_Bar + 2 then
         Fuzz_Support.Fail ("Pct_Pos mismatch");
      end if;
      if Du_Calc.Reader_Depth_Pos (Name_W) /= Name_W + 1 then
         Fuzz_Support.Fail ("Reader_Depth_Pos mismatch");
      end if;
      if Du_Calc.Reader_Size_Pos (Name_W, Depth_W)
        /= Name_W + Depth_W + 2
      then
         Fuzz_Support.Fail ("Reader_Size_Pos mismatch");
      end if;
      if Du_Calc.Reader_Pct_Pos (Name_W, Depth_W, Size_W)
        /= Name_W + Depth_W + Size_W + 3
      then
         Fuzz_Support.Fail ("Reader_Pct_Pos mismatch");
      end if;
   end Check_Layout;

   procedure Check_Nats is
      A        : constant Natural := Nat_From_Bytes;
      B        : constant Natural := Nat_From_Bytes;
      Name_Len : constant Natural := Nat_From_Bytes;
      Budget   : constant Natural := Nat_From_Bytes;
      Skip     : constant Boolean := Bool_From_Bytes;
      Text_Len : constant Natural := Bounded (Du_Calc.Max_Width);
      Field_W  : constant Natural := Bounded (Du_Calc.Max_Width);
      Res      : Natural;
      Expected : Natural;
   begin
      Res := Du_Calc.Min_Natural (A, B);
      if A < B then
         Expected := A;
      else
         Expected := B;
      end if;
      if Res /= Expected then
         Fuzz_Support.Fail ("Min_Natural mismatch");
      end if;

      Res := Du_Calc.Max_Natural (A, B);
      if A > B then
         Expected := A;
      else
         Expected := B;
      end if;
      if Res /= Expected then
         Fuzz_Support.Fail ("Max_Natural mismatch");
      end if;

      Res := Du_Calc.Truncate_Length (Name_Len, Budget);
      if Res > Name_Len or else Res > Budget then
         Fuzz_Support.Fail ("Truncate_Length out of range");
      end if;
      Res := Du_Calc.Truncate_Prefix_Length (Name_Len, Budget);
      if Res > Name_Len or else Res > Budget then
         Fuzz_Support.Fail ("Truncate_Prefix_Length out of range");
      end if;

      Res := Du_Calc.Pad_Count (Text_Len, Field_W);
      if Field_W > Text_Len then
         Expected := Field_W - Text_Len;
      else
         Expected := 0;
      end if;
      if Res /= Expected then
         Fuzz_Support.Fail ("Pad_Count mismatch");
      end if;

      Res := Du_Calc.Field_Width (Text_Len, Field_W);
      if Text_Len > Field_W then
         Expected := Text_Len;
      else
         Expected := Field_W;
      end if;
      if Res /= Expected then
         Fuzz_Support.Fail ("Field_Width mismatch");
      end if;

      Res := Du_Calc.Depth_After_Skip (A, Skip);
      if Skip and then A > 0 then
         Expected := A - 1;
      else
         Expected := A;
      end if;
      if Res /= Expected then
         Fuzz_Support.Fail ("Depth_After_Skip mismatch");
      end if;
   end Check_Nats;

   Start      : Natural := 1;
   Chunks     : Natural := 0;
   Iterations : Natural;
begin
   Fuzz_Support.Read_All (Data, Len);
   if Len = 0 then
      Check_Text (1, 0);
   end if;
   for I in 1 .. Len loop
      if Data (I) = Latin_1.LF or else Data (I) = ASCII.NUL then
         if Chunks < 32 then
            Chunks := Chunks + 1;
            Check_Text (Start, I - 1);
         end if;
         Start := I + 1;
         exit when Chunks >= 32;
      end if;
   end loop;
   if Chunks < 32 and then Start <= Len then
      Check_Text (Start, Len);
   end if;

   Iterations := 1 + (Byte mod 64);
   for Iter in 1 .. Iterations loop
      Check_Size_Ops;
      Check_Depth_Funcs;
      Check_Layout;
      Check_Nats;
   end loop;
exception
   when others =>
      Fuzz_Support.Fail ("unexpected exception in du calc harness");
end Fuzz_Du_Calc;
