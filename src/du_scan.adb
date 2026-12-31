with GNAT.Directory_Operations;
with Du_Calc;
with Du_Posix;

package body Du_Scan is

   use Ada.Strings.Unbounded;
   use type Du_Posix.Entry_Kind;

   procedure Scan
     (Paths       : Du_CLI.String_Vectors.Vector;
      Opt         : Scan_Options;
      T           : out Du_Tree.Tree;
      Status      : out Scan_Status;
      Failed_Path : out Ada.Strings.Unbounded.Unbounded_String)
   is
      function Normalize (Path : String) return String;
      function Base_Name (Path : String) return String;
      function Join (Dir, Name : String) return String;
      function Scan_Path
        (Path    : String;
         Name    : String;
         Parent  : Natural;
         Depth   : Natural;
         Is_Top  : Boolean;
         Missing : out Boolean) return Natural;

      function Normalize (Path : String) return String is
         Last : Natural := Path'Last;
      begin
         if Path'Length = 0 then
            return "";
         end if;
         while Last > Path'First and then Path (Last) = '/' loop
            Last := Last - 1;
         end loop;
         return Path (Path'First .. Last);
      end Normalize;

      function Base_Name (Path : String) return String is
      begin
         if Path = "." then
            return ".";
         end if;
         for I in reverse Path'Range loop
            if Path (I) = '/' then
               if I = Path'Last then
                  return "/";
               end if;
               return Path (I + 1 .. Path'Last);
            end if;
         end loop;
         return Path;
      end Base_Name;

      function Join (Dir, Name : String) return String is
      begin
         if Dir = "/" then
            return "/" & Name;
         elsif Dir = "." then
            return "./" & Name;
         else
            return Dir & "/" & Name;
         end if;
      end Join;

      function Scan_Path
        (Path    : String;
         Name    : String;
         Parent  : Natural;
         Depth   : Natural;
         Is_Top  : Boolean;
         Missing : out Boolean) return Natural
      is
         Kind   : Du_Posix.Entry_Kind;
         Size   : Long_Long_Integer;
         Blocks : Long_Long_Integer;
      begin
         Missing := False;
         Du_Posix.Lstat (Path, Kind, Size, Blocks);
         if Kind = Du_Posix.Missing then
            Missing := True;
            return 0;
         end if;
         if Kind = Du_Posix.Directory then
            declare
               Own    : constant Du_Calc.Size_Value :=
                 Du_Calc.Dir_Cost
                   (Opt.Apparent_Size, Opt.Filecount, Size, Blocks);
               Id     : constant Natural :=
                 Du_Tree.Add_Node
                   (T, Name, Path, Du_Tree.Dir_Node,
                    Long_Long_Integer (Own), Depth, Parent);
               Sum    : Du_Calc.Size_Value := Own;
               Dir    : GNAT.Directory_Operations.Dir_Type;
               Opened : Boolean := False;
               Buf    : String (1 .. 1024);
               Last   : Natural;
            begin
               begin
                  GNAT.Directory_Operations.Open (Dir, Path);
                  Opened := True;
               exception
                  when GNAT.Directory_Operations.Directory_Error =>
                     Opened := False;
               end;
               if Opened then
                  loop
                     begin
                        GNAT.Directory_Operations.Read (Dir, Buf, Last);
                     exception
                        when GNAT.Directory_Operations.Directory_Error =>
                           exit;
                     end;
                     exit when Last = 0;
                     declare
                        Entry_Name : constant String := Buf (1 .. Last);
                     begin
                        if Entry_Name = "."
                          or else Entry_Name = ".."
                        then
                           null;
                        elsif Opt.Ignore_Hidden
                          and then Entry_Name (Entry_Name'First) = '.'
                        then
                           null;
                        else
                           declare
                              Child_Missing : Boolean;
                              Child_Path    : constant String :=
                                Join (Path, Entry_Name);
                              Child_Id      : constant Natural :=
                                Scan_Path
                                  (Child_Path, Entry_Name, Id, Depth + 1,
                                   Is_Top => False,
                                   Missing => Child_Missing);
                           begin
                              if not Child_Missing then
                                 Sum := Du_Calc.Add_Saturating
                                   (Sum,
                                    Du_Calc.Size_Value
                                      (Du_Tree.Get_Node (T, Child_Id).Size));
                              end if;
                           end;
                        end if;
                     end;
                  end loop;
                  if GNAT.Directory_Operations.Is_Open (Dir) then
                     GNAT.Directory_Operations.Close (Dir);
                     Opened := False;
                  end if;
               end if;
               Du_Tree.Set_Size (T, Id, Long_Long_Integer (Sum));
               return Id;
            exception
               when others =>
                  if Opened
                    and then GNAT.Directory_Operations.Is_Open (Dir)
                  then
                     begin
                        GNAT.Directory_Operations.Close (Dir);
                     exception
                        when others => null;
                     end;
                  end if;
                  raise;
            end;
         else
            declare
               Node_Kind : constant Du_Tree.Node_Kind :=
                 (case Kind is
                     when Du_Posix.Regular => Du_Tree.File_Node,
                     when Du_Posix.Symlink => Du_Tree.Symlink_Node,
                     when others => Du_Tree.Other_Node);
               Own : constant Du_Calc.Size_Value :=
                 Du_Calc.Non_Dir_Cost
                   (Opt.Apparent_Size, Opt.Filecount,
                    Is_Regular => Kind = Du_Posix.Regular,
                    Is_Top => Is_Top, Stat_Size => Size,
                    Stat_Blocks => Blocks);
            begin
               return Du_Tree.Add_Node
                 (T, Name, Path, Node_Kind,
                  Long_Long_Integer (Own), Depth, Parent);
            end;
         end if;
      end Scan_Path;

      Count : Natural;
   begin
      T.Nodes.Clear;
      T.Root_Id := 0;
      T.Multiple_Roots := False;
      Status := Ok;
      Failed_Path := Null_Unbounded_String;
      Count := Natural (Paths.Length);

      if Count <= 1 then
         declare
            Raw  : constant String :=
              (if Count = 0 then "."
               else To_String (Paths.Element (1)));
            Path : constant String := Normalize (Raw);
            Missing : Boolean;
         begin
            declare
               Id : constant Natural :=
                 Scan_Path
                   (Path, Base_Name (Path), 0, 0, Is_Top => True,
                    Missing => Missing);
            begin
               if Missing then
                  Status := Not_Found;
                  Failed_Path := To_Unbounded_String (Raw);
                  return;
               end if;
               T.Root_Id := Id;
            end;
         end;
      else
         declare
            Root : constant Natural :=
              Du_Tree.Add_Node
                (T, "(total)", "(total)", Du_Tree.Dir_Node, 0, 0, 0);
            Sum  : Du_Calc.Size_Value := 0;
         begin
            T.Root_Id := Root;
            T.Multiple_Roots := True;
            for I in 1 .. Count loop
               declare
                  Raw  : constant String :=
                    To_String (Paths.Element (I));
                  Path : constant String := Normalize (Raw);
                  Missing : Boolean;
                  Id   : constant Natural :=
                    Scan_Path
                      (Path, Base_Name (Path), Root, 1, Is_Top => True,
                       Missing => Missing);
               begin
                  if Missing then
                     Status := Not_Found;
                     Failed_Path := To_Unbounded_String (Raw);
                     return;
                  end if;
                  Sum := Du_Calc.Add_Saturating
                    (Sum,
                     Du_Calc.Size_Value
                       (Du_Tree.Get_Node (T, Id).Size));
               end;
            end loop;
            Du_Tree.Set_Size (T, Root, Long_Long_Integer (Sum));
         end;
      end if;
   end Scan;

end Du_Scan;
