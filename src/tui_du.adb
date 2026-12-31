--  Tui_Du: dust-style disk usage viewer built on the tui library.
--  Parses the command line, scans the requested paths, renders the tree
--  into a Tui.Buffer and writes ANSI (or plain) output to stdout.

with Ada.Command_Line;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Ada.Text_IO.Text_Streams;
with Du_CLI;
with Du_Posix;
with Du_Render;
with Du_Scan;
with Du_Tree;
with Tui.Buffer;
with Tui.Geometry;
with Tui.Posix.Termios;

procedure Tui_Du is

   use Ada.Strings.Unbounded;

   Result : Du_CLI.Parse_Result;

begin
   declare
      Count : constant Natural := Ada.Command_Line.Argument_Count;
      Args  : Du_CLI.String_List (1 .. Count);
   begin
      for I in 1 .. Count loop
         Args (I) := To_Unbounded_String
           (Ada.Command_Line.Argument (I));
      end loop;
      Result := Du_CLI.Parse (Args);
   end;

   case Result.Action is
      when Du_CLI.Show_Help =>
         Ada.Text_IO.Put_Line (Du_CLI.Help_Text);
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Success);
         return;
      when Du_CLI.Show_Version =>
         Ada.Text_IO.Put_Line (Du_CLI.Version_Text);
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Success);
         return;
      when Du_CLI.Bad_Args =>
         Ada.Text_IO.Put_Line
           (Ada.Text_IO.Standard_Error,
            "tui-du: " & To_String (Result.Message));
         Ada.Text_IO.Put_Line
           (Ada.Text_IO.Standard_Error,
            "Try 'tui-du --help' for more information.");
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (2));
         return;
      when Du_CLI.Run =>
         null;
   end case;

   declare
      use type Du_Scan.Scan_Status;
      use type Tui.Geometry.Coordinate;
      Paths : Du_CLI.String_Vectors.Vector := Result.Paths;
      WS    : constant Tui.Geometry.Rect :=
        Tui.Posix.Termios.Window_Size;
      Width : constant Positive :=
        (if Result.Has_Terminal_Width
         then Result.Terminal_Width
         else Positive (WS.Width));
      Height : constant Positive :=
        (if WS.Height = 0 then 24 else Positive (WS.Height));
      Colors : constant Boolean :=
        (if Result.No_Colors then False
         elsif Result.Force_Colors then True
         else Du_Posix.Is_TTY (1));
      Cfg    : Du_Render.Config;
      SOpt   : Du_Scan.Scan_Options;
      Tree   : Du_Tree.Tree;
      Status : Du_Scan.Scan_Status;
      Failed : Unbounded_String;
   begin
      if Paths.Is_Empty then
         Paths.Append (To_Unbounded_String ("."));
      end if;

      SOpt.Apparent_Size := Result.Apparent_Size;
      SOpt.Ignore_Hidden := Result.Ignore_Hidden;
      SOpt.Filecount := Result.Filecount;

      Cfg.Max_Depth :=
        (if Result.Has_Depth then Result.Depth else Natural'Last);
      Cfg.Number_Of_Lines := Result.Number_Of_Lines;
      Cfg.Has_Number_Of_Lines := Result.Has_Number_Of_Lines;
      Cfg.Full_Paths := Result.Full_Paths;
      Cfg.No_Percent_Bars := Result.No_Percent_Bars;
      Cfg.Bars_On_Right := Result.Bars_On_Right;
      Cfg.Has_Min_Size := Result.Has_Min_Size;
      Cfg.Min_Size := Result.Min_Size;
      Cfg.Skip_Total := Result.Skip_Total;
      Cfg.Only_Dir := Result.Only_Dir;
      Cfg.Only_File := Result.Only_File;
      Cfg.Filecount := Result.Filecount;
      Cfg.Format := Result.Format;
      Cfg.Reverse_Order := Result.Reverse_Order;
      Cfg.Screen_Reader := Result.Screen_Reader;
      Cfg.Dim := Result.Dim;
      Cfg.Width := Width;
      Cfg.Height := Height;
      Cfg.Colors := Colors;

      Du_Scan.Scan (Paths, SOpt, Tree, Status, Failed);
      if Status /= Du_Scan.Ok then
         Ada.Text_IO.Put_Line
           (Ada.Text_IO.Standard_Error,
            "No such file or directory: " & To_String (Failed));
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         return;
      end if;

      declare
         B   : constant Tui.Buffer.Buffer :=
           Du_Render.Draw_Buffer (Tree, Cfg);
         Out_S : constant String :=
           Du_Render.To_ANSI (B, Cfg.Colors);
         use Ada.Text_IO.Text_Streams;
         Out_Stream : constant Stream_Access :=
           Stream (Ada.Text_IO.Standard_Output);
      begin
         if Out_S'Length > 0 then
            String'Write (Out_Stream, Out_S);
         end if;
      end;
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Success);
   end;
end Tui_Du;
