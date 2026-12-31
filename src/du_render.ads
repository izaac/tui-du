--  Du_Render: pure renderer for dust-style disk usage output.
--  Du_Render builds a Tui.Buffer.Buffer (Width x row count) with the same
--  layout as dust 1.2.7: right-aligned size column, tree connector column,
--  percent bar field, percent column; or the screen-reader columns (-R).
--  To_ANSI walks the buffer and emits LF-terminated rows without trailing
--  spaces; with Colors True it emits Tui.Backends.ANSI.Style_To_SGR at style
--  changes and ESC[0m before LF or when leaving a styled run. With Colors
--  False the output equals Tui.Testing.To_Text on the same buffer.
--
--  Deterministic palette (documented for the docs worker):
--    directories (including the root when it is a directory): Bold + Blue
--      foreground, SGR 1;34, covering the padded tree name span;
--    files, symlinks, other nodes, tree connectors, separators, bars and
--      percent: default style;
--    root total row size cell: Red foreground, SGR 31 (including leading
--      size padding);
--    --dim: Dim modifier, SGR 2, on the bar interior field and the percent
--      column (bar separators stay default).
--  dust itself picks red size cells pseudo-randomly and dims bars with SGR
--  90; this renderer is deterministic by design.

with Du_CLI;
with Du_Calc;
with Du_Tree;
with Tui.Buffer;

package Du_Render is

   type Config is record
      Max_Depth           : Natural := Natural'Last;
      Number_Of_Lines     : Natural := 0;
      Has_Number_Of_Lines : Boolean := False;
      Full_Paths          : Boolean := False;
      No_Percent_Bars     : Boolean := False;
      Bars_On_Right       : Boolean := False;
      Has_Min_Size        : Boolean := False;
      Min_Size            : Long_Long_Integer := 0;
      Skip_Total          : Boolean := False;
      Only_Dir            : Boolean := False;
      Only_File           : Boolean := False;
      Filecount           : Boolean := False;
      Format              : Du_CLI.Output_Format := Du_Calc.Auto;
      Reverse_Order             : Boolean := False;
      Screen_Reader       : Boolean := False;
      Dim                 : Boolean := False;
      Width               : Positive := 80;
      Height              : Positive := 24;
      Colors              : Boolean := False;
   end record;

   function Format_Size
     (Size : Long_Long_Integer; Fmt : Du_CLI.Output_Format) return String;

   --  Percent rounded half to even, matching dust: 1/200 -> 0, 3/200 -> 2.
   function Percent_Rounded
     (Part, Whole : Long_Long_Integer) return Natural;

   --  Solid bar blocks: max (1, ceil (Size * Capacity / Total)); Total = 0
   --  yields 1 so a zero-byte root still shows a minimal bar.
   function Solid_Blocks
     (Size, Total : Long_Long_Integer; Capacity : Natural)
     return Natural;

   --  Renders into B; B is created with area Width x row count.
   procedure Render_To_Buffer
     (T : Du_Tree.Tree; Cfg : Config; B : in out Tui.Buffer.Buffer);

   function Draw_Buffer
     (T : Du_Tree.Tree; Cfg : Config) return Tui.Buffer.Buffer;

   function To_ANSI
     (B : Tui.Buffer.Buffer; Colors : Boolean) return String;

end Du_Render;
