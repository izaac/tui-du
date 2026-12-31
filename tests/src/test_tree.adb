with Ada.Strings.Unbounded;
with AUnit.Assertions;
with Du_Tree;

package body Test_Tree is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use Du_Tree;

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
         Id := Add_Node (T, "other", P & "/other", Dir_Node,
                         1096, 1, Root);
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

   function Names (T : Tree; Rows : Row_Vectors.Vector) return String is
      R : Unbounded_String := Null_Unbounded_String;
   begin
      for I in 1 .. Natural (Rows.Length) loop
         if I > 1 then
            Append (R, ",");
         end if;
         Append (R, To_String
           (Get_Node (T, Rows.Element (I).Node_Id).Name));
      end loop;
      return To_String (R);
   end Names;

   procedure Same (Got, Want, Msg : String) is
   begin
      Assert (Got = Want, Msg & ": got [" & Got & "] want [" & Want & "]");
   end Same;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine
        (T, Test_Order_And_Ties'Access, "Post-order, sorting and ties");
      Register_Routine
        (T, Test_Depth_And_Min_Size'Access, "Depth and min-size filters");
      Register_Routine
        (T, Test_Only_Dir_And_File'Access, "Only-dir and flattened files");
      Register_Routine
        (T, Test_Lines_Skip_Reverse'Access,
         "Line limits, skip-total and reverse");
      Register_Routine
        (T, Test_Multiple_And_Filecount'Access,
         "Multiple roots and filecount ordering");
   end Register_Tests;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Test_Tree");
   end Name;

   overriding function Location (T : Test_Case)
     return AUnit.Test_Info.Tested_Location
   is
      pragma Unreferenced (T);
   begin
      return (Tested_File => null, Tested_Line => -1,
              Tested_Column => -1, Tested_Name => null);
   end Location;

   procedure Test_Order_And_Ties
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      F  : constant Tree := Build_Fixture;
      R  : constant Row_Vectors.Vector :=
        Select_Rows (F, (others => <>));
      O  : constant Row_Vectors.Vector :=
        Select_Rows
          (F, (Default_Limit => Natural'Last, others => <>));
      DT : Tree;
      Root : Natural;
   begin
      Assert (Total (F) = 27044, "fixture total");
      Same (Names (F, O),
            ".hidden,eps.txt,other,alpha.txt,delta.dat,deep,"
            & "gamma.log,sub,beta.bin,tree",
            "default post-order");
      Assert (Natural (O.Length) = 10, "ten rows");
      Assert (Natural (R.Length) = 10,
              "Natural'Last default limit shows all rows");

      --  Ties sort by name ascending; DFS alphabetical order breaks flat ties.
      Root := Add_Node (DT, "ties", "ties", Dir_Node, 5000, 0, 0);
      DT.Root_Id := Root;
      declare
         Id : Natural;
      begin
         Id := Add_Node (DT, "b.txt", "ties/b.txt", File_Node, 1000, 1, Root);
         Id := Add_Node (DT, "a.txt", "ties/a.txt", File_Node, 1000, 1, Root);
         Id := Add_Node (DT, "c.txt", "ties/c.txt", File_Node, 1000, 1, Root);
         Id := Add_Node (DT, ".dot", "ties/.dot", File_Node, 1000, 1, Root);
         Id := Add_Node (DT, "dirB", "ties/dirB", Dir_Node, 1100, 1, Root);
         Id := Add_Node (DT, "dirA", "ties/dirA", Dir_Node, 1100, 1, Root);
      end;
      Same (Names (DT, Select_Rows
              (DT, (Default_Limit => Natural'Last, others => <>))),
            ".dot,a.txt,b.txt,c.txt,dirA,dirB,ties",
            "ties sorted by name");
      Same (Names (DT, Select_Rows
              (DT, (Only_File => True,
                    Default_Limit => Natural'Last, others => <>))),
            ".dot,a.txt,b.txt,c.txt,dirA,dirB,ties",
            "flat files and leaf dirs tie order");
   end Test_Order_And_Ties;

   procedure Test_Depth_And_Min_Size
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      F : constant Tree := Build_Fixture;
      function Sel
        (Depth : Natural; Has_Min : Boolean; Min : Long_Long_Integer)
         return String
      is
         Rows : constant Row_Vectors.Vector :=
           Select_Rows
             (F, (Max_Depth => Depth,
                  Has_Min_Size => Has_Min, Min_Size => Min,
                  Default_Limit => Natural'Last, others => <>));
      begin
         return Names (F, Rows);
      end Sel;
      ZT : Tree;
      Root : Natural;
   begin
      Same (Sel (0, False, 0), "tree", "depth 0");
      Same (Sel (1, False, 0), ".hidden,other,alpha.txt,sub,beta.bin,tree",
            "depth 1");
      Same (Sel (2, False, 0),
            ".hidden,eps.txt,other,alpha.txt,deep,gamma.log,sub,"
            & "beta.bin,tree",
            "depth 2");
      Same (Sel (3, False, 0),
            ".hidden,eps.txt,other,alpha.txt,delta.dat,deep,"
            & "gamma.log,sub,beta.bin,tree",
            "depth 3 all");
      Same (Sel (Natural'Last, True, 3000),
            "alpha.txt,gamma.log,sub,beta.bin,tree",
            "min-size 3000");
      Same (Sel (Natural'Last, True, 4000),
            "gamma.log,sub,beta.bin,tree",
            "min-size strict greater than 4000");
      Same (Sel (Natural'Last, True, 0),
            ".hidden,eps.txt,other,alpha.txt,delta.dat,deep,"
            & "gamma.log,sub,beta.bin,tree",
            "min-size 0 keeps positive sizes");
      Same (Sel (Natural'Last, True, 11999),
            "beta.bin,tree", "min-size 11999");
      Same (Sel (Natural'Last, True, 12000), "tree",
            "min-size 12000 excludes equal");

      Root := Add_Node (ZT, "z", "z", Dir_Node, 100, 0, 0);
      ZT.Root_Id := Root;
      declare
         Id : Natural;
      begin
         Id := Add_Node (ZT, "a", "z/a", File_Node, 50, 1, Root);
         Id := Add_Node (ZT, "zero", "z/zero", File_Node, 0, 1, Root);
      end;
      Assert (Names (ZT, Select_Rows
                (ZT, (Has_Min_Size => True, Min_Size => 0,
                      Default_Limit => Natural'Last, others => <>)))
              = "a,z",
              "min-size 0 drops zero-sized children");
      Assert (Names (ZT, Select_Rows
                (ZT, (Default_Limit => Natural'Last, others => <>)))
              = "zero,a,z",
              "without min-size zero-sized child sorted first");
   end Test_Depth_And_Min_Size;

   procedure Test_Only_Dir_And_File
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      F : constant Tree := Build_Fixture;
      RD : constant Row_Vectors.Vector :=
        Select_Rows
          (F, (Only_Dir => True, Default_Limit => Natural'Last,
               others => <>));
      RF : constant Row_Vectors.Vector :=
        Select_Rows
          (F, (Only_File => True, Default_Limit => Natural'Last,
               others => <>));
      FT : Tree;
      Root : Natural;
   begin
      Same (Names (F, RD), "other,deep,sub,tree", "only dirs");
      Same (Names (F, Select_Rows
              (F, (Only_Dir => True, Has_Min_Size => True,
                   Min_Size => 3000,
                   Default_Limit => Natural'Last, others => <>))),
            "sub,tree", "only dirs min-size");
      Same (Names (F, RF),
            ".hidden,eps.txt,delta.dat,alpha.txt,gamma.log,beta.bin,tree",
            "only files flattened by size");
      for I in 1 .. Natural (RF.Length) - 1 loop
         Assert (RF.Element (I).Depth = 1, "flattened files at depth 1");
      end loop;
      Assert (RF.Element (Natural (RF.Length)).Depth = 0,
              "root at depth 0");
      Same (Names (F, Select_Rows
              (F, (Only_File => True, Has_Min_Size => True,
                   Min_Size => 3000,
                   Default_Limit => Natural'Last, others => <>))),
            "alpha.txt,gamma.log,beta.bin,tree", "only files min-size");
      Same (Names (F, Select_Rows
              (F, (Only_File => True, Max_Depth => 0,
                   Default_Limit => Natural'Last, others => <>))),
            "tree", "only files depth 0 = root only");
      Same (Names (F, Select_Rows
              (F, (Only_File => True, Max_Depth => 1,
                   Default_Limit => Natural'Last, others => <>))),
            ".hidden,eps.txt,delta.dat,alpha.txt,gamma.log,beta.bin,tree",
            "only files depth 1 shows all flattened");

      --  Equal-size flat files preserve alphabetical DFS pre-order.
      Root := Add_Node (FT, "flat", "flat", Dir_Node, 4300, 0, 0);
      FT.Root_Id := Root;
      declare
         Id : Natural;
      begin
         Id := Add_Node (FT, "b.txt", "flat/b.txt", File_Node, 1000, 1, Root);
         Id := Add_Node (FT, "adir", "flat/adir", Dir_Node, 2100, 1, Root);
         declare
            ADir : constant Natural := Id;
         begin
            Id := Add_Node (FT, "y.txt", "flat/adir/y.txt", File_Node,
                            1000, 2, ADir);
            Id := Add_Node (FT, "x.txt", "flat/adir/x.txt", File_Node,
                            1000, 2, ADir);
         end;
         Id := Add_Node (FT, "z.txt", "flat/z.txt", File_Node, 1000, 1, Root);
      end;
      Same (Names (FT, Select_Rows
              (FT, (Only_File => True, Default_Limit => Natural'Last,
                    others => <>))),
            "x.txt,y.txt,b.txt,z.txt,flat",
            "flat ties follow alphabetical DFS");
   end Test_Only_Dir_And_File;

   procedure Test_Lines_Skip_Reverse
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      F : constant Tree := Build_Fixture;
      function Sel
        (Has : Boolean; N : Natural; Skip : Boolean;
         Rev : Boolean; Limit : Natural := Natural'Last) return String
      is
         Rows : constant Row_Vectors.Vector :=
           Select_Rows
             (F, (Has_Number_Of_Lines => Has,
                  Number_Of_Lines => N,
                  Default_Limit => Limit,
                  Skip_Total => Skip,
                  Reverse_Order => Rev,
                  others => <>));
      begin
         return Names (F, Rows);
      end Sel;
   begin
      Same (Sel (True, 2, False, False),
            "sub,beta.bin,tree", "n=2 plus root");
      Same (Sel (True, 0, False, False), "tree", "n=0 only root");
      Same (Sel (True, 1, False, False),
            "beta.bin,tree", "n=1");
      Same (Sel (True, 2, True, False),
            "sub,beta.bin", "n=2 skip total");
      Same (Sel (True, 1, True, False),
            "beta.bin", "n=1 skip total");
      Same (Sel (True, 0, True, False), "", "n=0 skip total is empty");
      Same (Sel (True, 20, False, False),
            ".hidden,eps.txt,other,alpha.txt,delta.dat,deep,"
            & "gamma.log,sub,beta.bin,tree",
            "n larger than rows");
      Same (Sel (False, 0, False, False, 3),
            "gamma.log,sub,beta.bin,tree", "default limit 3");
      Same (Sel (False, 0, False, False, 0),
            "tree", "default limit 0");
      Same (Sel (False, 0, True, False, 1),
            "beta.bin", "default limit 1 skip");
      Same (Sel (False, 0, True, False),
            ".hidden,eps.txt,other,alpha.txt,delta.dat,deep,"
            & "gamma.log,sub,beta.bin",
            "skip total omits root");
      Same (Sel (False, 0, False, True),
            "tree,beta.bin,sub,gamma.log,deep,delta.dat,alpha.txt,"
            & "other,eps.txt,.hidden",
            "reverse order");
      Same (Sel (False, 0, True, True),
            "beta.bin,sub,gamma.log,deep,delta.dat,alpha.txt,"
            & "other,eps.txt,.hidden",
            "reverse without root");
      Same (Sel (True, 2, False, True),
            "tree,beta.bin,sub", "reverse with n=2");
      Same (Sel (True, 2, True, True),
            "beta.bin,sub", "reverse skip with n=2");
   end Test_Lines_Skip_Reverse;

   procedure Test_Multiple_And_Filecount
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      MT : Tree;
      Root : Natural;
      FT : Tree;
      F_Root : Natural;
   begin
      Root := Add_Node (MT, "(total)", "(total)", Dir_Node,
                        13224, 0, 0);
      MT.Root_Id := Root;
      MT.Multiple_Roots := True;
      declare
         Id : Natural;
      begin
         Id := Add_Node (MT, "alpha.txt", "alpha.txt", File_Node,
                         4000, 1, Root);
         Id := Add_Node (MT, "sub", "sub", Dir_Node, 9224, 1, Root);
         declare
            Sub_Id : constant Natural := Id;
         begin
            Id := Add_Node (MT, "deep", "sub/deep", Dir_Node,
                            2096, 2, Sub_Id);
            Id := Add_Node (MT, "delta.dat", "sub/deep/delta.dat",
                            File_Node, 2000, 3, Id);
            Id := Add_Node (MT, "gamma.log", "sub/gamma.log",
                            File_Node, 7000, 2, Sub_Id);
         end;
      end;
      Assert (Total (MT) = 13224, "multi total");
      Same (Names (MT, Select_Rows
              (MT, (Default_Limit => Natural'Last, others => <>))),
            "alpha.txt,delta.dat,deep,gamma.log,sub,(total)",
            "multiple roots post-order");
      Same (Names (MT, Select_Rows
              (MT, (Skip_Total => True,
                    Default_Limit => Natural'Last, others => <>))),
            "alpha.txt,delta.dat,deep,gamma.log,sub",
            "multiple roots skip total");
      Same (Names (MT, Select_Rows
              (MT, (Max_Depth => 0,
                    Default_Limit => Natural'Last, others => <>))),
            "alpha.txt,sub,(total)",
            "multiple roots depth 0 keeps path arguments");
      Same (Names (MT, Select_Rows
              (MT, (Max_Depth => 1,
                    Default_Limit => Natural'Last, others => <>))),
            "alpha.txt,deep,gamma.log,sub,(total)",
            "multiple roots depth 1 adds direct children not deep leaves");

      --  Filecount fixture sizes: dust -f numbers.
      F_Root := Add_Node (FT, "tree", "tree", Dir_Node, 6, 0, 0);
      FT.Root_Id := F_Root;
      declare
         Id : Natural;
      begin
         Id := Add_Node (FT, ".hidden", ".hidden", File_Node, 1, 1, F_Root);
         Id := Add_Node (FT, "alpha.txt", "alpha.txt", File_Node, 1, 1, F_Root);
         Id := Add_Node (FT, "beta.bin", "beta.bin", File_Node, 1, 1, F_Root);
         Id := Add_Node (FT, "other", "other", Dir_Node, 1, 1, F_Root);
         declare
            Other : constant Natural := Id;
         begin
            Id := Add_Node (FT, "eps.txt", "other/eps.txt", File_Node,
                            1, 2, Other);
         end;
         Id := Add_Node (FT, "sub", "sub", Dir_Node, 2, 1, F_Root);
         declare
            Sub : constant Natural := Id;
         begin
            Id := Add_Node (FT, "deep", "sub/deep", Dir_Node, 1, 2, Sub);
            declare
               Deep : constant Natural := Id;
            begin
               Id := Add_Node (FT, "delta.dat", "sub/deep/delta.dat",
                               File_Node, 1, 3, Deep);
            end;
            Id := Add_Node (FT, "gamma.log", "sub/gamma.log",
                            File_Node, 1, 2, Sub);
         end;
      end;
      Same (Names (FT, Select_Rows
              (FT, (Default_Limit => Natural'Last, others => <>))),
            ".hidden,alpha.txt,beta.bin,eps.txt,other,delta.dat,"
            & "deep,gamma.log,sub,tree",
            "filecount ordering matches dust");
      Same (Names (FT, Select_Rows
              (FT, (Filecount => True, Has_Number_Of_Lines => True,
                    Number_Of_Lines => 2, others => <>))),
            "gamma.log,sub,tree",
            "filecount n=2 tie picks largest reverse display order");
   end Test_Multiple_And_Filecount;

end Test_Tree;
