with Ada.Strings;
with Ada.Strings.Fixed;
with AUnit.Assertions;
with Du_Calc;

package body Test_Calc is

   use AUnit.Assertions;
   use Du_Calc;

   subtype Fmt_Kind is Du_Calc.Format_Kind;
   Max : constant Du_Calc.Size_Value := Du_Calc.Max_Size;

   function LL (N : Long_Long_Integer) return String is
     (Ada.Strings.Fixed.Trim
        (Long_Long_Integer'Image (N), Ada.Strings.Both));

   function NN (N : Natural) return String is
     (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Both));

   function Img (Size : Du_Calc.Size_Value; Fmt : Fmt_Kind) return String is
      B : Du_Calc.Text_Buffer;
   begin
      Du_Calc.Format_Size (Size, Fmt, B);
      return B.Data (1 .. B.Len);
   end Img;

   procedure Same (Got, Want, Msg : String) is
   begin
      Assert (Got = Want,
              Msg & ": got [" & Got & "] want [" & Want & "]");
   end Same;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine
        (T, Test_Format_All'Access, "Format_Size table across all formats");
      Register_Routine
        (T, Test_Parse_Inputs'Access, "Parse_Size and Parse_Format edges");
      Register_Routine
        (T, Test_Percent'Access, "Percent banker's rounding edges");
      Register_Routine
        (T, Test_Bar'Access, "Bar_Solid extents and zero/max edges");
      Register_Routine
        (T, Test_Costs_And_Saturation'Access,
         "Saturating sums and scan cost rules");
      Register_Routine
        (T, Test_Layout'Access, "Layout arithmetic and truncation budgets");
   end Register_Tests;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Test_Calc");
   end Name;

   overriding function Location (T : Test_Case)
     return AUnit.Test_Info.Tested_Location
   is
      pragma Unreferenced (T);
   begin
      return (Tested_File => null, Tested_Line => -1,
              Tested_Column => -1, Tested_Name => null);
   end Location;

   procedure Test_Format_All
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Same (Img (0, Auto), "0B", "auto 0");
      Same (Img (1, Auto), "1B", "auto 1");
      Same (Img (999, Auto), "999B", "auto 999");
      Same (Img (1000, Auto), "1000B", "auto 1000");
      Same (Img (1023, Auto), "1023B", "auto 1023");
      Same (Img (1024, Auto), "1.0Ki", "auto 1024");
      Same (Img (1049, Auto), "1.0Ki", "auto 1049");
      Same (Img (1075, Auto), "1.0Ki", "auto 1075");
      Same (Img (1076, Auto), "1.1Ki", "auto 1076");
      Same (Img (1099, Auto), "1.1Ki", "auto 1099");
      Same (Img (1126, Auto), "1.1Ki", "auto 1126");
      Same (Img (1152, Auto), "1.1Ki", "auto 1152 half even");
      Same (Img (1280, Auto), "1.2Ki", "auto 1280 half even");
      Same (Img (1792, Auto), "1.8Ki", "auto 1792 half even");
      Same (Img (2047, Auto), "2.0Ki", "auto 2047");
      Same (Img (2048, Auto), "2.0Ki", "auto 2048");
      Same (Img (5120, Auto), "5.0Ki", "auto 5120");
      Same (Img (9999, Auto), "9.8Ki", "auto 9999");
      Same (Img (10239, Auto), "10Ki", "auto 10239");
      Same (Img (10240, Auto), "10Ki", "auto 10240");
      Same (Img (10752, Auto), "10Ki", "auto 10752 truncates");
      Same (Img (12000, Auto), "11Ki", "auto 12000");
      Same (Img (102400, Auto), "100Ki", "auto 102400");
      Same (Img (1048575, Auto), "1023Ki", "auto 1048575");
      Same (Img (1048576, Auto), "1.0Mi", "auto 1048576");
      Same (Img (1073741823, Auto), "1023Mi", "auto 2^30-1");
      Same (Img (1073741824, Auto), "1.0Gi", "auto 2^30");
      Same (Img (1099511627776, Auto), "1.0Ti", "auto 2^40");
      Same (Img (1125899906842624, Auto), "1.0Pi", "auto 2^50");
      Same (Img (Max, Auto), "8.0Ei", "auto max");
      Same (Img (999999999999999, Auto), "909Ti",
            "auto 999999999999999");

      Same (Img (0, SI), "0B", "si 0");
      Same (Img (999, SI), "999B", "si 999");
      Same (Img (1000, SI), "1.0K", "si 1000");
      Same (Img (1023, SI), "1.0K", "si 1023");
      Same (Img (5120, SI), "5.1K", "si 5120");
      Same (Img (9999, SI), "10K", "si 9999");
      Same (Img (102400, SI), "102K", "si 102400");
      Same (Img (1048575, SI), "1.0M", "si 1048575");
      Same (Img (1073741823, SI), "1.1G", "si 2^30-1");
      Same (Img (1099511627776, SI), "1.1T", "si 2^40");
      Same (Img (1125899906842624, SI), "1.1P", "si 2^50");
      Same (Img (999999999999999, SI), "999T", "si 999999999999999");
      Same (Img (Max, SI), "9.2E", "si max");

      Same (Img (0, B), "0B", "b 0");
      Same (Img (1024, B), "1024B", "b 1024");
      Same (Img (Max, B), "9223372036854775807B", "b max");
      Same (Img (0, K), "0Ki", "k 0");
      Same (Img (1023, K), "0Ki", "k 1023");
      Same (Img (1024, K), "1Ki", "k 1024");
      Same (Img (12000, K), "11Ki", "k 12000");
      Same (Img (Max, K), "9007199254740991Ki", "k max");
      Same (Img (1048576, M), "1Mi", "m 1Mi");
      Same (Img (Max, M), "8796093022207Mi", "m max");
      Same (Img (1073741824, G), "1Gi", "g 1Gi");
      Same (Img (Max, G), "8589934591Gi", "g max");
      Same (Img (1099511627776, Du_Calc.T), "1Ti", "t 1Ti");
      Same (Img (Max, Du_Calc.T), "8388607Ti", "t max");
      Same (Img (999, KB), "0K", "kb 999");
      Same (Img (1000, KB), "1K", "kb 1000");
      Same (Img (5120, KB), "5K", "kb 5120");
      Same (Img (1048575, KB), "1048K", "kb 1048575");
      Same (Img (Max, KB), "9223372036854775K", "kb max");
      Same (Img (1048576, MB), "1M", "mb 1048576");
      Same (Img (Max, MB), "9223372036854M", "mb max");
      Same (Img (1000000000, GB), "1G", "gb 1G");
      Same (Img (Max, GB), "9223372036G", "gb max");
      Same (Img (1000000000000, TB), "1T", "tb 1T");
      Same (Img (Max, TB), "9223372T", "tb max");
   end Test_Format_All;

   procedure Test_Parse_Inputs
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);

      procedure Expect_Size (S, Expected : String) is
         V  : Size_Value := 99;
         Ok : Boolean := False;
      begin
         Parse_Size (S, V, Ok);
         Assert (Ok, "Parse_Size should accept [" & S & "]");
         Same (LL (Long_Long_Integer (V)), Expected,
               "Parse_Size [" & S & "]");
      end Expect_Size;

      procedure Reject_Size (S : String) is
         V  : Size_Value := 1;
         Ok : Boolean := True;
      begin
         Parse_Size (S, V, Ok);
         Assert (not Ok, "Parse_Size should reject [" & S & "]");
         Assert (V = 0, "rejected value resets to zero");
      end Reject_Size;

      procedure Expect_Fmt (S : String; Want : Fmt_Kind) is
         F  : Fmt_Kind := Auto;
         Ok : Boolean := False;
      begin
         Parse_Format (S, F, Ok);
         Assert (Ok and then F = Want, "Parse_Format [" & S & "]");
      end Expect_Fmt;

      procedure Reject_Fmt (S : String) is
         F  : Fmt_Kind := Auto;
         Ok : Boolean := True;
      begin
         Parse_Format (S, F, Ok);
         Assert (not Ok, "Parse_Format should reject [" & S & "]");
      end Reject_Fmt;
   begin
      Expect_Size ("0", "0");
      Expect_Size ("1025", "1025");
      Expect_Size ("1025B", "1025");
      Expect_Size ("1b", "1");
      Expect_Size ("5K", "5120");
      Expect_Size ("5k", "5120");
      Expect_Size ("5Ki", "5120");
      Expect_Size ("5KiB", "5120");
      Expect_Size ("5kib", "5120");
      Expect_Size ("5KB", "5000");
      Expect_Size ("5kb", "5000");
      Expect_Size ("5Kb", "5000");
      Expect_Size ("5kB", "5000");
      Expect_Size ("1m", "1048576");
      Expect_Size ("1Mi", "1048576");
      Expect_Size ("1MB", "1000000");
      Expect_Size ("1g", "1073741824");
      Expect_Size ("1GB", "1000000000");
      Expect_Size ("1t", "1099511627776");
      Expect_Size ("1TB", "1000000000000");
      Expect_Size ("9223372036854775807", "9223372036854775807");
      Expect_Size ("9007199254740991K", "9223372036854774784");
      Expect_Size ("0K", "0");

      Reject_Size ("");
      Reject_Size ("abc");
      Reject_Size ("K");
      Reject_Size ("1.5K");
      Reject_Size ("1KiBx");
      Reject_Size ("1X");
      Reject_Size ("1KiX");
      Reject_Size ("1 b");
      Reject_Size ("+1");
      Reject_Size ("-1");
      Reject_Size (" 1");
      Reject_Size ("1 ");
      Reject_Size ("99999999999999999999");
      Reject_Size ("9223372036854775808");
      Reject_Size ("9007199254740992K");
      Reject_Size ("1i");
      Reject_Size ("1BiB");
      Reject_Size ("1BB");

      Expect_Fmt ("si", SI);
      Expect_Fmt ("SI", SI);
      Expect_Fmt ("B", B);
      Expect_Fmt ("K", K);
      Expect_Fmt ("m", M);
      Expect_Fmt ("g", G);
      Expect_Fmt ("T", Du_Calc.T);
      Expect_Fmt ("kb", KB);
      Expect_Fmt ("MB", MB);
      Expect_Fmt ("gb", GB);
      Expect_Fmt ("TB", TB);
      Reject_Fmt ("");
      Reject_Fmt ("auto");
      Reject_Fmt ("b2");
      Reject_Fmt ("kib");
      Reject_Fmt ("kibibyte");
   end Test_Parse_Inputs;

   procedure Test_Percent
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Same (NN (Percent_Rounded (0, 0)), "0", "0/0");
      Same (NN (Percent_Rounded (5, 0)), "0", "5/0");
      Same (NN (Percent_Rounded (0, 10)), "0", "0/10");
      Same (NN (Percent_Rounded (1, 1)), "100", "1/1");
      Same (NN (Percent_Rounded (5, 3)), "100", "part > whole");
      Same (NN (Percent_Rounded (1, 200)), "0", "0.5 to even 0");
      Same (NN (Percent_Rounded (3, 200)), "2", "1.5 to even 2");
      Same (NN (Percent_Rounded (5, 200)), "2", "2.5 to even 2");
      Same (NN (Percent_Rounded (7, 200)), "4", "3.5 to even 4");
      Same (NN (Percent_Rounded (11, 200)), "6", "5.5 to even 6");
      Same (NN (Percent_Rounded (13, 200)), "6", "6.5 to even 6");
      Same (NN (Percent_Rounded (19, 200)), "10", "9.5 to even 10");
      Same (NN (Percent_Rounded (1, 3)), "33", "1/3");
      Same (NN (Percent_Rounded (2, 3)), "67", "2/3");
      Same (NN (Percent_Rounded (1, 8)), "12", "12.5 even");
      Same (NN (Percent_Rounded (3, 8)), "38", "37.5 even");
      Same (NN (Percent_Rounded (500, 27044)), "2", "2%");
      Same (NN (Percent_Rounded (1000, 27044)), "4", "4%");
      Same (NN (Percent_Rounded (4000, 27044)), "15", "15%");
      Same (NN (Percent_Rounded (12000, 27044)), "44", "44%");
      Same (NN (Percent_Rounded (Max, Max)), "100", "max/max");
      Same (NN (Percent_Rounded (Max - 1, Max)), "100",
            "max-1/max rounds 100");
      Same (NN (Percent_Rounded (1, Max)), "0", "1/max");
      Same (NN (Percent_Rounded (Max / 2, Max)), "50", "half/max to 50");
   end Test_Percent;

   procedure Test_Bar
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Same (NN (Bar_Solid (100, 100, 0)), "0", "cap 0");
      Same (NN (Bar_Solid (0, 0, 10)), "1", "zero total");
      Same (NN (Bar_Solid (0, 100, 10)), "1", "zero size");
      Same (NN (Bar_Solid (100, 100, 10)), "10", "full");
      Same (NN (Bar_Solid (200, 100, 10)), "10", "over total");
      Same (NN (Bar_Solid (2, 6, 51)), "18", "exact ratio floor+1");
      Same (NN (Bar_Solid (1, 6, 51)), "9", "1/6 cap 51");
      Same (NN (Bar_Solid (4, 6, 51)), "35", "4/6 cap 51");
      Same (NN (Bar_Solid (1, 200, 74)), "1", "tiny");
      Same (NN (Bar_Solid (3, 200, 74)), "2", "3/200 cap 74");
      Same (NN (Bar_Solid (19, 200, 74)), "8", "19/200 cap 74");
      Same (NN (Bar_Solid (500, 27044, 47)), "1", "hidden");
      Same (NN (Bar_Solid (1000, 27044, 47)), "2", "eps");
      Same (NN (Bar_Solid (1096, 27044, 47)), "2", "other");
      Same (NN (Bar_Solid (4000, 27044, 47)), "7", "alpha");
      Same (NN (Bar_Solid (7000, 27044, 47)), "13", "gamma");
      Same (NN (Bar_Solid (9224, 27044, 47)), "17", "sub");
      Same (NN (Bar_Solid (12000, 27044, 47)), "21", "beta");
      Same (NN (Bar_Solid (27044, 27044, 47)), "47", "root");
      Same (NN (Bar_Solid (1, Max, 1)), "1", "tiny vs max");
      Same (NN (Bar_Solid (Max, Max, 100)), "100", "max root");
      Same (NN (Bar_Solid (Max / 2, Max, 100)), "50", "half max cap 100");
   end Test_Bar;

   procedure Test_Costs_And_Saturation
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Same (LL (Add_Saturating (1, 2)), "3", "1+2");
      Same (LL (Add_Saturating (Max, Max)), LL (Max), "max+max saturates");
      Same (LL (Add_Saturating (Max - 1, 1)), LL (Max), "max-1+1");
      Same (LL (Add_Saturating (Max, 0)), LL (Max), "max+0");
      Same (LL (Add_Saturating (0, 0)), "0", "0+0");
      Same (LL (Block_Bytes (0)), "0", "blocks 0");
      Same (LL (Block_Bytes (-4)), "0", "negative blocks");
      Same (LL (Block_Bytes (8)), "4096", "8 blocks");
      Same (LL (Block_Bytes (Max / 512)), LL ((Max / 512) * 512),
            "max whole blocks");
      Same (LL (Block_Bytes (Max / 512 + 1)), LL (Max),
            "blocks saturate");
      Same (LL (Dir_Cost (True, False, 224, 0)), "224", "dir apparent");
      Same (LL (Dir_Cost (False, False, 224, 8)), "4096", "dir disk");
      Same (LL (Dir_Cost (True, True, 224, 8)), "0", "dir filecount");
      Same (LL (Dir_Cost (True, False, -5, 0)), "0", "dir negative stat");
      Same (LL (Non_Dir_Cost (True, False, True, False, 4000, 8)),
            "4000", "file apparent");
      Same (LL (Non_Dir_Cost (False, False, True, False, 4000, 8)),
            "4096", "file disk");
      Same (LL (Non_Dir_Cost (True, True, True, False, 4000, 8)),
            "1", "nested file filecount");
      Same (LL (Non_Dir_Cost (True, True, True, True, 4000, 8)),
            "0", "top file filecount quirk");
      Same (LL (Non_Dir_Cost (True, True, False, False, 18, 0)),
            "0", "symlink filecount");
      Same (LL (Filecount_Step (True, False)), "1", "filecount step");
      Same (LL (Filecount_Step (True, True)), "0", "root file step");
      Same (LL (Filecount_Step (False, False)), "0", "symlink step");
   end Test_Costs_And_Saturation;

   procedure Test_Layout
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Same (NN (Min_Natural (3, 5)), "3", "min");
      Same (NN (Max_Natural (3, 5)), "5", "max");
      Same (NN (Digit_Count (0)), "1", "digits 0");
      Same (NN (Digit_Count (9)), "1", "digits 9");
      Same (NN (Digit_Count (10)), "2", "digits 10");
      Same (NN (Digit_Count (1048576)), "7", "digits 2^20");
      Same (NN (Size_Column_Width (0)), "1", "size col 0");
      Same (NN (Size_Column_Width (5)), "5", "size col 5");
      Same (NN (Tree_Cell_Width (3, 9)), "19", "tree delta");
      Same (NN (Tree_Cell_Width (1, 9)), "15", "tree flat");
      Same (NN (Tree_Cell_Width (0, 7)), "11", "tree root");
      Same (NN (Connector_Rel (3, 0)), "6", "rel depth 3");
      Same (NN (Connector_Rel (3, 1)), "4", "rel skip");
      Same (NN (Connector_Rel (1, 1)), "0", "rel flat skip");
      Same (NN (Prefix_Length (6)), "10", "prefix");
      Same (NN (Left_Width (5, 19)), "25", "left width");
      Same (NN (Bar_Capacity (80, 5, 19)), "47", "capacity w80");
      Same (NN (Bar_Capacity (34, 5, 19)), "1", "capacity w34");
      Same (NN (Bar_Capacity (33, 5, 19)), "0", "capacity w33");
      Same (NN (Bar_Capacity (50, 5, 19)), "17", "capacity w50");
      Same (NN (Bar_Capacity (0, 5, 19)), "0", "zero width");
      Same (NN (Tree_Budget (40, 5)), "34", "tree budget");
      Same (NN (Tree_Budget (5, 5)), "0", "tiny tree budget");
      Same (NN (Tree_Budget (0, 0)), "0", "zero tree budget");
      Same (NN (Name_Budget (34, 6)), "24", "name budget");
      Same (NN (Name_Budget (34, 10)), "20", "name budget deep");
      Same (NN (Name_Budget (4, 0)), "0", "no name budget");
      Same (NN (Truncate_Length (9, 24)), "9", "no trunc");
      Same (NN (Truncate_Length (38, 24)), "24", "trunc 24");
      Same (NN (Truncate_Length (9, 0)), "0", "trunc 0");
      Same (NN (Truncate_Length (9, 1)), "1", "trunc 1");
      Same (NN (Truncate_Length (9, 2)), "2", "trunc 2");
      Same (NN (Truncate_Prefix_Length (38, 24)), "22", "trunc prefix 22");
      Same (NN (Truncate_Prefix_Length (9, 24)), "9", "trunc prefix none");
      Same (NN (Truncate_Prefix_Length (9, 1)), "1", "trunc prefix 1");
      Same (NN (Truncate_Prefix_Length (9, 2)), "0", "trunc prefix 2");
      Same (NN (Truncate_Prefix_Length (9, 3)), "1", "trunc prefix 3");
      Same (NN (Pad_Count (5, 8)), "3", "pad 3");
      Same (NN (Pad_Count (8, 5)), "0", "pad none");
      Same (NN (Field_Width (5, 8)), "8", "field width");
      Same (NN (Field_Width (8, 5)), "8", "field text wider");
      Same (NN (Screen_Reader_Line_Width (9, 1, 5)), "22",
            "screen reader width");
      Same (NN (Tree_Column_Pos (5)), "6", "tree column pos");
      Same (NN (Name_Column_Pos (6, 6)), "16", "name column pos");
      Same (NN (Bar_Left_Pos (25)), "25", "bar left pos");
      Same (NN (Bar_Right_Pos (25, 47)), "74", "bar right pos");
      Same (NN (Pct_Pos (74)), "76", "pct pos");
      Same (NN (Reader_Depth_Pos (9)), "10", "reader depth pos");
      Same (NN (Reader_Size_Pos (9, 1)), "12", "reader size pos");
      Same (NN (Reader_Pct_Pos (9, 1, 5)), "18", "reader pct pos");
      Same (NN (Depth_After_Skip (3, True)), "2", "skip depth");
      Same (NN (Depth_After_Skip (0, True)), "0", "skip root");
      Same (NN (Depth_After_Skip (2, False)), "2", "keep depth");
      Same (Shade_Level'Image (Shade_For_Depth (1)), "SHADE_LIGHT",
            "shade 1 light");
      Same (Shade_Level'Image (Shade_For_Depth (2)), "SHADE_MEDIUM",
            "shade 2 medium");
      Same (Shade_Level'Image (Shade_For_Depth (3)), "SHADE_DARK",
            "shade 3 dark");
      Same (Shade_Level'Image (Shade_For_Depth (99)), "SHADE_DARK",
            "shade deep dark");
      Same (NN (Extent_Growth (4, 17)), "13", "growth");
      Same (NN (Extent_Growth (10, 10)), "0", "no growth");
      Same (NN (Extent_Growth (17, 4)), "0", "negative growth");
   end Test_Layout;

end Test_Calc;
