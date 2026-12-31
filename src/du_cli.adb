with Ada.Strings.Fixed;

package body Du_CLI is

   use Ada.Strings.Unbounded;

   function Parse_Natural
     (S : String; Value : out Natural) return Boolean;
   function Parse_Natural
     (S : String; Value : out Natural) return Boolean
   is
      Acc : Natural := 0;
   begin
      Value := 0;
      if S'Length = 0 then
         return False;
      end if;
      for C of S loop
         if C not in '0' .. '9' then
            return False;
         end if;
         declare
            D : constant Natural :=
              Character'Pos (C) - Character'Pos ('0');
         begin
            if Acc > (Natural'Last - D) / 10 then
               return False;
            end if;
            Acc := Acc * 10 + D;
         end;
      end loop;
      Value := Acc;
      return True;
   end Parse_Natural;

   function Parse (Args : String_List) return Parse_Result is
      Result   : Parse_Result;
      End_Opts : Boolean := False;
      I        : Natural := Args'First;
      Fmt      : Du_Calc.Format_Kind := Du_Calc.Auto;

      function Bad (Msg : String) return Parse_Result;
      function Help_Result return Parse_Result;
      function Version_Result return Parse_Result;
      procedure Apply_Value
        (Opt  : Character;
         Raw  : String;
         Good : out Boolean;
         Msg  : out Unbounded_String);
      procedure Set_Long_Bool
        (Name : String; Handled : out Boolean);
      function Long_Value_Opt (Name : String) return Character;
      function Short_Bool
        (Ch : Character; R : in out Parse_Result) return Boolean;

      function Bad (Msg : String) return Parse_Result is
        ((Action  => Bad_Args,
          Message => To_Unbounded_String (Msg),
          others  => <>));

      function Help_Result return Parse_Result is
        ((Action => Show_Help, others => <>));

      function Version_Result return Parse_Result is
        ((Action => Show_Version, others => <>));

      procedure Apply_Value
        (Opt  : Character;
         Raw  : String;
         Good : out Boolean;
         Msg  : out Unbounded_String)
      is
         N  : Natural;
         P  : Positive;
         SV : Du_Calc.Size_Value := 0;
         F  : Du_Calc.Format_Kind := Du_Calc.Auto;
      begin
         Good := False;
         Msg := Null_Unbounded_String;
         case Opt is
            when 'd' =>
               if not Parse_Natural (Raw, N) then
                  Msg := To_Unbounded_String
                    ("invalid depth value: " & Raw);
                  return;
               end if;
               Result.Depth := N;
               Result.Has_Depth := True;
            when 'n' =>
               if not Parse_Natural (Raw, N) then
                  Msg := To_Unbounded_String
                    ("invalid number-of-lines value: " & Raw);
                  return;
               end if;
               Result.Number_Of_Lines := N;
               Result.Has_Number_Of_Lines := True;
            when 'z' =>
               declare
                  Ok : Boolean := False;
               begin
                  Du_Calc.Parse_Size (Raw, SV, Ok);
                  if not Ok then
                     Msg := To_Unbounded_String
                       ("invalid min-size value: " & Raw);
                     return;
                  end if;
               end;
               Result.Min_Size := Long_Long_Integer (SV);
               Result.Has_Min_Size := True;
            when 'o' =>
               declare
                  Ok : Boolean := False;
               begin
                  Du_Calc.Parse_Format (Raw, F, Ok);
                  if not Ok then
                     Msg := To_Unbounded_String
                       ("invalid output format: " & Raw);
                     return;
                  end if;
               end;
               Fmt := F;
               Result.Format := F;
            when 'w' =>
               if not Parse_Natural (Raw, N) or else N = 0 then
                  Msg := To_Unbounded_String
                    ("invalid terminal width: " & Raw);
                  return;
               end if;
               P := Positive (N);
               Result.Terminal_Width := P;
               Result.Has_Terminal_Width := True;
            when 'T' =>
               if not Parse_Natural (Raw, N) or else N = 0 then
                  Msg := To_Unbounded_String
                    ("invalid thread count: " & Raw);
                  return;
               end if;
               Result.Threads := Positive (N);
            when 'S' =>
               if not Parse_Natural (Raw, N) then
                  Msg := To_Unbounded_String
                    ("invalid stack size: " & Raw);
                  return;
               end if;
               Result.Stack_Size := N;
            when others =>
               Msg := To_Unbounded_String ("unknown option");
               return;
         end case;
         Good := True;
      end Apply_Value;

      procedure Set_Long_Bool
        (Name : String; Handled : out Boolean)
      is
      begin
         Handled := True;
         if Name = "--full-paths" then
            Result.Full_Paths := True;
         elsif Name = "--apparent-size" then
            Result.Apparent_Size := True;
         elsif Name = "--no-colors" then
            Result.No_Colors := True;
         elsif Name = "--force-colors" then
            Result.Force_Colors := True;
         elsif Name = "--no-percent-bars" then
            Result.No_Percent_Bars := True;
         elsif Name = "--bars-on-right" then
            Result.Bars_On_Right := True;
         elsif Name = "--skip-total" then
            Result.Skip_Total := True;
         elsif Name = "--ignore-hidden" then
            Result.Ignore_Hidden := True;
         elsif Name = "--only-dir" then
            Result.Only_Dir := True;
         elsif Name = "--only-file" then
            Result.Only_File := True;
         elsif Name = "--filecount" then
            Result.Filecount := True;
         elsif Name = "--reverse" then
            Result.Reverse_Order := True;
         elsif Name = "--screen-reader" then
            Result.Screen_Reader := True;
         elsif Name = "--dim" then
            Result.Dim := True;
         elsif Name = "--no-progress" then
            Result.No_Progress := True;
         else
            Handled := False;
         end if;
      end Set_Long_Bool;

      function Long_Value_Opt (Name : String) return Character is
      begin
         if Name = "--depth" then
            return 'd';
         elsif Name = "--number-of-lines" then
            return 'n';
         elsif Name = "--min-size" then
            return 'z';
         elsif Name = "--output-format" then
            return 'o';
         elsif Name = "--terminal-width" then
            return 'w';
         elsif Name = "--threads" then
            return 'T';
         elsif Name = "--stack-size" then
            return 'S';
         else
            return ASCII.NUL;
         end if;
      end Long_Value_Opt;

      function Short_Bool
        (Ch : Character; R : in out Parse_Result) return Boolean
      is
      begin
         case Ch is
            when 'p' => R.Full_Paths := True;
            when 's' => R.Apparent_Size := True;
            when 'c' => R.No_Colors := True;
            when 'C' => R.Force_Colors := True;
            when 'b' => R.No_Percent_Bars := True;
            when 'B' => R.Bars_On_Right := True;
            when 'i' => R.Ignore_Hidden := True;
            when 'D' => R.Only_Dir := True;
            when 'F' => R.Only_File := True;
            when 'f' => R.Filecount := True;
            when 'r' => R.Reverse_Order := True;
            when 'R' => R.Screen_Reader := True;
            when 'P' => R.No_Progress := True;
            when others => return False;
         end case;
         return True;
      end Short_Bool;

   begin
      while I <= Args'Last loop
         declare
            Arg     : constant String := To_String (Args (I));
            Advance : Boolean := True;
         begin
            if not End_Opts and then Arg = "--" then
               End_Opts := True;
            elsif not End_Opts
              and then Arg'Length > 2
              and then Arg (Arg'First .. Arg'First + 1) = "--"
            then
               declare
                  Eq      : constant Natural :=
                    Ada.Strings.Fixed.Index (Arg, "=");
                  Name    : constant String :=
                    (if Eq > 0 then Arg (Arg'First .. Eq - 1) else Arg);
                  Has_Val : constant Boolean := Eq > 0;
                  Val     : constant String :=
                    (if Eq > 0 and then Eq < Arg'Last
                     then Arg (Eq + 1 .. Arg'Last) else "");
                  Handled : Boolean;
               begin
                  if Name = "--help" or else Name = "--version" then
                     if Has_Val then
                        return Bad ("option does not take a value: "
                                    & Name);
                     elsif Name = "--help" then
                        return Help_Result;
                     else
                        return Version_Result;
                     end if;
                  end if;
                  Set_Long_Bool (Name, Handled);
                  if Handled then
                     if Has_Val then
                        return Bad ("option does not take a value: "
                                    & Name);
                     end if;
                     Advance := True;
                  else
                     declare
                        Opt : constant Character := Long_Value_Opt (Name);
                     begin
                        if Opt = ASCII.NUL then
                           return Bad ("unknown option: " & Name);
                        end if;
                        Advance := False;
                        declare
                           Raw  : Unbounded_String;
                           Good : Boolean;
                           Msg  : Unbounded_String;
                        begin
                           if Has_Val then
                              Raw := To_Unbounded_String (Val);
                              I := I + 1;
                           else
                              if I = Args'Last then
                                 return Bad
                                   ("option requires an argument: "
                                    & Name);
                              end if;
                              Raw := Args (I + 1);
                              I := I + 2;
                           end if;
                           Apply_Value
                             (Opt, To_String (Raw), Good, Msg);
                           if not Good then
                              return Bad (To_String (Msg));
                           end if;
                        end;
                     end;
                  end if;
               end;
            elsif not End_Opts
              and then Arg'Length >= 2
              and then Arg (Arg'First) = '-'
              and then Arg /= "-"
            then
               Advance := False;
               declare
                  J : Natural := Arg'First + 1;
               begin
                  while J <= Arg'Last loop
                     declare
                        Ch : constant Character := Arg (J);
                     begin
                        if Ch = 'h' then
                           return Help_Result;
                        elsif Ch = 'V' then
                           return Version_Result;
                        elsif Short_Bool (Ch, Result) then
                           Advance := True;
                           J := J + 1;
                        elsif Ch in 'd' | 'n' | 'o' | 'w' | 'T' | 'S'
                          | 'z'
                        then
                           Advance := False;
                           declare
                              Raw  : Unbounded_String;
                              Good : Boolean;
                              Msg  : Unbounded_String;
                           begin
                              if J < Arg'Last then
                                 declare
                                    Rest : constant String :=
                                      Arg (J + 1 .. Arg'Last);
                                 begin
                                    if Rest (Rest'First) = '=' then
                                       if Rest'Length > 1 then
                                          Raw := To_Unbounded_String
                                            (Rest (Rest'First + 1
                                                   .. Rest'Last));
                                       end if;
                                    else
                                       Raw := To_Unbounded_String (Rest);
                                    end if;
                                 end;
                                 I := I + 1;
                              else
                                 if I = Args'Last then
                                    return Bad
                                      ("option requires an argument: -"
                                       & Ch);
                                 end if;
                                 Raw := Args (I + 1);
                                 I := I + 2;
                              end if;
                              Apply_Value
                                (Ch, To_String (Raw), Good, Msg);
                              if not Good then
                                 return Bad (To_String (Msg));
                              end if;
                           end;
                           exit;
                        else
                           return Bad ("unknown option: -" & Ch);
                        end if;
                     end;
                  end loop;
               end;
            elsif Arg = "" then
               return Bad ("empty path");
            else
               Result.Paths.Append (Args (I));
               Advance := True;
            end if;
            if Advance then
               I := I + 1;
            end if;
         end;
      end loop;
      if Result.Only_Dir and then Result.Only_File then
         return Bad
           ("--only-dir and --only-file cannot be used together");
      end if;
      Result.Action := Run;
      Result.Format := Fmt;
      Result.Message := Null_Unbounded_String;
      return Result;
   end Parse;

   function Version_Text return String is
   begin
      return "tui-du " & Version;
   end Version_Text;

   function Help_Text return String is
   begin
      return
        "Like du but more intuitive" & ASCII.LF &
        ASCII.LF &
        "Usage: tui-du [OPTIONS] [PATH]..." & ASCII.LF &
        ASCII.LF &
        "Arguments:" & ASCII.LF &
        "  [PATH]...  Input files or directories (default: .)" &
        ASCII.LF &
        ASCII.LF &
        "Options:" & ASCII.LF &
        "  -d, --depth <DEPTH>" & ASCII.LF &
        "          Depth to show" & ASCII.LF &
        "  -T, --threads <THREADS>" & ASCII.LF &
        "          Number of threads to use (accepted and ignored)" &
        ASCII.LF &
        "  -n, --number-of-lines <NUMBER>" & ASCII.LF &
        "          Display the 'n' largest entries (default: terminal" &
        " height)" & ASCII.LF &
        "  -p, --full-paths" & ASCII.LF &
        "          Subdirectories will not have their path shortened" &
        ASCII.LF &
        "  -s, --apparent-size" & ASCII.LF &
        "          Use file length instead of blocks" & ASCII.LF &
        "  -r, --reverse" & ASCII.LF &
        "          Print tree upside down (biggest highest)" &
        ASCII.LF &
        "  -c, --no-colors" & ASCII.LF &
        "          No colors will be printed" & ASCII.LF &
        "  -C, --force-colors" & ASCII.LF &
        "          Force colors print" & ASCII.LF &
        "      --dim" & ASCII.LF &
        "          Dim the percent bars to reduce brightness" &
        ASCII.LF &
        "  -b, --no-percent-bars" & ASCII.LF &
        "          No percent bars or percentages will be displayed" &
        ASCII.LF &
        "  -B, --bars-on-right" & ASCII.LF &
        "          Percent bars moved to right side of screen" &
        ASCII.LF &
        "  -z, --min-size <MIN_SIZE>" & ASCII.LF &
        "          Minimum size file to include in output (bytes, or" &
        " K/M/G/T with optional iB or B)" & ASCII.LF &
        "  -R, --screen-reader" & ASCII.LF &
        "          Removes bars and adds a depth column" &
        ASCII.LF &
        "      --skip-total" & ASCII.LF &
        "          No total row will be displayed" & ASCII.LF &
        "  -f, --filecount" & ASCII.LF &
        "          Directory 'size' is number of child files" &
        ASCII.LF &
        "  -i, --ignore-hidden" & ASCII.LF &
        "          Do not display hidden files" & ASCII.LF &
        "  -w, --terminal-width <WIDTH>" & ASCII.LF &
        "          Specify width of output overriding auto detection" &
        ASCII.LF &
        "  -P, --no-progress" & ASCII.LF &
        "          Disable the progress indication (accepted, no-op)" &
        ASCII.LF &
        "  -D, --only-dir" & ASCII.LF &
        "          Only directories will be displayed" & ASCII.LF &
        "  -F, --only-file" & ASCII.LF &
        "          Only files will be displayed (finds largest files)" &
        ASCII.LF &
        "  -o, --output-format <FORMAT>" & ASCII.LF &
        "          Changes output display size: si, b, k, m, g, t, kb," &
        " mb, gb, tb" & ASCII.LF &
        "  -S, --stack-size <STACK_SIZE>" & ASCII.LF &
        "          Deprecated and ignored" & ASCII.LF &
        "  -h, --help" & ASCII.LF &
        "          Print help" & ASCII.LF &
        "  -V, --version" & ASCII.LF &
        "          Print version" & ASCII.LF &
        ASCII.LF &
        "Options are processed left to right; the first help or version" &
        " option wins." & ASCII.LF &
        ASCII.LF &
        "Exit status:" & ASCII.LF &
        "  0  Success" & ASCII.LF &
        "  1  No such file or directory" & ASCII.LF &
        "  2  Invalid command line arguments";
   end Help_Text;

end Du_CLI;
