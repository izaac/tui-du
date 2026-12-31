package body Du_Tree is

   use Ada.Strings.Unbounded;
   use type Ada.Containers.Count_Type;

   package Id_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Natural);

   function Before
     (T : Tree; A, B : Natural; By_Size : Boolean) return Boolean;
   function Children_Of
     (T : Tree; Parent : Natural; By_Size : Boolean)
      return Id_Vectors.Vector;

   function Add_Node
     (T      : in out Tree;
      Name   : String;
      Path   : String;
      Kind   : Node_Kind;
      Size   : Long_Long_Integer;
      Depth  : Natural;
      Parent : Natural) return Natural
   is
      Id : constant Natural := Natural (T.Nodes.Length) + 1;
   begin
      T.Nodes.Append
        (Node'(Id     => Id,
               Parent => Parent,
               Name   => To_Unbounded_String (Name),
               Path   => To_Unbounded_String (Path),
               Kind   => Kind,
               Size   => Size,
               Depth  => Depth));
      return Id;
   end Add_Node;

   function Get_Node (T : Tree; Id : Natural) return Node is
   begin
      return T.Nodes.Element (Id);
   end Get_Node;

   procedure Set_Size
     (T : in out Tree; Id : Natural; Size : Long_Long_Integer)
   is
      N : Node := T.Nodes.Element (Id);
   begin
      N.Size := Size;
      T.Nodes.Replace_Element (Id, N);
   end Set_Size;

   function Count (T : Tree) return Natural is
   begin
      return Natural (T.Nodes.Length);
   end Count;

   function Total (T : Tree) return Long_Long_Integer is
   begin
      if T.Root_Id = 0 or else T.Nodes.Is_Empty then
         return 0;
      end if;
      return T.Nodes.Element (T.Root_Id).Size;
   end Total;

   function Before
     (T : Tree; A, B : Natural; By_Size : Boolean) return Boolean
   is
      NA : constant Node := T.Nodes.Element (A);
      NB : constant Node := T.Nodes.Element (B);
      SA : constant String := To_String (NA.Name);
      SB : constant String := To_String (NB.Name);
   begin
      if By_Size and then NA.Size /= NB.Size then
         return NA.Size < NB.Size;
      end if;
      if SA /= SB then
         return SA < SB;
      end if;
      return A < B;
   end Before;

   function Children_Of
     (T : Tree; Parent : Natural; By_Size : Boolean)
      return Id_Vectors.Vector
   is
      Ids : Id_Vectors.Vector;
   begin
      for Id in 1 .. Count (T) loop
         if T.Nodes.Element (Id).Parent = Parent then
            Ids.Append (Id);
         end if;
      end loop;
      if Ids.Length > 1 then
         for I in 2 .. Natural (Ids.Length) loop
            declare
               Key : constant Natural := Ids.Element (I);
               J   : Natural := I - 1;
            begin
               while J >= 1
                 and then Before (T, Key, Ids.Element (J), By_Size)
               loop
                  Ids.Replace_Element (J + 1, Ids.Element (J));
                  J := J - 1;
               end loop;
               Ids.Replace_Element (J + 1, Key);
            end;
         end loop;
      end if;
      return Ids;
   end Children_Of;

   function Select_Rows
     (T : Tree; Opt : Selection_Options) return Row_Vectors.Vector
   is
      Total_Nodes : constant Natural := Count (T);
      Order_Index : array (1 .. Total_Nodes) of Natural :=
        [others => 0];
      Display_Index : array (1 .. Total_Nodes) of Natural :=
        [others => 0];
      Next_Index  : Natural := 0;
      Selected    : array (1 .. Total_Nodes) of Boolean :=
        [others => False];
      Nonroot     : Row_Vectors.Vector;
      Result      : Row_Vectors.Vector;

      function Passes (Id : Natural; Flat : Boolean) return Boolean;
      procedure Assign_Order (Id : Natural);
      procedure Assign_Display (Id : Natural);
      procedure Walk (Id : Natural);
      function Has_Children (Id : Natural) return Boolean;

      function Has_Children (Id : Natural) return Boolean is
      begin
         for J in 1 .. Total_Nodes loop
            if T.Nodes.Element (J).Parent = Id then
               return True;
            end if;
         end loop;
         return False;
      end Has_Children;

      function Passes (Id : Natural; Flat : Boolean) return Boolean is
         N : constant Node := T.Nodes.Element (Id);
         D : Natural := N.Depth;
      begin
         if Opt.Only_Dir and then N.Kind /= Dir_Node then
            return False;
         end if;
         if Opt.Only_File and then N.Kind = Dir_Node then
            --  dust -F keeps leaf directories (empty directories) as rows.
            if not Flat or else Has_Children (Id) then
               return False;
            end if;
         end if;
         if Opt.Has_Min_Size and then N.Size <= Opt.Min_Size then
            return False;
         end if;
         if Flat then
            if Opt.Max_Depth < 1 then
               return False;
            end if;
         else
            if T.Multiple_Roots and then D > 0 then
               D := D - 1;
            end if;
            if D > Opt.Max_Depth then
               return False;
            end if;
         end if;
         return True;
      end Passes;

      procedure Assign_Order (Id : Natural) is
         Kids : constant Id_Vectors.Vector :=
           Children_Of (T, Id, By_Size => False);
      begin
         Next_Index := Next_Index + 1;
         Order_Index (Id) := Next_Index;
         for K of Kids loop
            Assign_Order (K);
         end loop;
      end Assign_Order;

      procedure Assign_Display (Id : Natural) is
         Kids : constant Id_Vectors.Vector :=
           Children_Of (T, Id, By_Size => True);
      begin
         for K of Kids loop
            Assign_Display (K);
         end loop;
         Next_Index := Next_Index + 1;
         Display_Index (Id) := Next_Index;
      end Assign_Display;

      procedure Walk (Id : Natural) is
         Kids : constant Id_Vectors.Vector :=
           Children_Of (T, Id, By_Size => True);
      begin
         for K of Kids loop
            Walk (K);
            if Selected (K) then
               Nonroot.Append
                 (Row'(Node_Id => K,
                       Depth   => T.Nodes.Element (K).Depth));
            end if;
         end loop;
      end Walk;

   begin
      if Total_Nodes = 0 or else T.Root_Id = 0 then
         return Result;
      end if;
      Assign_Order (T.Root_Id);
      Next_Index := 0;
      Assign_Display (T.Root_Id);

      --  -n (and the default line limit) keeps the N largest candidates
      --  ranked by size descending, tie-broken by reverse DFS pre-order
      --  (later alphabetical pre-order index first), as dust 1.2.7 does.
      declare
         Cands : Id_Vectors.Vector;
         Effective : constant Natural :=
           (if Opt.Has_Number_Of_Lines
            then Opt.Number_Of_Lines
            else Opt.Default_Limit);
         Keep : Natural;
      begin
         for Id in 1 .. Total_Nodes loop
            if Id /= T.Root_Id
              and then Passes (Id, Flat => Opt.Only_File)
            then
               Cands.Append (Id);
            end if;
         end loop;
         if Effective < Natural (Cands.Length) then
            for I in 2 .. Natural (Cands.Length) loop
               declare
                  Key : constant Natural := Cands.Element (I);
                  J   : Natural := I - 1;
                  KS  : constant Long_Long_Integer :=
                    T.Nodes.Element (Key).Size;
               begin
                  while J >= 1
                    and then
                      (KS > T.Nodes.Element (Cands.Element (J)).Size
                       or else
                         (KS = T.Nodes.Element (Cands.Element (J)).Size
                          and then
                            (if Opt.Filecount
                             then Display_Index (Key)
                               > Display_Index (Cands.Element (J))
                             else Order_Index (Key)
                               > Order_Index (Cands.Element (J)))))
                  loop
                     Cands.Replace_Element (J + 1, Cands.Element (J));
                     J := J - 1;
                  end loop;
                  Cands.Replace_Element (J + 1, Key);
               end;
            end loop;
            Keep := Effective;
         else
            Keep := Natural (Cands.Length);
         end if;
         for I in 1 .. Keep loop
            Selected (Cands.Element (I)) := True;
         end loop;
      end;

      if Opt.Only_File then
         declare
            Ids : Id_Vectors.Vector;
         begin
            for Id in 1 .. Total_Nodes loop
               if Selected (Id) then
                  Ids.Append (Id);
               end if;
            end loop;
            for I in 2 .. Natural (Ids.Length) loop
               declare
                  Key : constant Natural := Ids.Element (I);
                  J   : Natural := I - 1;
                  KS  : constant Long_Long_Integer :=
                    T.Nodes.Element (Key).Size;
               begin
                  while J >= 1
                    and then
                      (KS < T.Nodes.Element (Ids.Element (J)).Size
                       or else
                         (KS = T.Nodes.Element (Ids.Element (J)).Size
                          and then Order_Index (Key)
                            < Order_Index (Ids.Element (J))))
                  loop
                     Ids.Replace_Element (J + 1, Ids.Element (J));
                     J := J - 1;
                  end loop;
                  Ids.Replace_Element (J + 1, Key);
               end;
            end loop;
            for Id of Ids loop
               Nonroot.Append (Row'(Node_Id => Id, Depth => 1));
            end loop;
         end;
      else
         Walk (T.Root_Id);
      end if;

      declare
         Len : constant Natural := Natural (Nonroot.Length);
      begin
         if Len > 0 then
            for I in 1 .. Len loop
               Result.Append (Nonroot.Element (I));
            end loop;
         end if;
      end;

      if not Opt.Skip_Total then
         Result.Append (Row'(Node_Id => T.Root_Id, Depth => 0));
      end if;

      if Opt.Reverse_Order and then Result.Length > 1 then
         declare
            Len : constant Natural := Natural (Result.Length);
            Tmp : Row;
         begin
            for I in 1 .. Len / 2 loop
               Tmp := Result.Element (I);
               Result.Replace_Element
                 (I, Result.Element (Len - I + 1));
               Result.Replace_Element (Len - I + 1, Tmp);
            end loop;
         end;
      end if;
      return Result;
   end Select_Rows;

end Du_Tree;
