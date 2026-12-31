with Ada.Directories;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with AUnit.Assertions;
with Du_Calc;
with Du_Render;
with Du_Tree;
with Tui.Buffer;
with Tui.Symbols;
with Tui.Testing;

package body Test_Render is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use Du_Tree;

   G_Top    : constant String := Tui.Symbols.UTF8 (16#250C#);
   G_Bot    : constant String := Tui.Symbols.UTF8 (16#2514#);
   G_Tee    : constant String := Tui.Symbols.UTF8 (16#251C#);
   G_Hor    : constant String := Tui.Symbols.UTF8 (16#2500#);
   G_Up     : constant String := Tui.Symbols.UTF8 (16#2534#);
   G_Down   : constant String := Tui.Symbols.UTF8 (16#252C#);
   G_Ver    : constant String := Tui.Symbols.UTF8 (16#2502#);
   G_Full   : constant String := Tui.Symbols.UTF8 (16#2588#);
   G_Light  : constant String := Tui.Symbols.UTF8 (16#2591#);
   G_Medium : constant String := Tui.Symbols.UTF8 (16#2592#);
   G_Dark   : constant String := Tui.Symbols.UTF8 (16#2593#);
   ESC      : constant Character := Character'Val (27);

   function Build_Fixture return Tree is
      T    : Tree;
      Root : Natural;
      P    : constant String := "tests/fixtures/tree";
   begin
      T.Root_Id := 0;
      Root := Add_Node (T, "tree", P, Dir_Node, 27044, 0, 0);
      T.Root_Id := Root;
      declare
         Id : Natural;
      begin
         Id := Add_Node (T, ".hidden", P & "/.hidden", File_Node,
                         500, 1, Root);
         Id := Add_Node (T, "other", P & "/other", Dir_Node, 1096, 1, Root);
         Id := Add_Node (T, "eps.txt", P & "/other/eps.txt", File_Node,
                         1000, 2, Id);
         Id := Add_Node (T, "alpha.txt", P & "/alpha.txt", File_Node,
                         4000, 1, Root);
         Id := Add_Node (T, "sub", P & "/sub", Dir_Node, 9224, 1, Root);
         declare
            Sub_Id : constant Natural := Id;
         begin
            Id := Add_Node (T, "deep", P & "/sub/deep", Dir_Node,
                            2096, 2, Sub_Id);
            Id := Add_Node (T, "delta.dat", P & "/sub/deep/delta.dat",
                            File_Node, 2000, 3, Id);
            Id := Add_Node (T, "gamma.log", P & "/sub/gamma.log",
                            File_Node, 7000, 2, Sub_Id);
         end;
         Id := Add_Node (T, "beta.bin", P & "/beta.bin", File_Node,
                         12000, 1, Root);
         pragma Unreferenced (Id);
      end;
      return T;
   end Build_Fixture;

   function Base_Cfg (Width : Positive := 80) return Du_Render.Config is
      C : Du_Render.Config;
   begin
      C.Width := Width;
      C.Height := 24;
      C.Colors := False;
      return C;
   end Base_Cfg;

   function Contains (Haystack, Needle : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Haystack, Needle) > 0;
   end Contains;

   procedure Same (Got, Want, Msg : String) is
   begin
      Assert (Got = Want, Msg & ": got [" & Got & "] want [" & Want & "]");
   end Same;

   function Line_Count (S : String) return Natural is
      N : Natural := 0;
   begin
      for C of S loop
         if C = ASCII.LF then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Line_Count;

   function Visible_Cols (S : String) return Natural is
      N : Natural := 0;
   begin
      for C of S loop
         if Character'Pos (C) not in 16#80# .. 16#BF# then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Visible_Cols;

   function Max_Line_Cols (S : String) return Natural is
      Best  : Natural := 0;
      Start : Positive := S'First;
   begin
      if S'Length = 0 then
         return 0;
      end if;
      for I in S'Range loop
         if S (I) = ASCII.LF then
            Best := Natural'Max (Best, Visible_Cols (S (Start .. I - 1)));
            Start := I + 1;
         end if;
      end loop;
      return Best;
   end Max_Line_Cols;

   function First_Line (S : String) return String is
   begin
      for I in S'Range loop
         if S (I) = ASCII.LF then
            return S (S'First .. I - 1);
         end if;
      end loop;
      return S;
   end First_Line;

   function Snapshot_Path (Name : String) return String is
      Root_Prefix : constant String :=
        (if Ada.Directories.Exists ("tests/run_all.sh")
           or else Ada.Directories.Exists ("tests/alire.toml")
         then "tests/"
         else "");
   begin
      return Root_Prefix & "snapshots/tui-du/" & Name;
   end Snapshot_Path;

   function Text_Of
     (T : Tree; Cfg : Du_Render.Config := Base_Cfg) return String
   is
      B : constant Tui.Buffer.Buffer := Du_Render.Draw_Buffer (T, Cfg);
   begin
      return Tui.Testing.To_Text (B);
   end Text_Of;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine
        (T, Test_Format_And_Formulas'Access,
         "Format_Size, percent and bar formulas");
      Register_Routine
        (T, Test_Layout_And_Connectors'Access,
         "Tree connectors, bars, filters and line counts");
      Register_Routine
        (T, Test_Full_Paths_And_Narrow'Access,
         "Full paths, truncation and narrow widths");
      Register_Routine
        (T, Test_Color_Emission'Access,
         "ANSI emission and deterministic palette");
      Register_Routine
        (T, Test_Snapshots'Access, "Text and SVG snapshot goldens");
   end Register_Tests;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Test_Render");
   end Name;

   overriding function Location (T : Test_Case)
     return AUnit.Test_Info.Tested_Location
   is
      pragma Unreferenced (T);
   begin
      return (Tested_File => null, Tested_Line => -1,
              Tested_Column => -1, Tested_Name => null);
   end Location;

   procedure Test_Format_And_Formulas
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
   begin
      Same (Du_Render.Format_Size (0, Du_Calc.Auto), "0B", "0 auto");
      Same (Du_Render.Format_Size (1024, Du_Calc.Auto), "1.0Ki", "1024 auto");
      Same (Du_Render.Format_Size (12000, Du_Calc.Auto), "11Ki", "12000 auto");
      Same (Du_Render.Format_Size (1000, Du_Calc.SI), "1.0K", "1000 si");
      Same (Du_Render.Format_Size (27044, Du_Calc.SI), "27K", "27044 si");
      Same (Du_Render.Format_Size (27044, Du_Calc.B), "27044B", "b");
      Same (Du_Render.Format_Size (12000, Du_Calc.K), "11Ki", "k");
      Same (Du_Render.Format_Size (27044, Du_Calc.KB), "27K", "kb");
      Same (Du_Render.Format_Size (27044, Du_Calc.M), "0Mi", "m");
      Same (Du_Render.Format_Size (27044, Du_Calc.MB), "0M", "mb");
      Same (Du_Render.Format_Size (27044, Du_Calc.G), "0Gi", "g");
      Same (Du_Render.Format_Size (27044, Du_Calc.GB), "0G", "gb");
      Same (Du_Render.Format_Size (27044, Du_Calc.T), "0Ti", "t");
      Same (Du_Render.Format_Size (27044, Du_Calc.TB), "0T", "tb");

      Assert (Du_Render.Percent_Rounded (500, 27044) = 2, "2%");
      Assert (Du_Render.Percent_Rounded (4000, 27044) = 15, "15%");
      Assert (Du_Render.Percent_Rounded (12000, 27044) = 44, "44%");
      Assert (Du_Render.Percent_Rounded (1, 200) = 0, "0.5 to 0");
      Assert (Du_Render.Percent_Rounded (3, 200) = 2, "1.5 to 2");
      Assert (Du_Render.Percent_Rounded (5, 200) = 2, "2.5 to 2");
      Assert (Du_Render.Percent_Rounded (1, 1) = 100, "100%");
      Assert (Du_Render.Percent_Rounded (0, 0) = 0, "0/0");

      Assert (Du_Render.Solid_Blocks (500, 27044, 47) = 1, "hidden bar");
      Assert (Du_Render.Solid_Blocks (4000, 27044, 47) = 7, "alpha bar");
      Assert (Du_Render.Solid_Blocks (9224, 27044, 47) = 17, "sub bar");
      Assert (Du_Render.Solid_Blocks (2, 6, 51) = 18, "filecount bar");
      Assert (Du_Render.Solid_Blocks (0, 0, 10) = 1, "zero total bar");
   end Test_Format_And_Formulas;

   procedure Test_Layout_And_Connectors
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      F  : constant Tree := Build_Fixture;
      Txt : constant String := Text_Of (F);
      Bb  : constant Du_Render.Config :=
        (No_Percent_Bars => True, others => <>);
      C_B : constant Du_Render.Config :=
        (Bars_On_Right => True, others => <>);
      C_R : constant Du_Render.Config :=
        (Reverse_Order => True, others => <>);
      C_SR : constant Du_Render.Config :=
        (Screen_Reader => True, others => <>);
      C_F : constant Du_Render.Config :=
        (Only_File => True, others => <>);
      C_D : constant Du_Render.Config :=
        (Only_Dir => True, others => <>);
      C_Skip : constant Du_Render.Config :=
        (Skip_Total => True, others => <>);
      C_N2 : constant Du_Render.Config :=
        (Has_Number_Of_Lines => True, Number_Of_Lines => 2,
         others => <>);
      C_N2S : constant Du_Render.Config :=
        (Has_Number_Of_Lines => True, Number_Of_Lines => 2,
         Skip_Total => True, others => <>);
   begin
      --  Default layout and connectors.
      Assert (Line_Count (Txt) = 10, "default ten rows");
      Assert (Contains (First_Line (Txt),
                        " 500B   " & G_Top & G_Hor & G_Hor & " .hidden"),
              "default first line prefix");
      Assert (Contains (First_Line (Txt), G_Ver & "   2%"),
              "default first line percent");
      Assert (Contains (Txt, G_Top & G_Hor & G_Hor & " .hidden"),
              "top-level first corner");
      Assert (Contains (Txt, G_Ver & " " & G_Top & G_Hor & G_Hor
                        & " eps.txt"), "nested corner");
      Assert (Contains (Txt, G_Tee & G_Hor & G_Up & " other"),
              "dir connector with children");
      Assert (Contains (Txt, G_Ver & "   " & G_Top & G_Hor & G_Hor
                        & " delta.dat"), "depth 3 corner");
      Assert (Contains (Txt, G_Ver & " " & G_Top & G_Hor & G_Up
                        & " deep"), "depth 2 dir connector");
      Assert (Contains (Txt, G_Top & G_Hor & G_Up & " tree"),
              "root connector");
      Assert (Contains (Txt, G_Full & G_Light),
              "ancestor shade after solid block");
      Assert (Max_Line_Cols (Txt) = 80, "default lines are width 80");
      Assert (Du_Render.To_ANSI (Du_Render.Draw_Buffer (F, Base_Cfg), False)
                = Txt, "plain ANSI equals To_Text");

      declare
         B_Txt : constant String := Text_Of (F, Bb);
      begin
         Assert (Line_Count (B_Txt) = 10, "-b ten rows");
         Assert (not Contains (B_Txt, G_Full), "-b has no solid bar");
         Assert (not Contains (B_Txt, G_Light), "-b has no shades");
         Assert (not Contains (B_Txt, "%"), "-b has no percent");
         Assert (Contains (B_Txt, G_Tee & G_Hor & G_Up & " other"),
                 "-b keeps tree connectors");
         Assert (Du_Render.To_ANSI
                   (Du_Render.Draw_Buffer (F, Bb), False) = B_Txt,
                 "-b plain ANSI equals To_Text");
      end;

      declare
         B_Txt : constant String := Text_Of (F, C_B);
         Start : Positive := B_Txt'First;
      begin
         Assert (Contains (B_Txt, G_Light & G_Light & G_Light
                           & G_Light & G_Light & G_Light & G_Light
                           & G_Light & G_Light & G_Light & G_Light
                           & G_Light & G_Light & G_Full & G_Full
                           & G_Full & G_Full & " " & G_Ver & "   7%"),
                 "-B shades precede solid blocks on the right");
         Assert (Contains (B_Txt, " " & G_Ver & "  15%"),
                 "-B keeps percent at right");
         for I in B_Txt'Range loop
            if B_Txt (I) = ASCII.LF then
               Assert (Visible_Cols (B_Txt (Start .. I - 1)) = 80,
                       "-B row width 80");
               Start := I + 1;
            end if;
         end loop;
      end;

      declare
         R_Txt : constant String := Text_Of (F, C_R);
      begin
         Assert (Line_Count (R_Txt) = 10, "-r ten rows");
         Assert (Contains (R_Txt, G_Bot & G_Hor & G_Down & " tree"),
                 "-r root connector reversed");
         Assert (Contains (R_Txt, G_Bot & G_Hor & G_Down & " deep"),
                 "-r dir connector reversed");
         Assert (Contains (R_Txt, G_Bot & G_Hor & G_Hor & " .hidden"),
                 "-r last child corner");
         Assert (Contains (First_Line (R_Txt),
                           G_Bot & G_Hor & G_Down & " tree"),
                 "-r root first");
      end;

      declare
         SR_Txt : constant String := Text_Of (F, C_SR);
      begin
         Assert (Line_Count (SR_Txt) = 10, "-R ten rows");
         Assert (not Contains (SR_Txt, G_Full), "-R no bars");
         Assert (not Contains (SR_Txt, G_Top), "-R no tree glyphs");
         Assert (not Contains (SR_Txt, G_Ver), "-R no bar separators");
         Assert (Contains (SR_Txt, ".hidden   1  500B   2%"),
                 "-R first row columns");
         Assert (Contains (SR_Txt, "gamma.log 2 6.8Ki  26%"),
                 "-R gamma columns");
         Assert (Contains (SR_Txt, " 26Ki 100%"), "-R root columns");
         Assert (Du_Render.To_ANSI
                   (Du_Render.Draw_Buffer (F, C_SR), False) = SR_Txt,
                 "-R plain ANSI equals To_Text");
      end;

      declare
         F_Txt : constant String := Text_Of (F, C_F);
         D_Txt : constant String := Text_Of (F, C_D);
      begin
         Assert (Line_Count (F_Txt) = 7, "-F files plus root");
         Assert (Contains (F_Txt, "2.0Ki   " & G_Tee & G_Hor & G_Hor
                           & " delta.dat"), "-F delta flat");
         Assert (not Contains (F_Txt, G_Ver & " " & G_Top & G_Hor
                               & G_Up & " deep"),
                 "-F hides directories");
         Assert (not Contains (F_Txt, G_Light),
                 "-F flattened rows have no ancestor shades");
         Assert (Line_Count (D_Txt) = 4, "-D dirs plus root");
         Assert (Contains (D_Txt, G_Tee & G_Hor & G_Up & " sub"),
                 "-D sub row");
         Assert (Contains (D_Txt, G_Ver & " " & G_Top & G_Hor & G_Hor
                           & " deep"), "-D deep row");
         Assert (not Contains (D_Txt, "alpha.txt"), "-D excludes files");
      end;

      declare
         S_Txt : constant String := Text_Of (F, C_Skip);
      begin
         Assert (Line_Count (S_Txt) = 9, "skip-total nine rows");
         Assert (not Contains (S_Txt, "tree"), "skip-total root absent");
         Assert (not Contains (S_Txt, G_Light)
                   and not Contains (S_Txt, G_Medium)
                   and not Contains (S_Txt, G_Dark),
                 "skip-total suppresses ancestor shades");
         Assert (Contains (First_Line (S_Txt),
                           " 500B " & G_Top & G_Hor & G_Hor & " .hidden"),
                 "skip-total top-level starts after one separator");
      end;

      declare
         N_Txt  : constant String := Text_Of (F, C_N2);
         NS_Txt : constant String := Text_Of (F, C_N2S);
      begin
         Assert (Line_Count (N_Txt) = 3, "n=2 has two entries plus root");
         Assert (Contains (N_Txt, G_Top & G_Hor & G_Hor & " sub"),
                 "n=2 includes sub");
         Assert (Contains (N_Txt, G_Tee & G_Hor & G_Hor & " beta.bin"),
                 "n=2 includes beta");
         Assert (not Contains (N_Txt, "alpha.txt"), "n=2 drops alpha");
         Assert (Line_Count (NS_Txt) = 2, "n=2 skip has two rows");
         Assert (not Contains (NS_Txt, "tree"), "n=2 skip no root");
      end;

      Assert (Du_Render.To_ANSI (Du_Render.Draw_Buffer (F, C_R), False)
                = Text_Of (F, C_R), "-r plain ANSI equals To_Text");
      Assert (Du_Render.To_ANSI (Du_Render.Draw_Buffer (F, C_F), False)
                = Text_Of (F, C_F), "-F plain ANSI equals To_Text");
      Assert (Du_Render.To_ANSI (Du_Render.Draw_Buffer (F, C_D), False)
                = Text_Of (F, C_D), "-D plain ANSI equals To_Text");
      Assert (Du_Render.To_ANSI (Du_Render.Draw_Buffer (F, C_Skip), False)
                = Text_Of (F, C_Skip), "skip plain ANSI equals To_Text");
      Assert (Du_Render.To_ANSI (Du_Render.Draw_Buffer (F, C_B), False)
                = Text_Of (F, C_B), "-B plain ANSI equals To_Text");
   end Test_Layout_And_Connectors;

   procedure Test_Full_Paths_And_Narrow
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      F : constant Tree := Build_Fixture;
      P_Cfg : constant Du_Render.Config :=
        (Full_Paths => True, others => <>);
      P40 : constant Du_Render.Config :=
        (Full_Paths => True, Width => 40, others => <>);
      W40 : constant Du_Render.Config :=
        (Width => 40, others => <>);
      W34 : constant Du_Render.Config :=
        (Width => 34, others => <>);
      W33 : constant Du_Render.Config :=
        (Width => 33, others => <>);
      W20 : constant Du_Render.Config :=
        (Width => 20, others => <>);
      PTxt : constant String := Text_Of (F, P_Cfg);
      P40T : constant String := Text_Of (F, P40);
      W40T : constant String := Text_Of (F, W40);
      W34T : constant String := Text_Of (F, W34);
      W33T : constant String := Text_Of (F, W33);
      W20T : constant String := Text_Of (F, W20);
   begin
      Assert (Contains (PTxt, "tests/fixtures/tree/sub/deep/delta.dat"),
              "full path delta");
      Assert (Contains (PTxt, "tests/fixtures/tree"), "full path root");
      Assert (Contains (P40T, "tests/fixtures/tree/su.."),
              "-p w40 truncates with two dots");
      Assert (Max_Line_Cols (P40T) <= 40, "-p w40 fits width");

      Assert (Max_Line_Cols (W40T) <= 40, "w40 fits");
      Assert (Max_Line_Cols (W40T) = 40, "w40 fills rows");
      Assert (Contains (W40T, G_Full), "w40 has bars");
      Assert (Contains (W34T, G_Full), "w34 capacity 1 keeps bars");
      Assert (Max_Line_Cols (W34T) = 34, "w34 width 34");
      Assert (not Contains (W33T, G_Full), "w33 drops bars");
      Assert (not Contains (W33T, "%"), "w33 drops percent");
      Assert (Max_Line_Cols (W33T) <= 33, "w33 fits");
      Assert (Contains (W20T, "alpha..."), "w20 truncates alpha");
      Assert (Contains (W20T, "de.."), "w20 truncates delta name");
      Assert (Max_Line_Cols (W20T) <= 20, "w20 fits");
   end Test_Full_Paths_And_Narrow;

   procedure Test_Color_Emission
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      F : constant Tree := Build_Fixture;
      C : Du_Render.Config := Base_Cfg;
      B : Tui.Buffer.Buffer;
      Col_Txt : Unbounded_String;
      Plain_Txt : Unbounded_String;
      Reset : constant String := ESC & "[0m";
      Dir_S : constant String := ESC & "[1;34m";
      Red_S : constant String := ESC & "[31m";
      Dim_S : constant String := ESC & "[2m";
   begin
      C.Colors := True;
      B := Du_Render.Draw_Buffer (F, C);
      Col_Txt := To_Unbounded_String (Du_Render.To_ANSI (B, True));
      Plain_Txt := To_Unbounded_String (Du_Render.To_ANSI (B, False));
      Assert (To_String (Plain_Txt) = Tui.Testing.To_Text (B),
              "plain output equals To_Text");
      Assert (Contains (To_String (Col_Txt), Dir_S),
              "dirs use SGR 1;34");
      Assert (Contains (To_String (Col_Txt), Dir_S & "tree"),
              "root dir name bold blue");
      Assert (Contains (To_String (Col_Txt), Dir_S & "other"),
              "other dir name bold blue");
      Assert (Contains (To_String (Col_Txt), " " & Reset),
              "dir padding closes with reset before bar");
      Assert (Contains (To_String (Col_Txt), Red_S & " 26Ki" & Reset),
              "root total size uses SGR 31 with padding");
      Assert (Contains (To_String (Col_Txt), Reset),
              "styled runs reset");
      Assert (not Contains (To_String (Col_Txt), Dim_S),
              "no dim without --dim");
      Assert (not Contains (To_String (Col_Txt), ESC & "[" & "90m"),
              "dim never uses dust SGR 90");

      C.Dim := True;
      B := Du_Render.Draw_Buffer (F, C);
      declare
         Dim_Txt : constant String := Du_Render.To_ANSI (B, True);
      begin
         Assert (Contains (Dim_Txt, Dim_S), "--dim uses SGR 2");
         Assert (Contains (Dim_Txt, Dim_S & G_Full),
                 "dim bar interior");
         Assert (Contains (Dim_Txt, Reset & G_Ver),
                 "bar separators stay default after dim reset");
         Assert (Contains (Dim_Txt, Dim_S & "100%" & Reset),
                 "dim percent column");
      end;

      C.Dim := False;
      C.Screen_Reader := True;
      B := Du_Render.Draw_Buffer (F, C);
      declare
         SR_Txt : constant String := Du_Render.To_ANSI (B, True);
      begin
         Assert (Contains (SR_Txt, Dir_S), "-R dirs colored");
         Assert (Contains (SR_Txt, Red_S), "-R root size red");
         Assert (not Contains (SR_Txt, Dim_S), "-R no dim by default");
      end;

      C.Dim := True;
      B := Du_Render.Draw_Buffer (F, C);
      declare
         SRD_Txt : constant String := Du_Render.To_ANSI (B, True);
      begin
         Assert (Contains (SRD_Txt, Dim_S & "100%" & Reset),
                 "-R --dim dims percent");
      end;

      C := Base_Cfg;
      C.Dim := True;
      C.Colors := False;
      B := Du_Render.Draw_Buffer (F, C);
      Assert (not Contains (Du_Render.To_ANSI (B, True), ESC & "["),
              "Colors False emits no SGR even with --dim");
   end Test_Color_Emission;

   procedure Test_Snapshots
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      F : constant Tree := Build_Fixture;

      procedure Check (Name : String; Cfg : Du_Render.Config) is
         B : constant Tui.Buffer.Buffer := Du_Render.Draw_Buffer (F, Cfg);
      begin
         Tui.Testing.Check_Snapshot
           (Snapshot_Path (Name & ".txt"), Tui.Testing.To_Text (B));
         Tui.Testing.Check_Snapshot
           (Snapshot_Path (Name & ".svg"), Tui.Testing.To_SVG (B));
      end Check;
   begin
      Check ("fixture_default", Base_Cfg);
      Check ("fixture_nobars",
             (No_Percent_Bars => True, others => <>));
      Check ("fixture_bars_right",
             (Bars_On_Right => True, others => <>));
      Check ("fixture_reverse",
             (Reverse_Order => True, others => <>));
      Check ("fixture_screen_reader",
             (Screen_Reader => True, others => <>));
      Check ("fixture_only_files",
             (Only_File => True, others => <>));
      Check ("fixture_only_dirs",
             (Only_Dir => True, others => <>));
      Check ("fixture_full_paths",
             (Full_Paths => True, others => <>));
      Check ("fixture_skip_total",
             (Skip_Total => True, others => <>));
      Check ("fixture_w40", (Width => 40, others => <>));

      Assert (Ada.Directories.Exists
                (Snapshot_Path ("fixture_default.txt")),
              "default snapshot exists");
      declare
         B : constant Tui.Buffer.Buffer :=
           Du_Render.Draw_Buffer (F, Base_Cfg);
      begin
         Assert (Tui.Testing.To_Text (B) = Text_Of (F),
                 "To_Text matches rendered default");
      end;
   end Test_Snapshots;

end Test_Render;
