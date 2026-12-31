package body Du_Calc is

   pragma SPARK_Mode (On);

   Pow2 : constant array (0 .. 21) of Size_Value :=
     [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192,
      16384, 32768, 65536, 131072, 262144, 524288, 1_048_576,
      2_097_152];

   function Up (C : Character) return Character with
     Post => Up'Result in 'A' .. 'Z' or else Up'Result = C;
   --  ASCII uppercase without library dependencies.
   function Up (C : Character) return Character is
   begin
      case C is
         when 'a' => return 'A';
         when 'b' => return 'B';
         when 'c' => return 'C';
         when 'd' => return 'D';
         when 'e' => return 'E';
         when 'f' => return 'F';
         when 'g' => return 'G';
         when 'h' => return 'H';
         when 'i' => return 'I';
         when 'j' => return 'J';
         when 'k' => return 'K';
         when 'l' => return 'L';
         when 'm' => return 'M';
         when 'n' => return 'N';
         when 'o' => return 'O';
         when 'p' => return 'P';
         when 'q' => return 'Q';
         when 'r' => return 'R';
         when 's' => return 'S';
         when 't' => return 'T';
         when 'u' => return 'U';
         when 'v' => return 'V';
         when 'w' => return 'W';
         when 'x' => return 'X';
         when 'y' => return 'Y';
         when 'z' => return 'Z';
         when others => return C;
      end case;
   end Up;

   procedure Append_Char (Buf : in out Text_Buffer; C : Character) with
     Pre => Buf.Len < Max_Text,
     Post => Buf.Len = Buf.Len'Old + 1;
   procedure Append_Char (Buf : in out Text_Buffer; C : Character) is
   begin
      Buf.Len := Buf.Len + 1;
      Buf.Data (Buf.Len) := C;
   end Append_Char;

   procedure Append_Str (Buf : in out Text_Buffer; S : String) with
     Pre => S'Length <= Max_Text and then Buf.Len <= Max_Text - S'Length,
     Post => Buf.Len = Buf.Len'Old + S'Length;
   procedure Append_Str (Buf : in out Text_Buffer; S : String) is
      Start : constant Text_Length := Buf.Len;
   begin
      for I in S'Range loop
         pragma Loop_Invariant (Buf.Len = Start + (I - S'First));
         Append_Char (Buf, S (I));
      end loop;
   end Append_Str;

   function Digit_Char (D : Natural) return Character with
     Pre => D <= 9;
   function Digit_Char (D : Natural) return Character is
   begin
      case D is
         when 0 => return '0';
         when 1 => return '1';
         when 2 => return '2';
         when 3 => return '3';
         when 4 => return '4';
         when 5 => return '5';
         when 6 => return '6';
         when 7 => return '7';
         when 8 => return '8';
         when others => return '9';
      end case;
   end Digit_Char;

   procedure Append_UInt (Buf : in out Text_Buffer; V : Size_Value) with
     Pre => Buf.Len <= Max_Text - 20,
     Post => Buf.Len >= Buf.Len'Old + 1
       and then Buf.Len <= Buf.Len'Old + 20;
   procedure Append_UInt (Buf : in out Text_Buffer; V : Size_Value) is
      Rev   : String (1 .. 20) := [others => '0'];
      N     : Natural := 0;
      X     : Size_Value := V;
      Start : constant Text_Length := Buf.Len;
   begin
      for Count in 1 .. 20 loop
         N := Count;
         Rev (Count) := Digit_Char (Natural (X mod 10));
         X := X / 10;
         exit when X = 0;
      end loop;
      pragma Assert (N in 1 .. 20);
      for I in reverse 1 .. N loop
         pragma Loop_Invariant (Buf.Len = Start + (N - I));
         Append_Char (Buf, Rev (I));
      end loop;
   end Append_UInt;

   procedure Append_Suffix
     (Buf : in out Text_Buffer; Idx : Natural; Is_SI : Boolean) with
     Pre => Idx in 1 .. 6 and then Buf.Len <= Max_Text - 2,
     Post =>
       Buf.Len = Buf.Len'Old + (if Is_SI then 1 else 2);
   procedure Append_Suffix
     (Buf : in out Text_Buffer; Idx : Natural; Is_SI : Boolean)
   is
   begin
      if Is_SI then
         case Idx is
            when 1 => Append_Char (Buf, 'K');
            when 2 => Append_Char (Buf, 'M');
            when 3 => Append_Char (Buf, 'G');
            when 4 => Append_Char (Buf, 'T');
            when 5 => Append_Char (Buf, 'P');
            when others => Append_Char (Buf, 'E');
         end case;
      else
         case Idx is
            when 1 => Append_Str (Buf, "Ki");
            when 2 => Append_Str (Buf, "Mi");
            when 3 => Append_Str (Buf, "Gi");
            when 4 => Append_Str (Buf, "Ti");
            when 5 => Append_Str (Buf, "Pi");
            when others => Append_Str (Buf, "Ei");
         end case;
      end if;
   end Append_Suffix;

   procedure Round_By_Remainder
     (Q : in out Size_Value; R, D : Size_Value) with
     Pre => D >= 1 and then R < D and then Q < Max_Size,
     Post => Q = Q'Old or else Q = Q'Old + 1;
   --  Round Q up when 2R > D, or on a tie when Q is odd (half to even).
   procedure Round_By_Remainder
     (Q : in out Size_Value; R, D : Size_Value)
   is
   begin
      if R > D - R then
         Q := Q + 1;
      elsif R = D - R and then Q mod 2 = 1 then
         Q := Q + 1;
      end if;
   end Round_By_Remainder;

   procedure Mul_Div_Floor
     (A, B, D : Size_Value; Q, R : out Size_Value) with
     Pre => D >= 1 and then A < D and then B <= Max_Capacity,
     Post =>
       R < D
       and then Q <= B
       and then (if B > 0 then Q < B else Q = 0);
   --  Exact floor (A * B / D) and remainder using binary long division;
   --  every intermediate stays below 2 * D or 2 * B, so it cannot
   --  overflow for A < D <= Max_Size and B <= Max_Capacity.
   procedure Mul_Div_Floor
     (A, B, D : Size_Value; Q, R : out Size_Value)
   is
      Qv : Size_Value := 0;
      Rv : Size_Value := 0;
      P  : Size_Value := 0 with Ghost;
      Set_Bit : Boolean;
   begin
      Q := 0;
      R := 0;
      for Bit in reverse 0 .. 20 loop
         pragma Loop_Invariant (Rv < D);
         pragma Loop_Invariant (P = B / Pow2 (Bit + 1));
         pragma Loop_Invariant (P <= B);
         pragma Loop_Invariant (if P = 0 then Qv = 0 and then Rv = 0
                                 else Qv < P);
         pragma Loop_Invariant (Pow2 (Bit + 1) = 2 * Pow2 (Bit));
         pragma Loop_Invariant (Pow2 (Bit) >= 1);
         --  Double the running product: (Qv, Rv) * 2.
         if Rv >= D - Rv then
            Rv := Rv - (D - Rv);
            Qv := Qv * 2 + 1;
         else
            Rv := Rv + Rv;
            Qv := Qv * 2;
         end if;
         --  Add A when this bit of B is set.
         Set_Bit := (B / Pow2 (Bit)) mod 2 = 1;
         if Set_Bit then
            if Rv >= D - A then
               Rv := Rv - (D - A);
               Qv := Qv + 1;
            else
               Rv := Rv + A;
            end if;
         end if;
         P := P * 2 + (if Set_Bit then 1 else 0);
      end loop;
      Q := Qv;
      R := Rv;
   end Mul_Div_Floor;

   procedure Human_Size
     (Size : Size_Value;
      Base : Size_Value;
      Is_SI : Boolean;
      Buf : out Text_Buffer) with
     Pre => Base = 1000 or else Base = 1024,
     Post => Buf.Len in 1 .. Max_Text;
   procedure Human_Size
     (Size : Size_Value;
      Base : Size_Value;
      Is_SI : Boolean;
      Buf : out Text_Buffer)
   is
      Idx : Natural := 0;
      Div : Size_Value := 1;
      Val : Size_Value;
      Remainder : Size_Value;
      Q   : Size_Value;
      R   : Size_Value;
   begin
      Buf := (Data => [others => ' '], Len => 0);
      while Idx < 6 and then Div <= Size / Base loop
         pragma Loop_Invariant (Div >= 1);
         Div := Div * Base;
         Idx := Idx + 1;
      end loop;
      if Idx = 0 then
         Append_UInt (Buf, Size);
         Append_Char (Buf, 'B');
         return;
      end if;
      Val := Size / Div;
      if Val >= 10 then
         Append_UInt (Buf, Val);
         Append_Suffix (Buf, Idx, Is_SI);
         return;
      end if;
      Remainder := Size mod Div;
      Mul_Div_Floor (Remainder, 10, Div, Q, R);
      Q := Val * 10 + Q;
      Round_By_Remainder (Q, R, Div);
      if Q >= 100 then
         Append_Str (Buf, "10");
      else
         Append_Char (Buf, Digit_Char (Natural (Q / 10)));
         Append_Char (Buf, '.');
         Append_Char (Buf, Digit_Char (Natural (Q mod 10)));
      end if;
      Append_Suffix (Buf, Idx, Is_SI);
   end Human_Size;

   function Min_Natural (A, B : Natural) return Natural is
   begin
      if A < B then
         return A;
      else
         return B;
      end if;
   end Min_Natural;

   function Max_Natural (A, B : Natural) return Natural is
   begin
      if A > B then
         return A;
      else
         return B;
      end if;
   end Max_Natural;

   function Add_Saturating (A, B : Size_Value) return Size_Value is
   begin
      if A > Max_Size - B then
         return Max_Size;
      else
         return A + B;
      end if;
   end Add_Saturating;

   function Block_Bytes (Blocks : Long_Long_Integer) return Size_Value is
   begin
      if Blocks <= 0 then
         return 0;
      elsif Blocks <= Max_Size / 512 then
         return Blocks * 512;
      else
         return Max_Size;
      end if;
   end Block_Bytes;

   function Dir_Cost
     (Apparent : Boolean;
      Filecount : Boolean;
      Stat_Size : Long_Long_Integer;
      Stat_Blocks : Long_Long_Integer) return Size_Value
   is
   begin
      if Filecount then
         return 0;
      elsif Apparent then
         if Stat_Size < 0 then
            return 0;
         else
            return Stat_Size;
         end if;
      else
         return Block_Bytes (Stat_Blocks);
      end if;
   end Dir_Cost;

   function Filecount_Step
     (Is_Regular, Is_Top : Boolean) return Size_Value
   is
   begin
      if Is_Regular and then not Is_Top then
         return 1;
      else
         return 0;
      end if;
   end Filecount_Step;

   function Non_Dir_Cost
     (Apparent  : Boolean;
      Filecount : Boolean;
      Is_Regular : Boolean;
      Is_Top    : Boolean;
      Stat_Size : Long_Long_Integer;
      Stat_Blocks : Long_Long_Integer) return Size_Value
   is
   begin
      if Filecount then
         return Filecount_Step (Is_Regular, Is_Top);
      elsif Apparent then
         if Stat_Size < 0 then
            return 0;
         else
            return Stat_Size;
         end if;
      else
         return Block_Bytes (Stat_Blocks);
      end if;
   end Non_Dir_Cost;

   procedure Parse_Size
     (S : String; Value : out Size_Value; Ok : out Boolean)
   is
      Len : constant Natural := S'Length;
      Off : Natural := 0;
      Acc : Size_Value := 0;
      Exp : Natural := 0;
      Base : Size_Value := 1024;
      Mult : Size_Value := 1;
      C   : Character;
      C2  : Character;
   begin
      Value := 0;
      Ok := False;
      if Len = 0 then
         return;
      end if;
      while Off < Len and then S (S'First + Off) in '0' .. '9' loop
         pragma Loop_Invariant (Off <= Len);
         declare
            D : constant Size_Value :=
              Size_Value (Character'Pos (S (S'First + Off))
                          - Character'Pos ('0'));
         begin
            if Acc > (Max_Size - D) / 10 then
               return;
            end if;
            Acc := Acc * 10 + D;
         end;
         Off := Off + 1;
      end loop;
      if Off = 0 then
         return;
      end if;
      if Off = Len then
         Value := Acc;
         Ok := True;
         return;
      end if;
      C := Up (S (S'First + Off));
      Off := Off + 1;
      if C = 'B' then
         if Off /= Len then
            return;
         end if;
         Value := Acc;
         Ok := True;
         return;
      elsif C = 'K' then
         Exp := 1;
      elsif C = 'M' then
         Exp := 2;
      elsif C = 'G' then
         Exp := 3;
      elsif C = 'T' then
         Exp := 4;
      else
         return;
      end if;
      if Off < Len then
         C2 := Up (S (S'First + Off));
         Off := Off + 1;
         if C2 = 'I' then
            if Off < Len and then Up (S (S'First + Off)) = 'B' then
               Off := Off + 1;
            end if;
            if Off /= Len then
               return;
            end if;
            Base := 1024;
         elsif C2 = 'B' then
            if Off /= Len then
               return;
            end if;
            Base := 1000;
         else
            return;
         end if;
      else
         Base := 1024;
      end if;
      if Exp = 1 then
         Mult := Base;
      elsif Exp = 2 then
         Mult := Base * Base;
      elsif Exp = 3 then
         Mult := Base * Base * Base;
      else
         Mult := Base * Base * Base * Base;
      end if;
      if Acc > Max_Size / Mult then
         return;
      end if;
      Value := Acc * Mult;
      Ok := True;
   end Parse_Size;

   procedure Parse_Format
     (S : String; Fmt : out Format_Kind; Ok : out Boolean)
   is
      C1 : Character;
      C2 : Character;
   begin
      Fmt := Auto;
      Ok := False;
      if S'Length = 1 then
         C1 := Up (S (S'First));
         if C1 = 'B' then
            Fmt := B;
         elsif C1 = 'K' then
            Fmt := K;
         elsif C1 = 'M' then
            Fmt := M;
         elsif C1 = 'G' then
            Fmt := G;
         elsif C1 = 'T' then
            Fmt := T;
         else
            return;
         end if;
         Ok := True;
      elsif S'Length = 2 then
         C1 := Up (S (S'First));
         C2 := Up (S (S'First + 1));
         if C1 = 'S' and then C2 = 'I' then
            Fmt := SI;
         elsif C1 = 'K' and then C2 = 'B' then
            Fmt := KB;
         elsif C1 = 'M' and then C2 = 'B' then
            Fmt := MB;
         elsif C1 = 'G' and then C2 = 'B' then
            Fmt := GB;
         elsif C1 = 'T' and then C2 = 'B' then
            Fmt := TB;
         else
            return;
         end if;
         Ok := True;
      end if;
   end Parse_Format;

   procedure Format_Size
     (Size : Size_Value; Fmt : Format_Kind; Buf : out Text_Buffer)
   is
   begin
      Buf := (Data => [others => ' '], Len => 0);
      case Fmt is
         when Auto =>
            Human_Size (Size, 1024, False, Buf);
         when SI =>
            Human_Size (Size, 1000, True, Buf);
         when B =>
            Append_UInt (Buf, Size);
            Append_Char (Buf, 'B');
         when K =>
            Append_UInt (Buf, Size / 1024);
            Append_Str (Buf, "Ki");
         when M =>
            Append_UInt (Buf, Size / 1_048_576);
            Append_Str (Buf, "Mi");
         when G =>
            Append_UInt (Buf, Size / 1_073_741_824);
            Append_Str (Buf, "Gi");
         when T =>
            Append_UInt (Buf, Size / 1_099_511_627_776);
            Append_Str (Buf, "Ti");
         when KB =>
            Append_UInt (Buf, Size / 1_000);
            Append_Char (Buf, 'K');
         when MB =>
            Append_UInt (Buf, Size / 1_000_000);
            Append_Char (Buf, 'M');
         when GB =>
            Append_UInt (Buf, Size / 1_000_000_000);
            Append_Char (Buf, 'G');
         when TB =>
            Append_UInt (Buf, Size / 1_000_000_000_000);
            Append_Char (Buf, 'T');
      end case;
   end Format_Size;

   function Percent_Rounded
     (Part, Whole : Size_Value) return Natural
   is
      Q : Size_Value;
      R : Size_Value;
   begin
      if Whole = 0 or else Part = 0 then
         return 0;
      elsif Part >= Whole then
         return 100;
      end if;
      Mul_Div_Floor (Part, 100, Whole, Q, R);
      Round_By_Remainder (Q, R, Whole);
      return Natural (Q);
   end Percent_Rounded;

   function Bar_Solid
     (Size, Total : Size_Value; Capacity : Natural) return Natural
   is
      Q : Size_Value;
      R : Size_Value;
      Cap : constant Size_Value := Size_Value (Capacity);
   begin
      if Capacity = 0 then
         return 0;
      elsif Size = 0 or else Total = 0 then
         return 1;
      elsif Size >= Total then
         return Capacity;
      end if;
      Mul_Div_Floor (Size, Cap, Total, Q, R);
      --  dust draws floor (size * capacity / total) + 1 blocks (capped),
      --  which equals ceil except at exact integer ratios where it adds
      --  one extra block; verified with filecount 2/6 and capacity 51.
      Q := Q + 1;
      if Q < 1 then
         Q := 1;
      elsif Q > Cap then
         Q := Cap;
      end if;
      return Natural (Q);
   end Bar_Solid;

   function Shade_For_Depth (Depth : Natural) return Shade_Level is
   begin
      if Depth = 1 then
         return Shade_Light;
      elsif Depth = 2 then
         return Shade_Medium;
      else
         return Shade_Dark;
      end if;
   end Shade_For_Depth;

   function Extent_Growth
     (Inner_Extent, Outer_Extent : Natural) return Natural
   is
   begin
      if Outer_Extent > Inner_Extent then
         return Outer_Extent - Inner_Extent;
      else
         return 0;
      end if;
   end Extent_Growth;

   function Digit_Count (N : Natural) return Natural is
   begin
      if N < 10 then
         return 1;
      elsif N < 100 then
         return 2;
      elsif N < 1_000 then
         return 3;
      elsif N < 10_000 then
         return 4;
      elsif N < 100_000 then
         return 5;
      elsif N < 1_000_000 then
         return 6;
      elsif N < 10_000_000 then
         return 7;
      elsif N < 100_000_000 then
         return 8;
      elsif N < 1_000_000_000 then
         return 9;
      else
         return 10;
      end if;
   end Digit_Count;

   function Size_Column_Width (Max_Text_Len : Natural) return Natural is
   begin
      if Max_Text_Len < 1 then
         return 1;
      else
         return Max_Text_Len;
      end if;
   end Size_Column_Width;

   function Tree_Cell_Width (Depth, Name_Len : Natural) return Natural is
   begin
      return 2 * Depth + 4 + Name_Len;
   end Tree_Cell_Width;

   function Connector_Rel (Depth, Shift : Natural) return Natural is
   begin
      return 2 * (Depth - Shift);
   end Connector_Rel;

   function Prefix_Length (Rel : Natural) return Natural is
   begin
      return Rel + 4;
   end Prefix_Length;

   function Left_Width (Size_W, Tree_W : Natural) return Natural is
   begin
      return Size_W + 1 + Tree_W;
   end Left_Width;

   function Bar_Capacity
     (Width, Size_W, Tree_W : Natural) return Natural
   is
      Left : constant Natural := Size_W + 1 + Tree_W;
   begin
      if Width >= Left + 9 then
         return Width - Left - 8;
      else
         return 0;
      end if;
   end Bar_Capacity;

   function Tree_Budget (Width, Size_W : Natural) return Natural is
   begin
      if Width > Size_W + 1 then
         return Width - Size_W - 1;
      else
         return 0;
      end if;
   end Tree_Budget;

   function Name_Budget
     (Tree_Budget, Rel : Natural) return Natural
   is
   begin
      if Tree_Budget > Rel + 4 then
         return Tree_Budget - Rel - 4;
      else
         return 0;
      end if;
   end Name_Budget;

   function Truncate_Length
     (Name_Len, Budget : Natural) return Natural
   is
   begin
      if Name_Len <= Budget then
         return Name_Len;
      elsif Budget = 0 then
         return 0;
      elsif Budget = 1 then
         return 1;
      else
         return Budget;
      end if;
   end Truncate_Length;

   function Truncate_Prefix_Length
     (Name_Len, Budget : Natural) return Natural
   is
   begin
      if Name_Len <= Budget then
         return Name_Len;
      elsif Budget <= 1 then
         return Budget;
      else
         return Budget - 2;
      end if;
   end Truncate_Prefix_Length;

   function Pad_Count (Text_Len, Field_Width : Natural) return Natural is
   begin
      if Field_Width > Text_Len then
         return Field_Width - Text_Len;
      else
         return 0;
      end if;
   end Pad_Count;

   function Field_Width (Text_Len, Width_Field : Natural) return Natural is
   begin
      if Text_Len > Width_Field then
         return Text_Len;
      else
         return Width_Field;
      end if;
   end Field_Width;

   function Screen_Reader_Line_Width
     (Name_W, Depth_W, Size_W : Natural) return Natural
   is
   begin
      return Name_W + Depth_W + Size_W + 7;
   end Screen_Reader_Line_Width;

   function Tree_Column_Pos (Size_W : Natural) return Natural is
   begin
      return Size_W + 1;
   end Tree_Column_Pos;

   function Name_Column_Pos (Tree_X, Rel : Natural) return Natural is
   begin
      return Tree_X + Rel + 4;
   end Name_Column_Pos;

   function Bar_Left_Pos (Left_W : Natural) return Natural is
   begin
      return Left_W;
   end Bar_Left_Pos;

   function Bar_Right_Pos (Left_W, Capacity : Natural) return Natural is
   begin
      return Left_W + Capacity + 2;
   end Bar_Right_Pos;

   function Pct_Pos (Right_Bar : Natural) return Natural is
   begin
      return Right_Bar + 2;
   end Pct_Pos;

   function Reader_Depth_Pos (Name_W : Natural) return Natural is
   begin
      return Name_W + 1;
   end Reader_Depth_Pos;

   function Reader_Size_Pos (Name_W, Depth_W : Natural) return Natural is
   begin
      return Name_W + Depth_W + 2;
   end Reader_Size_Pos;

   function Reader_Pct_Pos
     (Name_W, Depth_W, Size_W : Natural) return Natural
   is
   begin
      return Name_W + Depth_W + Size_W + 3;
   end Reader_Pct_Pos;

   function Depth_After_Skip
     (Depth : Natural; Skip_Total : Boolean) return Natural
   is
   begin
      if Skip_Total and then Depth > 0 then
         return Depth - 1;
      else
         return Depth;
      end if;
   end Depth_After_Skip;

end Du_Calc;
