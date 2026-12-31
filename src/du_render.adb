with Ada.Characters.Latin_1;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Tui.Backends.ANSI;
with Tui.Geometry;
with Tui.Style;
with Tui.Symbols;
with Tui.Text;

package body Du_Render is

   use Ada.Strings.Unbounded;
   use type Du_Tree.Node_Kind;
   use type Tui.Style.Style;
   use type Tui.Geometry.Coordinate;

   LF  : constant Character := Ada.Characters.Latin_1.LF;
   ESC : constant Character := Ada.Characters.Latin_1.ESC;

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

   function Img (N : Long_Long_Integer) return String;
   function Img_N (N : Natural) return String;
   function Spaces (N : Natural) return String;
   function Pad_Left (S : String; Width : Natural) return String;
   function Buf_Image (B : Du_Calc.Text_Buffer) return String;
   function Shade_Glyph (Depth : Natural) return String;
   function Truncated_Name (Name : String; Budget : Natural) return String;
   procedure Put
     (B     : in out Tui.Buffer.Buffer;
      X, Y  : Natural;
      S     : String;
      Style : Tui.Style.Style);

   function Img (N : Long_Long_Integer) return String is
   begin
      return Ada.Strings.Fixed.Trim
        (Long_Long_Integer'Image (N), Ada.Strings.Both);
   end Img;

   function Img_N (N : Natural) return String is
   begin
      return Ada.Strings.Fixed.Trim
        (Natural'Image (N), Ada.Strings.Both);
   end Img_N;

   function Spaces (N : Natural) return String is
     ([1 .. N => ' ']);

   function Pad_Left (S : String; Width : Natural) return String is
   begin
      if S'Length >= Width then
         return S;
      end if;
      return Spaces (Du_Calc.Pad_Count (S'Length, Width)) & S;
   end Pad_Left;

   function Buf_Image (B : Du_Calc.Text_Buffer) return String is
   begin
      return B.Data (1 .. B.Len);
   end Buf_Image;

   function Shade_Glyph (Depth : Natural) return String is
   begin
      case Du_Calc.Shade_For_Depth (Depth) is
         when Du_Calc.Shade_Light => return G_Light;
         when Du_Calc.Shade_Medium => return G_Medium;
         when Du_Calc.Shade_Dark => return G_Dark;
      end case;
   end Shade_Glyph;

   function Truncated_Name (Name : String; Budget : Natural) return String is
      Final_Len  : constant Natural :=
        Du_Calc.Truncate_Length (Name'Length, Budget);
      Prefix_Len : constant Natural :=
        Du_Calc.Truncate_Prefix_Length (Name'Length, Budget);
   begin
      if Final_Len = Name'Length then
         return Name;
      elsif Final_Len = 0 then
         return "";
      elsif Final_Len = 1 then
         return Name (Name'First .. Name'First);
      else
         declare
            Result : String (1 .. Final_Len);
         begin
            if Prefix_Len > 0 then
               Result (1 .. Prefix_Len) :=
                 Name (Name'First
                       .. Name'First + Prefix_Len - 1);
            end if;
            Result (Prefix_Len + 1) := '.';
            Result (Prefix_Len + 2) := '.';
            return Result;
         end;
      end if;
   end Truncated_Name;

   procedure Put
     (B     : in out Tui.Buffer.Buffer;
      X, Y  : Natural;
      S     : String;
      Style : Tui.Style.Style)
   is
   begin
      if S'Length = 0 then
         return;
      end if;
      Tui.Buffer.Set_Span
        (B,
         Tui.Geometry.Coordinate (X),
         Tui.Geometry.Coordinate (Y),
         Tui.Text.To_Span (S, Style));
   end Put;

   function Format_Size
     (Size : Long_Long_Integer; Fmt : Du_CLI.Output_Format) return String
   is
      Buf : Du_Calc.Text_Buffer;
      V   : constant Du_Calc.Size_Value :=
        (if Size < 0 then 0 else Size);
   begin
      Du_Calc.Format_Size (V, Fmt, Buf);
      return Buf_Image (Buf);
   end Format_Size;

   function Percent_Rounded
     (Part, Whole : Long_Long_Integer) return Natural
   is
      P : constant Du_Calc.Size_Value :=
        (if Part < 0 then 0 else Part);
      W : constant Du_Calc.Size_Value :=
        (if Whole < 0 then 0 else Whole);
   begin
      return Du_Calc.Percent_Rounded (P, W);
   end Percent_Rounded;

   function Solid_Blocks
     (Size, Total : Long_Long_Integer; Capacity : Natural) return Natural
   is
      S   : constant Du_Calc.Size_Value :=
        (if Size < 0 then 0 else Size);
      T   : constant Du_Calc.Size_Value :=
        (if Total < 0 then 0 else Total);
      Cap : constant Natural :=
        Du_Calc.Min_Natural (Capacity, Du_Calc.Max_Capacity);
   begin
      return Du_Calc.Bar_Solid (S, T, Cap);
   end Solid_Blocks;

   type Row_Info is record
      Node_Id  : Natural := 0;
      Depth    : Natural := 0;
      Parent   : Natural := 0;
      Is_Root  : Boolean := False;
      Kind     : Du_Tree.Node_Kind := Du_Tree.File_Node;
      Size     : Long_Long_Integer := 0;
      Name     : Unbounded_String;
      Size_Str : Unbounded_String;
      Corner   : Unbounded_String;
      Out_Name : Unbounded_String;
   end record;

   procedure Render_To_Buffer
     (T : Du_Tree.Tree; Cfg : Config; B : in out Tui.Buffer.Buffer)
   is
      Opt : Du_Tree.Selection_Options;
      Rows : Du_Tree.Row_Vectors.Vector;
      N    : Natural;
      Root_Id : constant Natural := T.Root_Id;
      Total   : constant Long_Long_Integer := Du_Tree.Total (T);

      Dir_Style       : Tui.Style.Style := Tui.Style.Default_Style;
      Root_Size_Style : Tui.Style.Style := Tui.Style.Default_Style;
      Dim_Style       : Tui.Style.Style := Tui.Style.Default_Style;
      Bar_Style       : Tui.Style.Style := Tui.Style.Default_Style;
      Pct_Style       : Tui.Style.Style := Tui.Style.Default_Style;
   begin
      Opt.Max_Depth := Cfg.Max_Depth;
      Opt.Has_Min_Size := Cfg.Has_Min_Size;
      Opt.Min_Size := Cfg.Min_Size;
      Opt.Only_Dir := Cfg.Only_Dir;
      Opt.Only_File := Cfg.Only_File;
      Opt.Skip_Total := Cfg.Skip_Total;
      Opt.Has_Number_Of_Lines := Cfg.Has_Number_Of_Lines;
      Opt.Number_Of_Lines := Cfg.Number_Of_Lines;
      Opt.Default_Limit :=
        (if Cfg.Has_Number_Of_Lines then Natural'Last else Cfg.Height);
      Opt.Reverse_Order := Cfg.Reverse_Order;
      Opt.Filecount := Cfg.Filecount;
      Rows := Du_Tree.Select_Rows (T, Opt);
      N := Natural (Rows.Length);

      if Cfg.Colors then
         Dir_Style := Tui.Style.With_Modifier
           ((Fg => Tui.Style.To_Optional
               (Tui.Style.Named (Tui.Style.Blue)),
             Bg => (Set => False),
             Underline => (Set => False),
             Modifiers => Tui.Style.No_Modifiers),
            Tui.Style.Bold);
         Root_Size_Style := (Fg => Tui.Style.To_Optional
                               (Tui.Style.Named (Tui.Style.Red)),
                             others => <>);
         Dim_Style := Tui.Style.With_Modifier
           (Tui.Style.Default_Style, Tui.Style.Dim);
      end if;
      if Cfg.Colors and then Cfg.Dim then
         Bar_Style := Dim_Style;
         Pct_Style := Dim_Style;
      end if;

      if N = 0 then
         B := Tui.Buffer.Create
           ((X => 0, Y => 0,
             Width => Tui.Geometry.Coordinate (Cfg.Width),
             Height => 0));
         return;
      end if;

      declare
         Info : array (1 .. N) of Row_Info;
         Root_Displayed : Boolean := False;
         Size_W : Natural := 1;
         Tree_W : Natural := 0;
         Name_W : Natural := 0;
         Depth_W : Natural := 1;
         Depth_Vals : array (1 .. N) of Natural := [others => 0];
         Has_Children : array (1 .. N) of Boolean := [others => False];
         Bars_Shown : Boolean;
         Capacity : Natural := 0;
         Left_W : Natural;
         Shift : Natural := 0;
         Tree_Budget : Natural := 0;
         Buf_W : Natural := Cfg.Width;
         W : constant Natural :=
           Du_Calc.Min_Natural (Cfg.Width, Du_Calc.Max_Width);

         function Row_Index_Of (Node_Id : Natural) return Natural;
         function Rel_Of (I : Natural) return Natural;
         function Bar_String
           (Node_Id : Natural; Cap : Natural; Cells : out Natural)
           return String;

         function Row_Index_Of (Node_Id : Natural) return Natural is
         begin
            for J in 1 .. N loop
               if Info (J).Node_Id = Node_Id then
                  return J;
               end if;
            end loop;
            return 0;
         end Row_Index_Of;

         function Rel_Of (I : Natural) return Natural is
         begin
            if Info (I).Depth >= Shift then
               return Du_Calc.Connector_Rel (Info (I).Depth, Shift);
            end if;
            return 0;
         end Rel_Of;

         function Bar_String
           (Node_Id : Natural; Cap : Natural; Cells : out Natural)
           return String
         is
            Nd    : constant Du_Tree.Node :=
              Du_Tree.Get_Node (T, Node_Id);
            Total_V : constant Du_Calc.Size_Value :=
              (if Total < 0 then 0 else Total);
            Solid : constant Natural := Du_Calc.Bar_Solid
              ((if Nd.Size < 0 then 0 else Nd.Size),
               Total_V, Du_Calc.Min_Natural (Cap, Du_Calc.Max_Capacity));
            Cur   : Natural := Solid;
            Glyphs : Unbounded_String := Null_Unbounded_String;
            Rev    : Unbounded_String := Null_Unbounded_String;
            Seg    : Unbounded_String;
            Anc   : Natural := Nd.Parent;
         begin
            Cells := 0;
            Seg := Null_Unbounded_String;
            for K in 1 .. Solid loop
               Append (Seg, G_Full);
            end loop;
            Append (Glyphs, Seg);
            Rev := Seg;
            --  dust suppresses ancestor shading entirely with --skip-total
            --  and in the flattened -F view; otherwise only displayed
            --  ancestors contribute their depth-shaded extents.
            if not Cfg.Skip_Total and then not Cfg.Only_File then
               while Anc /= 0 and then Anc /= Root_Id loop
                  declare
                     A : constant Du_Tree.Node :=
                       Du_Tree.Get_Node (T, Anc);
                  begin
                     if Row_Index_Of (Anc) /= 0 then
                        declare
                           Ext    : constant Natural := Du_Calc.Bar_Solid
                             ((if A.Size < 0 then 0 else A.Size),
                              Total_V,
                              Du_Calc.Min_Natural
                                (Cap, Du_Calc.Max_Capacity));
                           Target : constant Natural :=
                             Du_Calc.Min_Natural (Ext, Cap);
                        begin
                           if Target > Cur then
                              Seg := Null_Unbounded_String;
                              for K in 1 ..
                                Du_Calc.Extent_Growth (Cur, Target)
                              loop
                                 Append (Seg, Shade_Glyph (A.Depth));
                              end loop;
                              Append (Glyphs, Seg);
                              Rev := Seg & Rev;
                              Cur := Target;
                           end if;
                        end;
                     end if;
                     Anc := A.Parent;
                  end;
               end loop;
            end if;
            Cells := Cur;
            if Cfg.Bars_On_Right then
               return To_String (Rev);
            end if;
            return To_String (Glyphs);
         end Bar_String;

      begin
         for I in 1 .. N loop
            declare
               Id   : constant Natural := Rows.Element (I).Node_Id;
               Nd   : constant Du_Tree.Node := Du_Tree.Get_Node (T, Id);
               Name : constant String :=
                 (if Cfg.Full_Paths
                  then To_String (Nd.Path)
                  else To_String (Nd.Name));
            begin
               Info (I).Node_Id := Id;
               Info (I).Depth := Rows.Element (I).Depth;
               Info (I).Is_Root := Id = Root_Id;
               Info (I).Kind := Nd.Kind;
               Info (I).Size := Nd.Size;
               Info (I).Parent :=
                 (if Id = Root_Id then 0
                  elsif Cfg.Only_File then Root_Id
                  else Nd.Parent);
               Info (I).Name := To_Unbounded_String (Name);
               Info (I).Size_Str := To_Unbounded_String
                 ((if Cfg.Filecount then Img (Nd.Size)
                   else Format_Size (Nd.Size, Cfg.Format)));
               if Info (I).Is_Root then
                  Root_Displayed := True;
               end if;
            end;
         end loop;

         if not Root_Displayed then
            Shift := 1;
         end if;

         for I in 1 .. N loop
            if Info (I).Is_Root then
               Info (I).Corner := To_Unbounded_String
                 ((if Cfg.Reverse_Order then G_Bot else G_Top));
            else
               declare
                  Idx : Natural := 0;
                  Cnt : Natural := 0;
               begin
                  for J in 1 .. N loop
                     if Info (J).Parent = Info (I).Parent then
                        Cnt := Cnt + 1;
                        if J = I then
                           Idx := Cnt;
                        end if;
                     end if;
                  end loop;
                  if Cfg.Reverse_Order then
                     Info (I).Corner := To_Unbounded_String
                       ((if Idx = Cnt then G_Bot else G_Tee));
                  else
                     Info (I).Corner := To_Unbounded_String
                       ((if Idx = 1 then G_Top else G_Tee));
                  end if;
               end;
            end if;
         end loop;

         for I in 1 .. N loop
            for J in 1 .. N loop
               if Info (J).Parent = Info (I).Node_Id then
                  Has_Children (I) := True;
                  exit;
               end if;
            end loop;
         end loop;

         for I in 1 .. N loop
            Size_W := Du_Calc.Max_Natural
              (Size_W, Length (Info (I).Size_Str));
            Tree_W := Du_Calc.Max_Natural
              (Tree_W,
               Du_Calc.Tree_Cell_Width
                 (Info (I).Depth, Length (Info (I).Name)));
            Name_W := Du_Calc.Max_Natural
              (Name_W, Length (Info (I).Name));
            Depth_Vals (I) := Du_Calc.Depth_After_Skip
              (Info (I).Depth, Cfg.Skip_Total);
            Depth_W := Du_Calc.Max_Natural
              (Depth_W, Du_Calc.Digit_Count (Depth_Vals (I)));
         end loop;

         Left_W := Du_Calc.Left_Width (Size_W, Tree_W);
         Capacity := Du_Calc.Bar_Capacity (W, Size_W, Tree_W);
         Bars_Shown :=
           (not Cfg.Screen_Reader)
           and then (not Cfg.No_Percent_Bars)
           and then Capacity > 0;

         if not Bars_Shown and then not Cfg.Screen_Reader then
            Tree_Budget := Du_Calc.Tree_Budget (W, Size_W);
         end if;

         for I in 1 .. N loop
            if Bars_Shown or else Cfg.Screen_Reader then
               Info (I).Out_Name := Info (I).Name;
            else
               declare
                  Rel    : constant Natural := Rel_Of (I);
                  Budget : constant Natural :=
                    Du_Calc.Name_Budget (Tree_Budget, Rel);
               begin
                  Info (I).Out_Name := To_Unbounded_String
                    (Truncated_Name (To_String (Info (I).Name), Budget));
               end;
            end if;
         end loop;

         if Cfg.Screen_Reader then
            Buf_W := Du_Calc.Max_Natural
              (Cfg.Width,
               Du_Calc.Screen_Reader_Line_Width
                 (Name_W, Depth_W, Size_W));
         end if;

         B := Tui.Buffer.Create
           ((X => 0, Y => 0,
             Width => Tui.Geometry.Coordinate (Buf_W),
             Height => Tui.Geometry.Coordinate (N)));

         if Cfg.Screen_Reader then
            for I in 1 .. N loop
               declare
                  Y       : constant Natural := I - 1;
                  Is_Dir  : constant Boolean :=
                    Info (I).Kind = Du_Tree.Dir_Node;
                  Name    : constant String :=
                    To_String (Info (I).Name);
                  Pad     : constant Natural :=
                    Du_Calc.Pad_Count (Name'Length, Name_W);
                  Size_Str : constant String :=
                    To_String (Info (I).Size_Str);
                  Depth_Str : constant String :=
                    Img_N (Depth_Vals (I));
                  Depth_Pad : constant Natural :=
                    Du_Calc.Pad_Count
                      (Du_Calc.Digit_Count (Depth_Vals (I)), Depth_W);
                  Pct_Str : constant String := Pad_Left
                    (Img_N (Percent_Rounded
                              (Info (I).Size, Total))
                     & "%", 4);
                  Depth_Col : constant Natural :=
                    Du_Calc.Reader_Depth_Pos (Name_W);
                  Size_Col : constant Natural :=
                    Du_Calc.Reader_Size_Pos (Name_W, Depth_W);
                  Pct_Col : constant Natural :=
                    Du_Calc.Reader_Pct_Pos (Name_W, Depth_W, Size_W);
               begin
                  if Is_Dir and then Cfg.Colors then
                     Put (B, 0, Y, Name & Spaces (Pad), Dir_Style);
                  else
                     Put (B, 0, Y, Name, Tui.Style.Default_Style);
                     if Pad > 0 then
                        Put (B, Name'Length, Y, Spaces (Pad),
                             Tui.Style.Default_Style);
                     end if;
                  end if;
                  Put (B, Depth_Col + Depth_Pad, Y, Depth_Str,
                       Tui.Style.Default_Style);
                  Put (B, Size_Col + Du_Calc.Pad_Count
                         (Size_Str'Length, Size_W),
                       Y, Size_Str,
                       (if Info (I).Is_Root and then Cfg.Colors
                        then Root_Size_Style
                        else Tui.Style.Default_Style));
                  Put (B, Pct_Col, Y, Pct_Str, Pct_Style);
               end;
            end loop;
         else
            for I in 1 .. N loop
               declare
                  Y       : constant Natural := I - 1;
                  Is_Dir  : constant Boolean :=
                    Info (I).Kind = Du_Tree.Dir_Node;
                  Rel     : constant Natural := Rel_Of (I);
                  Size_Str : constant String :=
                    Pad_Left (To_String (Info (I).Size_Str), Size_W);
                  Prefix  : Unbounded_String := Null_Unbounded_String;
                  Tee     : array (0 .. Rel) of Boolean :=
                    [others => False];
                  Tree_X  : constant Natural :=
                    Du_Calc.Tree_Column_Pos (Size_W);
                  Name_X  : constant Natural :=
                    Du_Calc.Name_Column_Pos (Tree_X, Rel);
                  Out_Nm  : constant String :=
                    To_String (Info (I).Out_Name);
                  Corner  : constant String :=
                    To_String (Info (I).Corner);
                  End_G   : constant String :=
                    (if Has_Children (I)
                     then (if Cfg.Reverse_Order then G_Down else G_Up)
                     else G_Hor);
               begin
                  Put (B, 0, Y, Size_Str,
                       (if Info (I).Is_Root and then Cfg.Colors
                        then Root_Size_Style
                        else Tui.Style.Default_Style));

                  declare
                     Anc : Natural :=
                       Du_Tree.Get_Node (T, Info (I).Node_Id).Parent;
                  begin
                     while Anc /= 0 loop
                        declare
                           J : constant Natural := Row_Index_Of (Anc);
                        begin
                           if J /= 0
                             and then To_String (Info (J).Corner) = G_Tee
                             and then Info (J).Depth >= Shift
                           then
                              declare
                                 Col : constant Natural :=
                                   Du_Calc.Connector_Rel
                                     (Info (J).Depth, Shift);
                              begin
                                 if Col < Rel then
                                    Tee (Col) := True;
                                 end if;
                              end;
                           end if;
                        end;
                        Anc := Du_Tree.Get_Node (T, Anc).Parent;
                     end loop;
                  end;

                  if Rel > 0 then
                     for C in 0 .. Rel - 1 loop
                        if Tee (C) then
                           Append (Prefix, G_Ver);
                        else
                           Append (Prefix, " ");
                        end if;
                     end loop;
                  end if;
                  Append
                    (Prefix,
                     Corner & G_Hor & End_G & " ");
                  Put (B, Tree_X, Y, To_String (Prefix),
                       Tui.Style.Default_Style);

                  if Bars_Shown then
                     declare
                        Prefix_Len : constant Natural :=
                          Du_Calc.Prefix_Length (Rel);
                        Pad    : constant Natural :=
                          Du_Calc.Pad_Count
                            (Prefix_Len + Out_Nm'Length, Tree_W);
                        Bar_Cells : Natural := 0;
                        Bar    : constant String :=
                          Bar_String
                            (Info (I).Node_Id, Capacity, Bar_Cells);
                        Pad_N  : constant Natural :=
                          Du_Calc.Pad_Count (Bar_Cells, Capacity);
                        Field  : constant String :=
                          (if Cfg.Bars_On_Right
                           then Spaces (Pad_N) & Bar
                           else Bar & Spaces (Pad_N)) & " ";
                        X_LB   : constant Natural :=
                          Du_Calc.Bar_Left_Pos (Left_W);
                        X_RB   : constant Natural :=
                          Du_Calc.Bar_Right_Pos (Left_W, Capacity);
                        Pct_Str : constant String := Pad_Left
                          (Img_N (Percent_Rounded
                                    (Info (I).Size, Total))
                           & "%", 4);
                     begin
                        if Is_Dir and then Cfg.Colors then
                           Put (B, Name_X, Y,
                                Out_Nm & Spaces (Pad), Dir_Style);
                        else
                           Put (B, Name_X, Y, Out_Nm,
                                Tui.Style.Default_Style);
                           if Pad > 0 then
                              Put (B, Name_X + Out_Nm'Length, Y,
                                   Spaces (Pad),
                                   Tui.Style.Default_Style);
                           end if;
                        end if;
                        Put (B, X_LB, Y, G_Ver,
                             Tui.Style.Default_Style);
                        Put (B, X_LB + 1, Y, Field, Bar_Style);
                        Put (B, X_RB, Y, G_Ver,
                             Tui.Style.Default_Style);
                        Put (B, Du_Calc.Pct_Pos (X_RB), Y, Pct_Str,
                             Pct_Style);
                     end;
                  else
                     Put (B, Name_X, Y, Out_Nm,
                          (if Is_Dir and then Cfg.Colors
                           then Dir_Style
                           else Tui.Style.Default_Style));
                  end if;
               end;
            end loop;
         end if;
      end;
   end Render_To_Buffer;

   function Draw_Buffer
     (T : Du_Tree.Tree; Cfg : Config) return Tui.Buffer.Buffer
   is
      B : Tui.Buffer.Buffer;
   begin
      Render_To_Buffer (T, Cfg, B);
      return B;
   end Draw_Buffer;

   function To_ANSI
     (B : Tui.Buffer.Buffer; Colors : Boolean) return String
   is
      R      : constant Tui.Geometry.Rect := Tui.Buffer.Area (B);
      Result : Unbounded_String := Null_Unbounded_String;
      Reset  : constant String := ESC & "[0m";
   begin
      if Tui.Geometry.Is_Empty (R) then
         return "";
      end if;
      for Row in R.Y .. Tui.Geometry.Bottom (R) - 1 loop
         declare
            Current : Tui.Style.Style := Tui.Style.Default_Style;
            Last    : Tui.Geometry.Coordinate := R.X;
            Any     : Boolean := False;
         begin
            for Col in R.X .. Tui.Geometry.Right (R) - 1 loop
               declare
                  Sym : constant String :=
                    Tui.Buffer.Symbol_Strings.To_String
                      (Tui.Buffer.Get (B, Col, Row).Symbol);
               begin
                  if Sym /= "" and then Sym /= " " then
                     Last := Col;
                     Any := True;
                  end if;
               end;
            end loop;
            if Any then
               for Col in R.X .. Last loop
                  declare
                     Cell : constant Tui.Buffer.Cell :=
                       Tui.Buffer.Get (B, Col, Row);
                     Sym  : constant String :=
                       Tui.Buffer.Symbol_Strings.To_String
                         (Cell.Symbol);
                     Ch   : constant String :=
                       (if Sym = "" then " " else Sym);
                  begin
                     if Colors and then Cell.Style /= Current then
                        if Current /= Tui.Style.Default_Style then
                           Append (Result, Reset);
                        end if;
                        if Cell.Style /= Tui.Style.Default_Style then
                           Append
                             (Result,
                              Tui.Backends.ANSI.Style_To_SGR
                                (Cell.Style));
                        end if;
                        Current := Cell.Style;
                     end if;
                     Append (Result, Ch);
                  end;
               end loop;
            end if;
            if Colors and then Current /= Tui.Style.Default_Style then
               Append (Result, Reset);
            end if;
            Append (Result, LF);
         end;
      end loop;
      return To_String (Result);
   end To_ANSI;

end Du_Render;
