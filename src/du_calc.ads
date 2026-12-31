--  Du_Calc: pure numeric, formatting, parsing, bar and layout arithmetic.
--  SPARK_Mode On, Preelaborate: no heap, no containers, no access types, no
--  IO, no exceptions raised. Every input is bounded or checked before any
--  arithmetic so intermediate values cannot overflow Long_Long_Integer.
--  Du_Tree, Du_Scan, Du_Render and Du_CLI delegate all numeric work here so
--  a later proof pass can run gnatprove on this unit alone.

package Du_Calc is

   pragma SPARK_Mode (On);
   pragma Preelaborate (Du_Calc);

   Max_Size : constant Long_Long_Integer := Long_Long_Integer'Last;

   subtype Size_Value is Long_Long_Integer range 0 .. Max_Size;

   Max_Capacity : constant := 2 ** 20;
   Max_Width : constant := 2 ** 20;
   Max_Text : constant := 24;

   subtype Text_Length is Natural range 0 .. Max_Text;

   type Text_Buffer is record
      Data : String (1 .. Max_Text) := [others => ' '];
      Len  : Text_Length := 0;
   end record;

   type Format_Kind is
     (Auto, SI, B, K, M, G, T, KB, MB, GB, TB);

   type Shade_Level is (Shade_Light, Shade_Medium, Shade_Dark);

   function Min_Natural (A, B : Natural) return Natural with
     Post => Min_Natural'Result = (if A < B then A else B);

   function Max_Natural (A, B : Natural) return Natural with
     Post => Max_Natural'Result = (if A > B then A else B);

   --  Saturating size addition: A + B when it fits, otherwise Max_Size.
   function Add_Saturating (A, B : Size_Value) return Size_Value with
     Post =>
       Add_Saturating'Result >= A
       and then Add_Saturating'Result >= B
       and then
         (if A <= Max_Size - B
          then Add_Saturating'Result = A + B
          else Add_Saturating'Result = Max_Size);

   --  st_blocks * 512 with saturation for non-positive or huge values.
   function Block_Bytes (Blocks : Long_Long_Integer) return Size_Value with
     Post =>
       (if Blocks <= 0 then Block_Bytes'Result = 0
        elsif Blocks <= Max_Size / 512 then
          Block_Bytes'Result = Blocks * 512
        else Block_Bytes'Result = Max_Size);

   --  Own cost of a directory node.
   function Dir_Cost
     (Apparent : Boolean;
      Filecount : Boolean;
      Stat_Size : Long_Long_Integer;
      Stat_Blocks : Long_Long_Integer) return Size_Value with
     Post =>
       (if Filecount then Dir_Cost'Result = 0
        elsif Apparent then
          Dir_Cost'Result = (if Stat_Size < 0 then 0 else Stat_Size)
        else Dir_Cost'Result = Block_Bytes (Stat_Blocks));

   --  One filecount increment: nested regular files count 1, everything
   --  else (symlinks, other nodes, top-level file arguments) counts 0.
   function Filecount_Step
     (Is_Regular, Is_Top : Boolean) return Size_Value with
     Post =>
       Filecount_Step'Result =
         (if Is_Regular and then not Is_Top then 1 else 0);

   --  Own cost of a non-directory node. Filecount counts nested regular
   --  files as 1, top-level file arguments and non-regular nodes as 0.
   function Non_Dir_Cost
     (Apparent  : Boolean;
      Filecount : Boolean;
      Is_Regular : Boolean;
      Is_Top    : Boolean;
      Stat_Size : Long_Long_Integer;
      Stat_Blocks : Long_Long_Integer) return Size_Value with
     Post =>
       (if Filecount then
          (if Is_Regular and then not Is_Top
           then Non_Dir_Cost'Result = 1
           else Non_Dir_Cost'Result = 0)
        elsif Apparent then
          Non_Dir_Cost'Result =
            (if Stat_Size < 0 then 0 else Stat_Size)
        else Non_Dir_Cost'Result = Block_Bytes (Stat_Blocks));

   --  Size suffix parsing for --min-size. Accepts plain bytes with an
   --  optional B, K/M/G/T (binary 1024^n), Ki/Mi/Gi/Ti with optional B
   --  (binary) and KB/MB/GB/TB (decimal 1000^n), case-insensitive.
   procedure Parse_Size
     (S : String; Value : out Size_Value; Ok : out Boolean) with
     Post => (if not Ok then Value = 0);

   --  Case-insensitive output format parsing: si b k m g t kb mb gb tb.
   procedure Parse_Format
     (S : String; Fmt : out Format_Kind; Ok : out Boolean) with
     Post => (if not Ok then Fmt = Auto);

   --  dust size formatting into a fixed 24-byte buffer. Covers default
   --  binary (Auto), SI, fixed bytes, fixed binary k/m/g/t and fixed
   --  decimal kb/mb/gb/tb exactly as probed from dust 1.2.7.
   procedure Format_Size
     (Size : Size_Value; Fmt : Format_Kind; Buf : out Text_Buffer) with
     Post => Buf.Len in 1 .. Max_Text;

   --  Percent rounded half to even: round(Part * 100 / Whole). Whole = 0
   --  yields 0; Part >= Whole yields 100. Never overflows.
   function Percent_Rounded
     (Part, Whole : Size_Value) return Natural with
     Post => Percent_Rounded'Result <= 100;

   --  Solid bar blocks: max (1, ceil (Size * Capacity / Total)), capped at
   --  Capacity. Capacity = 0 yields 0; Size = 0 or Total = 0 yields 1.
   function Bar_Solid
     (Size, Total : Size_Value; Capacity : Natural) return Natural with
     Pre => Capacity <= Max_Capacity,
     Post => Bar_Solid'Result <= Capacity;

   --  Shade glyph level for an ancestor at tree depth >= 1.
   function Shade_For_Depth (Depth : Natural) return Shade_Level with
     Pre => Depth >= 1,
     Post =>
       (if Depth = 1 then Shade_For_Depth'Result = Shade_Light
        elsif Depth = 2 then Shade_For_Depth'Result = Shade_Medium
        else Shade_For_Depth'Result = Shade_Dark);

   --  Extra shade blocks an ancestor extent adds beyond the inner extent.
   function Extent_Growth
     (Inner_Extent, Outer_Extent : Natural) return Natural with
     Pre => Inner_Extent <= Max_Capacity and then Outer_Extent <= Max_Capacity,
     Post =>
       (if Outer_Extent > Inner_Extent
        then Extent_Growth'Result = Outer_Extent - Inner_Extent
        else Extent_Growth'Result = 0);

   --  Layout arithmetic. All widths and lengths are bounded by Max_Width.
   function Digit_Count (N : Natural) return Natural with
     Pre => N <= Max_Width,
     Post => Digit_Count'Result >= 1 and then Digit_Count'Result <= 7;

   function Size_Column_Width (Max_Text_Len : Natural) return Natural with
     Pre => Max_Text_Len <= Max_Width,
     Post =>
       Size_Column_Width'Result =
         (if Max_Text_Len < 1 then 1 else Max_Text_Len);

   function Tree_Cell_Width (Depth, Name_Len : Natural) return Natural with
     Pre => Depth <= Max_Width and then Name_Len <= Max_Width,
     Post => Tree_Cell_Width'Result = 2 * Depth + 4 + Name_Len;

   --  Connector column offset for a displayed row at Depth after Shift
   --  (Shift is 0 with root displayed, 1 when --skip-total removes root).
   function Connector_Rel (Depth, Shift : Natural) return Natural with
     Pre => Depth >= Shift and then Depth <= Max_Width,
     Post => Connector_Rel'Result = 2 * (Depth - Shift);

   function Prefix_Length (Rel : Natural) return Natural with
     Pre => Rel <= Max_Width,
     Post => Prefix_Length'Result = Rel + 4;

   function Left_Width (Size_W, Tree_W : Natural) return Natural with
     Pre => Size_W <= Max_Width and then Tree_W <= Max_Width,
     Post => Left_Width'Result = Size_W + 1 + Tree_W;

   --  Bar capacity is Width - Left_Width - 8 when that is at least 1,
   --  otherwise 0 (bars are omitted when capacity is 0).
   function Bar_Capacity
     (Width, Size_W, Tree_W : Natural) return Natural with
     Pre => Width <= Max_Width
       and then Size_W <= Max_Width
       and then Tree_W <= Max_Width,
     Post =>
       (if Bar_Capacity'Result > 0 then
          Bar_Capacity'Result = Width - (Size_W + 1 + Tree_W) - 8
        else
          Width < Size_W + 1 + Tree_W + 9);

   --  Tree budget when bars are not shown: max (0, Width - Size_W - 1).
   function Tree_Budget (Width, Size_W : Natural) return Natural with
     Pre => Width <= Max_Width and then Size_W <= Max_Width,
     Post =>
       Tree_Budget'Result =
         (if Width > Size_W + 1 then Width - Size_W - 1 else 0);

   --  Name budget inside a tree budget after connector prefix Rel + 4.
   function Name_Budget
     (Tree_Budget, Rel : Natural) return Natural with
     Pre => Tree_Budget <= Max_Width and then Rel <= Max_Width,
     Post =>
       Name_Budget'Result =
         (if Tree_Budget > Rel + 4 then Tree_Budget - Rel - 4 else 0);

   --  Truncated display name length; when Name_Len > Budget the name is
   --  shortened to Budget bytes with the last two bytes replaced by ".."
   --  (or fewer when Budget is 0 or 1).
   function Truncate_Length
     (Name_Len, Budget : Natural) return Natural with
     Post =>
       Truncate_Length'Result <= Name_Len
       and then Truncate_Length'Result <= Budget;

   function Truncate_Prefix_Length
     (Name_Len, Budget : Natural) return Natural with
     Post =>
       Truncate_Prefix_Length'Result <= Name_Len
       and then Truncate_Prefix_Length'Result <= Budget;

   --  Left padding for right alignment: max (0, Field_Width - Text_Len).
   function Pad_Count (Text_Len, Field_Width : Natural) return Natural with
     Pre => Text_Len <= Max_Width and then Field_Width <= Max_Width,
     Post =>
       Pad_Count'Result =
         (if Field_Width > Text_Len then Field_Width - Text_Len else 0);

   function Field_Width (Text_Len, Width_Field : Natural) return Natural with
     Pre => Text_Len <= Max_Width and then Width_Field <= Max_Width,
     Post =>
       Field_Width'Result =
         (if Text_Len > Width_Field then Text_Len else Width_Field);

   --  Screen-reader row: name + space + depth + space + size + space + pct
   --  (three separators plus a four-column percent field = 7).
   function Screen_Reader_Line_Width
     (Name_W, Depth_W, Size_W : Natural) return Natural with
     Pre => Name_W <= Max_Width
       and then Depth_W <= Max_Width
       and then Size_W <= Max_Width,
     Post => Screen_Reader_Line_Width'Result = Name_W + Depth_W + Size_W + 7;

   --  Column origins used by the renderer so no layout arithmetic is
   --  duplicated outside this unit.
   function Tree_Column_Pos (Size_W : Natural) return Natural with
     Pre => Size_W <= Max_Width,
     Post => Tree_Column_Pos'Result = Size_W + 1;

   function Name_Column_Pos (Tree_X, Rel : Natural) return Natural with
     Pre => Tree_X <= Max_Width and then Rel <= Max_Width,
     Post => Name_Column_Pos'Result = Tree_X + Rel + 4;

   function Bar_Left_Pos (Left_W : Natural) return Natural with
     Pre => Left_W <= Max_Width,
     Post => Bar_Left_Pos'Result = Left_W;

   function Bar_Right_Pos (Left_W, Capacity : Natural) return Natural with
     Pre => Left_W <= Max_Width and then Capacity <= Max_Capacity,
     Post => Bar_Right_Pos'Result = Left_W + Capacity + 2;

   function Pct_Pos (Right_Bar : Natural) return Natural with
     Pre => Right_Bar <= Max_Width,
     Post => Pct_Pos'Result = Right_Bar + 2;

   function Reader_Depth_Pos (Name_W : Natural) return Natural with
     Pre => Name_W <= Max_Width,
     Post => Reader_Depth_Pos'Result = Name_W + 1;

   function Reader_Size_Pos (Name_W, Depth_W : Natural) return Natural with
     Pre => Name_W <= Max_Width and then Depth_W <= Max_Width,
     Post => Reader_Size_Pos'Result = Name_W + Depth_W + 2;

   function Reader_Pct_Pos
     (Name_W, Depth_W, Size_W : Natural) return Natural with
     Pre => Name_W <= Max_Width
       and then Depth_W <= Max_Width
       and then Size_W <= Max_Width,
     Post => Reader_Pct_Pos'Result = Name_W + Depth_W + Size_W + 3;

   --  Depth column value; --skip-total shifts non-root depths down by one.
   function Depth_After_Skip
     (Depth : Natural; Skip_Total : Boolean) return Natural with
     Post =>
       Depth_After_Skip'Result =
         (if Skip_Total and then Depth > 0 then Depth - 1 else Depth);

end Du_Calc;
