with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with AUnit.Assertions;
with Du_CLI;
with Du_Calc;
with Tui_Du_Config;

package body Test_Cli is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use Du_CLI;
   use type Du_Calc.Format_Kind;

   function Arg (S : String) return Unbounded_String renames
     Ada.Strings.Unbounded.To_Unbounded_String;

   function Contains (Haystack, Needle : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Haystack, Needle) > 0;
   end Contains;

   function Same (A, B : String) return Boolean is
   begin
      return A = B;
   end Same;

   procedure Bad (R : Parse_Result; Label : String) is
   begin
      Assert (R.Action = Bad_Args, Label & " should be Bad_Args");
      Assert (To_String (R.Message) /= "", Label & " needs message");
      Assert (R.Paths.Is_Empty, Label & " has empty paths");
   end Bad;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine
        (T, Test_Defaults'Access, "Defaults and empty result");
      Register_Routine
        (T, Test_Boolean_Flags'Access, "All long and short boolean flags");
      Register_Routine
        (T, Test_Short_Boolean_Groups'Access, "Grouped short flags");
      Register_Routine
        (T, Test_Value_Forms'Access, "Value options in all forms");
      Register_Routine
        (T, Test_Output_Formats'Access, "Output format options");
      Register_Routine
        (T, Test_Min_Size_Forms'Access, "Min-size forms and suffixes");
      Register_Routine
        (T, Test_Paths_And_Double_Dash'Access,
         "Paths, ordering, double dash, flags after path");
      Register_Routine
        (T, Test_Bad_Arguments'Access, "Bad arguments rejected");
      Register_Routine
        (T, Test_Help_Version_Precedence'Access,
         "Help and version precedence");
      Register_Routine
        (T, Test_Text_Content'Access, "Version and help text content");
   end Register_Tests;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Test_Cli");
   end Name;

   overriding function Location (T : Test_Case)
     return AUnit.Test_Info.Tested_Location
   is
      pragma Unreferenced (T);
   begin
      return (Tested_File => null, Tested_Line => -1,
              Tested_Column => -1, Tested_Name => null);
   end Location;

   procedure Test_Defaults
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      R : constant Parse_Result := Parse ([1 .. 0 => Arg ("")]);
   begin
      Assert (R.Action = Run, "empty args is Run");
      Assert (To_String (R.Message) = "", "no message");
      Assert (R.Paths.Is_Empty, "no paths");
      Assert (not R.Has_Depth and R.Depth = 0, "no depth");
      Assert (not R.Has_Number_Of_Lines and R.Number_Of_Lines = 0,
              "no line limit");
      Assert (not R.Full_Paths, "full paths off");
      Assert (not R.Apparent_Size, "apparent off (disk default)");
      Assert (not R.No_Colors and not R.Force_Colors, "color auto");
      Assert (not R.No_Percent_Bars, "bars on");
      Assert (not R.Bars_On_Right, "bars left");
      Assert (not R.Has_Min_Size and R.Min_Size = 0, "no min size");
      Assert (not R.Skip_Total, "total shown");
      Assert (not R.Ignore_Hidden, "hidden shown");
      Assert (not R.Only_Dir and not R.Only_File, "no only filter");
      Assert (not R.Filecount, "disk size default");
      Assert (R.Format = Du_Calc.Auto, "auto format");
      Assert (not R.Has_Terminal_Width and R.Terminal_Width = 80,
              "width default");
      Assert (not R.Reverse_Order, "reverse off");
      Assert (not R.Screen_Reader, "screen reader off");
      Assert (not R.Dim, "dim off");
      Assert (R.Threads = 1, "threads default 1");
      Assert (not R.No_Progress, "progress flag false");
      Assert (R.Stack_Size = 0, "stack size default");
   end Test_Defaults;

   procedure Test_Boolean_Flags
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      R : constant Parse_Result := Parse
        ([1 => Arg ("--depth=5"), 2 => Arg ("--number-of-lines=3"),
          3 => Arg ("-p"), 4 => Arg ("-s"), 5 => Arg ("-c"),
          6 => Arg ("-C"), 7 => Arg ("-b"), 8 => Arg ("-B"),
          9 => Arg ("--skip-total"), 10 => Arg ("-i"),
          11 => Arg ("-D"),
          12 => Arg ("--filecount"), 13 => Arg ("-w"), 14 => Arg ("90"),
          15 => Arg ("-r"), 16 => Arg ("-R"), 17 => Arg ("--dim"),
          18 => Arg ("-T"), 19 => Arg ("2"), 20 => Arg ("-P"),
          21 => Arg ("-S"), 22 => Arg ("4096"), 23 => Arg ("--min-size=7")]);
      L : constant Parse_Result := Parse
        ([1 => Arg ("--full-paths"), 2 => Arg ("--apparent-size"),
          3 => Arg ("--no-colors"), 4 => Arg ("--force-colors"),
          5 => Arg ("--no-percent-bars"), 6 => Arg ("--bars-on-right"),
          7 => Arg ("--skip-total"), 8 => Arg ("--ignore-hidden"),
          9 => Arg ("--only-dir"), 10 => Arg ("--filecount"),
          11 => Arg ("--reverse"), 12 => Arg ("--screen-reader"),
          13 => Arg ("--dim"), 14 => Arg ("--no-progress")]);
      Only_F : constant Parse_Result :=
        Parse ([1 => Arg ("--only-file")]);
   begin
      Assert (R.Action = Run, "short flags parse");
      Assert (R.Depth = 5 and R.Has_Depth, "depth 5");
      Assert (R.Number_Of_Lines = 3 and R.Has_Number_Of_Lines, "n 3");
      Assert (R.Full_Paths and R.Apparent_Size, "p s");
      Assert (R.No_Colors and R.Force_Colors, "c C both recorded");
      Assert (R.No_Percent_Bars and R.Bars_On_Right, "b B");
      Assert (R.Skip_Total and R.Ignore_Hidden, "skip hidden");
      Assert (R.Only_Dir and not R.Only_File, "D only");
      Assert (R.Filecount, "f");
      Assert (R.Has_Terminal_Width and R.Terminal_Width = 90, "w 90");
      Assert (R.Reverse_Order and R.Screen_Reader and R.Dim, "r R dim");
      Assert (R.Threads = 2, "T 2");
      Assert (R.No_Progress, "P");
      Assert (R.Stack_Size = 4096, "S 4096");
      Assert (R.Has_Min_Size and R.Min_Size = 7, "z 7");
      Assert (L.Action = Run, "long flags parse");
      Assert (L.Full_Paths and L.Apparent_Size, "long p s");
      Assert (L.No_Colors and L.Force_Colors, "long c C");
      Assert (L.No_Percent_Bars and L.Bars_On_Right, "long b B");
      Assert (L.Skip_Total and L.Ignore_Hidden, "long skip i");
      Assert (L.Only_Dir and not L.Only_File, "long D");
      Assert (L.Filecount and L.Reverse_Order and L.Screen_Reader,
              "long f r R");
      Assert (L.Dim and L.No_Progress, "long dim P");
      Assert (Only_F.Action = Run and Only_F.Only_File
                and not Only_F.Only_Dir, "--only-file");
   end Test_Boolean_Flags;

   procedure Test_Short_Boolean_Groups
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      A : constant Parse_Result := Parse ([1 => Arg ("-cis")]);
      B : constant Parse_Result := Parse ([1 => Arg ("-csr")]);
      C : constant Parse_Result := Parse ([1 => Arg ("-bBfiD")]);
      C2 : constant Parse_Result := Parse ([1 => Arg ("-fF")]);
      D : constant Parse_Result := Parse ([1 => Arg ("-cw80")]);
      E : constant Parse_Result := Parse ([1 => Arg ("-sd2")]);
      F : constant Parse_Result := Parse ([1 => Arg ("-PR")]);
      G : constant Parse_Result := Parse ([1 => Arg ("-cZ")]);
   begin
      Assert (A.Action = Run and A.No_Colors and A.Ignore_Hidden
                and A.Apparent_Size, "-cis");
      Assert (B.Action = Run and B.No_Colors and B.Apparent_Size
                and B.Reverse_Order, "-csr");
      Assert (C.Action = Run and C.No_Percent_Bars and C.Bars_On_Right
                and C.Filecount and C.Ignore_Hidden and C.Only_Dir
                and not C.Only_File, "-bBfiD");
      Assert (C2.Action = Run and C2.Filecount and C2.Only_File
                and not C2.Only_Dir, "-fF");
      Assert (D.Action = Run and D.No_Colors
                and D.Terminal_Width = 80, "-cw80");
      Assert (E.Action = Run and E.Apparent_Size and E.Depth = 2,
              "-sd2");
      Assert (F.Action = Run and F.No_Progress and F.Screen_Reader,
              "-PR");
      Bad (G, "-cZ");
   end Test_Short_Boolean_Groups;

   procedure Test_Value_Forms
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      A : constant Parse_Result := Parse ([1 => Arg ("-d"), 2 => Arg ("2")]);
      B : constant Parse_Result := Parse ([1 => Arg ("-d2")]);
      C : constant Parse_Result := Parse ([1 => Arg ("-d=2")]);
      D : constant Parse_Result := Parse ([1 => Arg ("--depth=2")]);
      E : constant Parse_Result := Parse ([1 => Arg ("--depth"), 2 => Arg ("2")]);
      F : constant Parse_Result := Parse ([1 => Arg ("-n0")]);
      G : constant Parse_Result := Parse ([1 => Arg ("-n"), 2 => Arg ("0")]);
      H : constant Parse_Result := Parse ([1 => Arg ("-w=60")]);
      I : constant Parse_Result := Parse
        ([1 => Arg ("--terminal-width=60")]);
      J : constant Parse_Result := Parse ([1 => Arg ("-T3")]);
      K : constant Parse_Result := Parse ([1 => Arg ("-S=0")]);
      L : constant Parse_Result := Parse (
        [1 => Arg ("-d1"), 2 => Arg ("--depth=4"),
         3 => Arg ("-d"), 4 => Arg ("2")]);
   begin
      Assert (A.Action = Run and A.Depth = 2 and A.Has_Depth, "-d 2");
      Assert (B.Action = Run and B.Depth = 2, "-d2");
      Assert (C.Action = Run and C.Depth = 2, "-d=2");
      Assert (D.Action = Run and D.Depth = 2, "--depth=2");
      Assert (E.Action = Run and E.Depth = 2, "--depth 2");
      Assert (F.Action = Run and F.Has_Number_Of_Lines
                and F.Number_Of_Lines = 0, "-n0 explicit zero");
      Assert (G.Action = Run and G.Has_Number_Of_Lines
                and G.Number_Of_Lines = 0, "-n 0 explicit zero");
      Assert (H.Action = Run and H.Terminal_Width = 60, "-w=60");
      Assert (I.Action = Run and I.Terminal_Width = 60,
              "--terminal-width=60");
      Assert (J.Action = Run and J.Threads = 3, "-T3");
      Assert (K.Action = Run and K.Stack_Size = 0, "-S=0");
      Assert (L.Action = Run and L.Depth = 2, "last depth wins");
   end Test_Value_Forms;

   procedure Test_Output_Formats
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      A : constant Parse_Result := Parse ([1 => Arg ("-o"), 2 => Arg ("si")]);
      B : constant Parse_Result := Parse ([1 => Arg ("-osi")]);
      C : constant Parse_Result := Parse ([1 => Arg ("-o=si")]);
      D : constant Parse_Result := Parse ([1 => Arg ("--output-format=SI")]);
      E : constant Parse_Result := Parse ([1 => Arg ("-o"), 2 => Arg ("b")]);
      F : constant Parse_Result := Parse ([1 => Arg ("-o"), 2 => Arg ("K")]);
      G : constant Parse_Result := Parse ([1 => Arg ("-o"), 2 => Arg ("m")]);
      H : constant Parse_Result := Parse ([1 => Arg ("-o"), 2 => Arg ("G")]);
      I : constant Parse_Result := Parse ([1 => Arg ("-o"), 2 => Arg ("t")]);
      J : constant Parse_Result := Parse ([1 => Arg ("-o"), 2 => Arg ("kb")]);
      K : constant Parse_Result := Parse ([1 => Arg ("-o"), 2 => Arg ("MB")]);
      L : constant Parse_Result := Parse ([1 => Arg ("-o"), 2 => Arg ("gb")]);
      M : constant Parse_Result := Parse ([1 => Arg ("-o"), 2 => Arg ("TB")]);
      N : constant Parse_Result := Parse
        ([1 => Arg ("-o"), 2 => Arg ("si"), 3 => Arg ("-ob")]);
   begin
      Assert (A.Action = Run and A.Format = Du_Calc.SI, "-o si");
      Assert (B.Action = Run and B.Format = Du_Calc.SI, "-osi");
      Assert (C.Action = Run and C.Format = Du_Calc.SI, "-o=si");
      Assert (D.Action = Run and D.Format = Du_Calc.SI, "--output SI");
      Assert (E.Action = Run and E.Format = Du_Calc.B, "-o b");
      Assert (F.Action = Run and F.Format = Du_Calc.K, "-o K");
      Assert (G.Action = Run and G.Format = Du_Calc.M, "-o m");
      Assert (H.Action = Run and H.Format = Du_Calc.G, "-o G");
      Assert (I.Action = Run and I.Format = Du_Calc.T, "-o t");
      Assert (J.Action = Run and J.Format = Du_Calc.KB, "-o kb");
      Assert (K.Action = Run and K.Format = Du_Calc.MB, "-o MB");
      Assert (L.Action = Run and L.Format = Du_Calc.GB, "-o gb");
      Assert (M.Action = Run and M.Format = Du_Calc.TB, "-o TB");
      Assert (N.Action = Run and N.Format = Du_Calc.B, "last format wins");
   end Test_Output_Formats;

   procedure Test_Min_Size_Forms
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      A : constant Parse_Result := Parse ([1 => Arg ("-z"), 2 => Arg ("3000")]);
      B : constant Parse_Result := Parse ([1 => Arg ("-z5K")]);
      C : constant Parse_Result := Parse ([1 => Arg ("-z=5K")]);
      D : constant Parse_Result := Parse ([1 => Arg ("--min-size=1M")]);
      E : constant Parse_Result := Parse ([1 => Arg ("--min-size"), 2 => Arg ("1KiB")]);
      F : constant Parse_Result := Parse ([1 => Arg ("-z"), 2 => Arg ("1MB")]);
      G : constant Parse_Result := Parse ([1 => Arg ("-z"), 2 => Arg ("0")]);
      B1 : constant Parse_Result := Parse ([1 => Arg ("-z"), 2 => Arg ("1.5K")]);
      B2 : constant Parse_Result := Parse ([1 => Arg ("-z"), 2 => Arg ("abc")]);
      B3 : constant Parse_Result := Parse ([1 => Arg ("-z")]);
      B4 : constant Parse_Result := Parse (
        [1 => Arg ("-z"), 2 => Arg ("99999999999999999999")]);
      B5 : constant Parse_Result := Parse ([1 => Arg ("-z"), 2 => Arg ("-1")]);
   begin
      Assert (A.Action = Run and A.Has_Min_Size and A.Min_Size = 3000,
              "-z 3000");
      Assert (B.Action = Run and B.Min_Size = 5120, "-z5K");
      Assert (C.Action = Run and C.Min_Size = 5120, "-z=5K");
      Assert (D.Action = Run and D.Min_Size = 1048576, "--min-size=1M");
      Assert (E.Action = Run and E.Min_Size = 1024, "1KiB");
      Assert (F.Action = Run and F.Min_Size = 1000000, "1MB decimal");
      Assert (G.Action = Run and G.Has_Min_Size and G.Min_Size = 0,
              "-z 0 explicit");
      Bad (B1, "-z 1.5K");
      Bad (B2, "-z abc");
      Bad (B3, "-z missing");
      Bad (B4, "-z overflow");
      Bad (B5, "-z -1");
   end Test_Min_Size_Forms;

   procedure Test_Paths_And_Double_Dash
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      A : constant Parse_Result := Parse
        ([1 => Arg ("first"), 2 => Arg ("-c"), 3 => Arg ("second"),
          4 => Arg ("-d"), 5 => Arg ("1"), 6 => Arg ("third")]);
      B : constant Parse_Result := Parse
        ([1 => Arg ("--"), 2 => Arg ("--help"), 3 => Arg ("-V"),
          4 => Arg ("-x")]);
      C : constant Parse_Result := Parse ([1 => Arg ("-")]);
      D : constant Parse_Result := Parse
        ([1 => Arg ("--"), 2 => Arg ("--depth=2")]);
   begin
      Assert (A.Action = Run and Natural (A.Paths.Length) = 3,
              "three paths");
      Assert (To_String (A.Paths.Element (1)) = "first"
                and then To_String (A.Paths.Element (2)) = "second"
                and then To_String (A.Paths.Element (3)) = "third",
              "paths keep order with flags interspersed");
      Assert (A.No_Colors and A.Depth = 1, "flags after path apply");
      Assert (B.Action = Run
                and then Natural (B.Paths.Length) = 3
                and then To_String (B.Paths.Element (1)) = "--help"
                and then To_String (B.Paths.Element (2)) = "-V"
                and then To_String (B.Paths.Element (3)) = "-x",
              "-- passes option-like arguments as paths");
      Assert (C.Action = Run
                and then Natural (C.Paths.Length) = 1
                and then To_String (C.Paths.Element (1)) = "-",
              "lone dash is a path");
      Assert (D.Action = Run
                and then Natural (D.Paths.Length) = 1
                and then To_String (D.Paths.Element (1)) = "--depth=2",
              "-- makes --depth=2 a path");
   end Test_Paths_And_Double_Dash;

   procedure Test_Bad_Arguments
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Bad (Parse ([1 => Arg ("--nope")]), "--nope");
      Bad (Parse ([1 => Arg ("-Q")]), "-Q");
      Bad (Parse ([1 => Arg ("-cQ")]), "-cQ");
      Bad (Parse ([1 => Arg ("")]), "empty path");
      Bad (Parse ([1 => Arg ("--depth")]), "--depth missing value");
      Bad (Parse ([1 => Arg ("-d")]), "-d missing value");
      Bad (Parse ([1 => Arg ("--depth=abc")]), "--depth=abc");
      Bad (Parse ([1 => Arg ("-d"), 2 => Arg ("-1")]), "-d -1");
      Bad (Parse ([1 => Arg ("-d99999999999999999999")]), "depth overflow");
      Bad (Parse ([1 => Arg ("-n"), 2 => Arg ("abc")]), "-n abc");
      Bad (Parse ([1 => Arg ("-w0")]), "-w0");
      Bad (Parse ([1 => Arg ("-w"), 2 => Arg ("abc")]), "-w abc");
      Bad (Parse ([1 => Arg ("-T0")]), "-T0");
      Bad (Parse ([1 => Arg ("-T"), 2 => Arg ("abc")]), "-T abc");
      Bad (Parse ([1 => Arg ("-S"), 2 => Arg ("-1")]), "-S -1");
      Bad (Parse ([1 => Arg ("-o"), 2 => Arg ("bogus")]), "-o bogus");
      Bad (Parse ([1 => Arg ("-o")]), "-o missing");
      Bad (Parse ([1 => Arg ("--skip-total=true")]), "bool with value");
      Bad (Parse ([1 => Arg ("--full-paths=1")]), "long bool with value");
      Bad (Parse ([1 => Arg ("-D"), 2 => Arg ("-F")]),
          "-D and -F conflict");
      Bad (Parse ([1 => Arg ("--only-dir"), 2 => Arg ("--only-file")]),
          "long -D -F conflict");
      Bad (Parse ([1 => Arg ("x"), 2 => Arg ("--bad")]),
          "bad after path");
   end Test_Bad_Arguments;

   procedure Test_Help_Version_Precedence
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      A : constant Parse_Result := Parse ([1 => Arg ("-h")]);
      B : constant Parse_Result := Parse ([1 => Arg ("--help")]);
      C : constant Parse_Result := Parse ([1 => Arg ("-V")]);
      D : constant Parse_Result := Parse ([1 => Arg ("--version")]);
      E : constant Parse_Result := Parse
        ([1 => Arg ("path"), 2 => Arg ("--help")]);
      F : constant Parse_Result := Parse
        ([1 => Arg ("--help"), 2 => Arg ("--bad")]);
      G : constant Parse_Result := Parse
        ([1 => Arg ("path"), 2 => Arg ("-V")]);
      H : constant Parse_Result := Parse
        ([1 => Arg ("-V"), 2 => Arg ("--bad")]);
      I : constant Parse_Result := Parse
        ([1 => Arg ("--bad"), 2 => Arg ("--help")]);
      J : constant Parse_Result := Parse
        ([1 => Arg ("-V"), 2 => Arg ("-h")]);
      K : constant Parse_Result := Parse
        ([1 => Arg ("-h"), 2 => Arg ("-V")]);
      L : constant Parse_Result := Parse ([1 => Arg ("-ch")]);
      M : constant Parse_Result := Parse ([1 => Arg ("--help=x")]);
   begin
      Assert (A.Action = Show_Help and B.Action = Show_Help, "-h/--help");
      Assert (C.Action = Show_Version and D.Action = Show_Version,
              "-V/--version");
      Assert (E.Action = Show_Help, "help after path");
      Assert (F.Action = Show_Help, "help before bad");
      Assert (G.Action = Show_Version, "version after path");
      Assert (H.Action = Show_Version, "version before bad");
      Bad (I, "bad before help");
      Assert (J.Action = Show_Version, "first of -V -h wins");
      Assert (K.Action = Show_Help, "first of -h -V wins");
      Assert (L.Action = Show_Help, "-ch reaches help");
      Bad (M, "--help=x");
   end Test_Help_Version_Precedence;

   procedure Test_Text_Content
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Help : constant String := Help_Text;
   begin
      Assert (Same (Version, Tui_Du_Config.Crate_Version),
              "version matches alire.toml");
      Assert (Same (Version_Text, "tui-du " & Version), "version banner");
      Assert (Contains (Help, "Usage: tui-du [OPTIONS] [PATH]..."),
              "usage line");
      Assert (Contains (Help, "-h, --help"), "help flag");
      Assert (Contains (Help, "-V, --version"), "version flag");
      Assert (Contains (Help, "--depth"), "depth listed");
      Assert (Contains (Help, "--number-of-lines"), "lines listed");
      Assert (Contains (Help, "--full-paths"), "paths listed");
      Assert (Contains (Help, "--apparent-size"), "apparent listed");
      Assert (Contains (Help, "--no-colors"), "no colors listed");
      Assert (Contains (Help, "--force-colors"), "force colors listed");
      Assert (Contains (Help, "--dim"), "dim listed");
      Assert (Contains (Help, "--no-percent-bars"), "bars listed");
      Assert (Contains (Help, "--bars-on-right"), "bars right listed");
      Assert (Contains (Help, "--min-size"), "min size listed");
      Assert (Contains (Help, "--screen-reader"), "reader listed");
      Assert (Contains (Help, "--skip-total"), "skip total listed");
      Assert (Contains (Help, "--filecount"), "filecount listed");
      Assert (Contains (Help, "--ignore-hidden"), "hidden listed");
      Assert (Contains (Help, "--terminal-width"), "width listed");
      Assert (Contains (Help, "--no-progress"), "progress listed");
      Assert (Contains (Help, "--only-dir"), "only dir listed");
      Assert (Contains (Help, "--only-file"), "only file listed");
      Assert (Contains (Help, "--output-format"), "format listed");
      Assert (Contains (Help, "--stack-size"), "stack listed");
      Assert (Contains (Help, "--threads"), "threads listed");
      Assert (Contains (Help, "Exit status"), "exit status listed");
   end Test_Text_Content;

end Test_Cli;
