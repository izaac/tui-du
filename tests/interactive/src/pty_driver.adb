with Ada.Command_Line;
with Ada.Real_Time;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Capture_Filter;
with GNAT.Expect;
with GNAT.OS_Lib;
with Tui_Du_Config;

procedure Pty_Driver is

   use Ada.Strings.Unbounded;
   use type Ada.Real_Time.Time;


   Subject : constant String :=
     (if Ada.Command_Line.Argument_Count >= 1
      then Ada.Command_Line.Argument (1) else "");
   Fixture : constant String :=
     (if Ada.Command_Line.Argument_Count >= 2
      then Ada.Command_Line.Argument (2) else "");

   Failures : Natural := 0;

   type Arg_Array is array (Natural range <>) of Unbounded_String;

   procedure Report (Pass : Boolean; Label : String);
   procedure Report (Pass : Boolean; Label : String) is
   begin
      if Pass then
         Ada.Text_IO.Put_Line ("PASS: " & Label);
      else
         Ada.Text_IO.Put_Line ("FAIL: " & Label);
         Failures := Failures + 1;
      end if;
   end Report;

   function Bridge_Path return String is
      Cmd : constant String := Ada.Command_Line.Command_Name;
      Last_Slash : Natural := 0;
   begin
      for I in reverse Cmd'Range loop
         if Cmd (I) = '/' then
            Last_Slash := I;
            exit;
         end if;
      end loop;
      if Last_Slash = 0 then
         return "pty_bridge";
      else
         return Cmd (Cmd'First .. Last_Slash) & "pty_bridge";
      end if;
   end Bridge_Path;

   function Contains (Haystack, Needle : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Haystack, Needle) > 0;
   end Contains;

   function Has_ESC (S : String) return Boolean is
   begin
      for C of S loop
         if C = Character'Val (27) then
            return True;
         end if;
      end loop;
      return False;
   end Has_ESC;

   function Strip_ANSI (S : String) return String is
      Result : Unbounded_String := Null_Unbounded_String;
      I      : Positive := S'First;
   begin
      if S'Length = 0 then
         return "";
      end if;
      while I <= S'Last loop
         if S (I) = Character'Val (27) then
            if I < S'Last and then S (I + 1) = '[' then
               declare
                  J : Positive := I + 2;
               begin
                  while J <= S'Last
                    and then not (S (J) in '@' .. '~')
                  loop
                     J := J + 1;
                  end loop;
                  I := J + 1;
               end;
            else
               Append (Result, S (I));
               I := I + 1;
            end if;
         elsif S (I) = ASCII.CR then
            I := I + 1;
         else
            Append (Result, S (I));
            I := I + 1;
         end if;
      end loop;
      return To_String (Result);
   end Strip_ANSI;

   function Trim_Text (S : String) return String is
      First : Natural := S'First;
      Last  : Natural := S'Last;
   begin
      if S'Length = 0 then
         return "";
      end if;
      while First <= Last
        and then S (First) in ' ' | ASCII.LF | ASCII.CR | ASCII.HT
      loop
         First := First + 1;
      end loop;
      while Last >= First
        and then S (Last) in ' ' | ASCII.LF | ASCII.CR | ASCII.HT
      loop
         Last := Last - 1;
      end loop;
      if First > Last then
         return "";
      end if;
      return S (First .. Last);
   end Trim_Text;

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
            if I > Start then
               Best := Natural'Max
                 (Best, Visible_Cols (S (Start .. I - 1)));
            end if;
            Start := I + 1;
         end if;
      end loop;
      if Start <= S'Last then
         Best := Natural'Max (Best, Visible_Cols (S (Start .. S'Last)));
      end if;
      return Best;
   end Max_Line_Cols;

   function Run
     (Extra : Arg_Array; Use_Bridge : Boolean;
      Status : out Integer) return String
   is
      Died     : Boolean := False;
      Deadline : Ada.Real_Time.Time;
      Count    : constant Natural :=
        (if Use_Bridge then Extra'Length + 1 else Extra'Length);
      Args     : GNAT.OS_Lib.Argument_List (1 .. Count);
      Pos      : Natural := 0;
      Proc     : GNAT.Expect.Process_Descriptor;
   begin
      Status := -1;
      Capture_Filter.Reset;
      if Use_Bridge then
         Pos := 1;
         Args (1) := new String'(Subject);
      end if;
      for I in Extra'Range loop
         Pos := Pos + 1;
         Args (Pos) := new String'(To_String (Extra (I)));
      end loop;
      begin
         GNAT.Expect.Non_Blocking_Spawn
           (Proc,
            (if Use_Bridge then Bridge_Path else Subject),
            Args, Err_To_Out => True);
         for I in Args'Range loop
            GNAT.OS_Lib.Free (Args (I));
            Args (I) := null;
         end loop;
         GNAT.Expect.Add_Filter
           (Proc, Capture_Filter.Filter'Access, GNAT.Expect.Output);
         Deadline := Ada.Real_Time.Clock
           + Ada.Real_Time.To_Time_Span (15.0);
         while not Died and then Ada.Real_Time.Clock < Deadline loop
            begin
               declare
                  Match : GNAT.Expect.Expect_Match;
               begin
                  GNAT.Expect.Expect (Proc, Match, ".+", Timeout => 200);
               end;
            exception
               when GNAT.Expect.Process_Died =>
                  Died := True;
            end;
         end loop;
         if not Died then
            begin
               GNAT.Expect.Send_Signal (Proc, 9);
            exception
               when others => null;
            end;
         end if;
         begin
            GNAT.Expect.Close (Proc, Status);
         exception
            when others =>
               Status := -1;
         end;
         return Capture_Filter.Captured;
      exception
         when others =>
            for I in Args'Range loop
               GNAT.OS_Lib.Free (Args (I));
            end loop;
            Status := -1;
            return Capture_Filter.Captured;
      end;
   end Run;

   function Single (A : String) return Arg_Array is
   begin
      return [0 => To_Unbounded_String (A)];
   end Single;

   function Pair (A, B : String) return Arg_Array is
   begin
      return [0 => To_Unbounded_String (A),
              1 => To_Unbounded_String (B)];
   end Pair;

   function Quad (A, B, C, D : String) return Arg_Array is
   begin
      return [0 => To_Unbounded_String (A),
              1 => To_Unbounded_String (B),
              2 => To_Unbounded_String (C),
              3 => To_Unbounded_String (D)];
   end Quad;

   function Basename (Path : String) return String is
   begin
      for I in reverse Path'Range loop
         if Path (I) = '/' then
            return Path (I + 1 .. Path'Last);
         end if;
      end loop;
      return Path;
   end Basename;

   Fixture_Base : constant String := Basename (Fixture);
   Missing_Path : constant String := Fixture & "/does-not-exist";
   ESC_Char : constant Character := Character'Val (27);

begin
   if Subject = "" or else Fixture = "" then
      Ada.Text_IO.Put_Line
        ("FAIL: usage: pty_driver <tui_du-binary> <fixture-tree>");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   declare
      St  : Integer;
      Raw : Unbounded_String;
      Cln : Unbounded_String;
   begin
      --  1. Default on a pty: colors on, bars, tree, fixture basename.
      declare
         A : constant Arg_Array := Single (Fixture);
      begin
         Raw := To_Unbounded_String (Run (A, True, St));
      end;
      Cln := To_Unbounded_String (Strip_ANSI (To_String (Raw)));
      Report (St = 0, "default on pty exits 0");
      Report (Contains (To_String (Raw), ESC_Char & "[1;34m"),
              "default on pty emits SGR bold blue for directories");
      Report (Contains (To_String (Raw), ESC_Char & "[0m"),
              "default on pty emits SGR reset");
      Report (Contains (To_String (Cln), Fixture_Base),
              "default output contains fixture basename");
      Report (Contains (To_String (Cln), Character'Val (16#E2#)
                        & Character'Val (16#96#)
                        & Character'Val (16#88#)),
              "default output contains solid bar glyph");
      Report (Contains (To_String (Cln), Character'Val (16#E2#)
                        & Character'Val (16#94#)
                        & Character'Val (16#8C#)),
              "default output contains tree corner glyph");

      --  2. -c: no escape byte at all.
      declare
         A : constant Arg_Array := Pair ("-c", Fixture);
      begin
         Raw := To_Unbounded_String (Run (A, True, St));
      end;
      Cln := To_Unbounded_String (Strip_ANSI (To_String (Raw)));
      Report (St = 0, "-c on pty exits 0");
      Report (not Has_ESC (To_String (Raw)),
              "-c emits no ESC byte");
      Report (Contains (To_String (Cln), Fixture_Base),
              "-c still prints the tree");

      --  3. -b -d 1 -c: no bar, percent or tree vertical glyphs.
      declare
         A : constant Arg_Array :=
           Quad ("-b", "-d", "1", Fixture);
      begin
         Raw := To_Unbounded_String (Run (A, True, St));
      end;
      Cln := To_Unbounded_String (Strip_ANSI (To_String (Raw)));
      Report (St = 0, "-b on pty exits 0");
      Report (not Contains (To_String (Cln), Character'Val (16#E2#)
                            & Character'Val (16#96#)
                            & Character'Val (16#88#)),
              "-b has no solid bar glyph");
      Report (not Contains (To_String (Cln), "%"),
              "-b has no percent sign");
      Report (not Contains (To_String (Cln), Character'Val (16#E2#)
                            & Character'Val (16#94#)
                            & Character'Val (16#82#)),
              "-b -d 1 has no vertical box glyph");
      Report (not Contains (To_String (Cln), Character'Val (16#E2#)
                            & Character'Val (16#96#)
                            & Character'Val (16#91#)),
              "-b has no shade glyph");

      --  4. -w 60: every line fits in 60 visible columns.
      declare
         A : constant Arg_Array :=
           Quad ("-c", "-w", "60", Fixture);
      begin
         Raw := To_Unbounded_String (Run (A, True, St));
      end;
      Cln := To_Unbounded_String (Strip_ANSI (To_String (Raw)));
      Report (St = 0, "-w 60 on pty exits 0");
      Report (Max_Line_Cols (To_String (Cln)) <= 60
                and then Max_Line_Cols (To_String (Cln)) > 0,
              "-w 60 lines fit 60 visible columns (max"
              & Natural'Image (Max_Line_Cols (To_String (Cln))) & ")");
      Report (Contains (To_String (Cln), Fixture_Base),
              "-w 60 output contains fixture basename");

      --  5. -d 1: deep leaves excluded.
      declare
         A : constant Arg_Array :=
           Quad ("-c", "-d", "1", Fixture);
      begin
         Raw := To_Unbounded_String (Run (A, True, St));
      end;
      Cln := To_Unbounded_String (Strip_ANSI (To_String (Raw)));
      Report (St = 0, "-d 1 on pty exits 0");
      Report (not Contains (To_String (Cln), "gamma.log")
                and then not Contains (To_String (Cln), "delta.dat"),
              "-d 1 excludes deep leaf names");
      Report (Contains (To_String (Cln), "sub")
                and then Contains (To_String (Cln), "alpha.txt"),
              "-d 1 keeps top-level names");

      --  6. --version exact line and exit 0.
      declare
         A : constant Arg_Array := Single ("--version");
      begin
         Raw := To_Unbounded_String (Run (A, True, St));
      end;
      Cln := To_Unbounded_String (Strip_ANSI (To_String (Raw)));
      Report (St = 0, "--version exits 0");
      Report (Trim_Text (To_String (Cln))
                = "tui-du " & Tui_Du_Config.Crate_Version,
              "--version prints exact line");

      --  7. --help contains Usage: and exits 0.
      declare
         A : constant Arg_Array := Single ("--help");
      begin
         Raw := To_Unbounded_String (Run (A, True, St));
      end;
      Cln := To_Unbounded_String (Strip_ANSI (To_String (Raw)));
      Report (St = 0, "--help exits 0");
      Report (Contains (To_String (Cln), "Usage:")
                and then Contains (To_String (Cln), "tui-du [OPTIONS]"),
              "--help contains Usage line");

      --  8. Unknown flag exits 2.
      declare
         A : constant Arg_Array := Single ("--no-such-flag");
      begin
         Raw := To_Unbounded_String (Run (A, True, St));
      end;
      Cln := To_Unbounded_String (Strip_ANSI (To_String (Raw)));
      Report (St = 2, "unknown flag exits 2");
      Report (Contains (To_String (Cln),
                        "Try 'tui-du --help' for more information."),
              "unknown flag prints try-help line");

      --  9. Missing path exits nonzero and names the path.
      declare
         A : constant Arg_Array := Single (Missing_Path);
      begin
         Raw := To_Unbounded_String (Run (A, True, St));
      end;
      Cln := To_Unbounded_String (Strip_ANSI (To_String (Raw)));
      Report (St /= 0, "missing path exits nonzero");
      Report (Contains (To_String (Cln), "No such file or directory")
                and then Contains (To_String (Cln), Missing_Path),
              "missing path message names the path");

      --  10. -C forces colors on the pty.
      declare
         A : constant Arg_Array := Pair ("-C", Fixture);
      begin
         Raw := To_Unbounded_String (Run (A, True, St));
      end;
      Cln := To_Unbounded_String (Strip_ANSI (To_String (Raw)));
      Report (St = 0, "-C on pty exits 0");
      Report (Contains (To_String (Raw), ESC_Char & "[1;34m"),
              "-C emits bold blue directory SGR");

      --  11. Piped stdout is not a tty: no color by default, -C forces it.
      declare
         A : constant Arg_Array := Single (Fixture);
      begin
         Raw := To_Unbounded_String (Run (A, False, St));
      end;
      Report (St = 0, "piped default exits 0");
      Report (not Has_ESC (To_String (Raw)),
              "piped default emits no ESC");
      declare
         A : constant Arg_Array := Pair ("-C", Fixture);
      begin
         Raw := To_Unbounded_String (Run (A, False, St));
      end;
      Report (St = 0, "piped -C exits 0");
      Report (Contains (To_String (Raw), ESC_Char & "[1;34m"),
              "piped -C forces colors despite not a tty");
   end;

   if Failures = 0 then
      Ada.Text_IO.Put_Line ("RESULT: PASS");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Success);
   else
      Ada.Text_IO.Put_Line
        ("RESULT: FAIL (" & Natural'Image (Failures)
         & " check(s) failed)");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Pty_Driver;
