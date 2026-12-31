with Ada.Directories;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ada.Strings.Unbounded;
with AUnit.Assertions;
with Du_CLI;
with Du_Posix;
with Du_Scan;
with Du_Tree;
with Interfaces.C;
with Interfaces.C.Strings;

package body Test_Scan is

   use Ada.Strings.Unbounded;
   use AUnit.Assertions;
   use type Du_Scan.Scan_Status;
   use type Du_Tree.Node_Kind;
   use type Interfaces.C.int;

   Base : constant String := "/tmp/tui_du_scan_test";

   function C_Symlink
     (Target : Interfaces.C.Strings.chars_ptr;
      Link   : Interfaces.C.Strings.chars_ptr) return Interfaces.C.int
   with Import, Convention => C, External_Name => "symlink";

   procedure Make_Link (Target, Link : String) is
      T  : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Target);
      L  : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Link);
      Rc : Interfaces.C.int;
   begin
      Rc := C_Symlink (T, L);
      Interfaces.C.Strings.Free (T);
      Interfaces.C.Strings.Free (L);
      Assert (Rc = 0, "symlink created: " & Link);
   end Make_Link;

   procedure Delete_Quietly (Path : String) is
   begin
      begin
         Ada.Directories.Delete_File (Path);
      exception
         when others => null;
      end;
   end Delete_Quietly;

   procedure Cleanup is
   begin
      Delete_Quietly (Base & "/links/linkdir");
      Delete_Quietly (Base & "/links/linkfile");
      Delete_Quietly (Base & "/links/dangling");
      if Ada.Directories.Exists (Base) then
         begin
            Ada.Directories.Delete_Tree (Base);
         exception
            when others =>
               Ada.Directories.Delete_File (Base & "/links/linkdir");
               Ada.Directories.Delete_File (Base & "/links/linkfile");
               Ada.Directories.Delete_File (Base & "/links/dangling");
               Ada.Directories.Delete_Tree (Base);
         end;
      end if;
   end Cleanup;

   procedure Write_Bytes (Path : String; Count : Natural) is
      use Ada.Streams;
      use Ada.Streams.Stream_IO;
      F       : File_Type;
      Chunk   : Stream_Element_Array (1 .. 4096);
      Left    : Natural := Count;
   begin
      for I in Chunk'Range loop
         Chunk (I) := Stream_Element (Character'Pos ('a'));
      end loop;
      Create (F, Out_File, Path);
      begin
         while Left > 0 loop
            declare
               N : constant Natural := Natural'Min (Left, 4096);
            begin
               Write (F, Chunk (1 .. Stream_Element_Offset (N)));
               Left := Left - N;
            end;
         end loop;
         Close (F);
      exception
         when others =>
            if Is_Open (F) then
               Close (F);
            end if;
            raise;
      end;
   end Write_Bytes;

   procedure Build_Fixture is
   begin
      Cleanup;
      Ada.Directories.Create_Path (Base & "/sub/deep");
      Ada.Directories.Create_Path (Base & "/other");
      Write_Bytes (Base & "/alpha.txt", 4000);
      Write_Bytes (Base & "/beta.bin", 12000);
      Write_Bytes (Base & "/sub/gamma.log", 7000);
      Write_Bytes (Base & "/sub/deep/delta.dat", 2000);
      Write_Bytes (Base & "/other/eps.txt", 1000);
      Write_Bytes (Base & "/.hidden", 500);
   end Build_Fixture;

   function LStat_Size (Path : String) return Long_Long_Integer is
      K      : Du_Posix.Entry_Kind;
      S, B   : Long_Long_Integer;
   begin
      Du_Posix.Lstat (Path, K, S, B);
      return S;
   end LStat_Size;

   function LStat_Disk (Path : String) return Long_Long_Integer is
      K      : Du_Posix.Entry_Kind;
      S, B   : Long_Long_Integer;
   begin
      Du_Posix.Lstat (Path, K, S, B);
      return B * 512;
   end LStat_Disk;

   function Dir_Meta return Long_Long_Integer is
   begin
      return LStat_Size (Base)
        + LStat_Size (Base & "/sub")
        + LStat_Size (Base & "/sub/deep")
        + LStat_Size (Base & "/other");
   end Dir_Meta;

   function Find_Name (T : Du_Tree.Tree; Name : String) return Natural is
   begin
      for I in 1 .. Du_Tree.Count (T) loop
         if To_String (Du_Tree.Get_Node (T, I).Name) = Name then
            return I;
         end if;
      end loop;
      return 0;
   end Find_Name;

   function Path_Vector (A, B : String := "") return
     Du_CLI.String_Vectors.Vector
   is
      V : Du_CLI.String_Vectors.Vector;
   begin
      if A /= "" then
         V.Append (To_Unbounded_String (A));
      end if;
      if B /= "" then
         V.Append (To_Unbounded_String (B));
      end if;
      return V;
   end Path_Vector;

   procedure Delete_Safe is
   begin
      Cleanup;
   exception
      when others => null;
   end Delete_Safe;

   overriding procedure Register_Tests (T : in out Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine
        (T, Test_Apparent_Fixture'Access,
         "Apparent scan totals include directory metadata");
      Register_Routine
        (T, Test_Hidden_And_Filecount'Access,
         "Hidden skip and filecount semantics");
      Register_Routine
        (T, Test_Disk_Mode'Access, "Disk mode uses st_blocks times 512");
      Register_Routine
        (T, Test_Symlinks'Access, "Symlinks are never followed");
      Register_Routine
        (T, Test_Missing_And_Multiple'Access,
         "Missing paths and multiple root paths");
   end Register_Tests;

   overriding function Name (T : Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Test_Scan");
   end Name;

   overriding function Location (T : Test_Case)
     return AUnit.Test_Info.Tested_Location
   is
      pragma Unreferenced (T);
   begin
      return (Tested_File => null, Tested_Line => -1,
              Tested_Column => -1, Tested_Name => null);
   end Location;

   procedure Test_Apparent_Fixture
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Opt : constant Du_Scan.Scan_Options :=
        (Apparent_Size => True, Ignore_Hidden => False,
         Filecount => False);
      Tree   : Du_Tree.Tree;
      Status : Du_Scan.Scan_Status;
      Failed : Unbounded_String;
   begin
      Build_Fixture;
      begin
         Du_Scan.Scan (Path_Vector (Base), Opt, Tree, Status, Failed);
         Assert (Status = Du_Scan.Ok, "scan succeeds");
         Assert (To_String (Failed) = "", "no failed path");
         Assert (To_String (Du_Tree.Get_Node (Tree, Tree.Root_Id).Name)
                   = "tui_du_scan_test",
                 "root name is basename");
         Assert (Du_Tree.Total (Tree) = 26500 + Dir_Meta,
                 "root total = files + dir metadata");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "alpha.txt")).Size
                   = 4000, "alpha 4000");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "beta.bin")).Size
                   = 12000, "beta 12000");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "gamma.log")).Size
                   = 7000, "gamma 7000");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "delta.dat")).Size
                   = 2000, "delta 2000");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "eps.txt")).Size
                   = 1000, "eps 1000");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, ".hidden")).Size
                   = 500, "hidden 500");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "deep")).Size
                   = 2000 + LStat_Size (Base & "/sub/deep"),
                 "deep total includes metadata");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "sub")).Size
                   = 7000 + 2000 + LStat_Size (Base & "/sub")
                     + LStat_Size (Base & "/sub/deep"),
                 "sub total includes metadata");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "other")).Size
                   = 1000 + LStat_Size (Base & "/other"),
                 "other total includes metadata");
         Assert (Find_Name (Tree, "nope") = 0, "no bogus node");
      exception
         when others =>
            Delete_Safe;
            raise;
      end;
      Cleanup;
   end Test_Apparent_Fixture;

   procedure Test_Hidden_And_Filecount
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Tree   : Du_Tree.Tree;
      Status : Du_Scan.Scan_Status;
      Failed : Unbounded_String;
      Full_Total : Long_Long_Integer;
   begin
      Build_Fixture;
      begin
         Full_Total := 26500 + Dir_Meta;
         declare
            Opt : constant Du_Scan.Scan_Options :=
              (Apparent_Size => True, Ignore_Hidden => True,
               Filecount => False);
         begin
            Du_Scan.Scan (Path_Vector (Base), Opt, Tree, Status, Failed);
            Assert (Status = Du_Scan.Ok, "hidden scan ok");
            Assert (Find_Name (Tree, ".hidden") = 0, "hidden skipped");
            Assert (Du_Tree.Total (Tree) = Full_Total - 500,
                    "hidden total excludes hidden bytes");
         end;

         declare
            Opt : constant Du_Scan.Scan_Options :=
              (Apparent_Size => True, Ignore_Hidden => False,
               Filecount => True);
         begin
            Du_Scan.Scan (Path_Vector (Base), Opt, Tree, Status, Failed);
            Assert (Du_Tree.Total (Tree) = 6, "root filecount 6");
            Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "sub")).Size = 2,
                    "sub filecount 2");
            Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "deep")).Size = 1,
                    "deep filecount 1");
            Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "other")).Size = 1,
                    "other filecount 1");
            Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "alpha.txt")).Size
                      = 1, "nested alpha count 1");
            Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, ".hidden")).Size
                      = 1, "nested hidden count 1");
         end;

         declare
            Opt : constant Du_Scan.Scan_Options :=
              (Apparent_Size => True, Ignore_Hidden => True,
               Filecount => True);
         begin
            Du_Scan.Scan (Path_Vector (Base), Opt, Tree, Status, Failed);
            Assert (Du_Tree.Total (Tree) = 5,
                    "ignore-hidden filecount root 5");
         end;

         declare
            Opt : constant Du_Scan.Scan_Options :=
              (Apparent_Size => True, Ignore_Hidden => False,
               Filecount => True);
         begin
            Du_Scan.Scan
              (Path_Vector (Base & "/alpha.txt"), Opt, Tree, Status, Failed);
            Assert (Status = Du_Scan.Ok, "file root ok");
            Assert (Du_Tree.Total (Tree) = 0,
                    "top-level file argument counts 0");
            Du_Scan.Scan
              (Path_Vector (Base & "/alpha.txt", Base & "/sub"),
               Opt, Tree, Status, Failed);
            Assert (Du_Tree.Total (Tree) = 2,
                    "multi root filecount sums sub files only");
            Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "alpha.txt")).Size
                      = 0, "top-level alpha still 0");
            Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "sub")).Size = 2,
                    "sub still 2");
         end;
      exception
         when others =>
            Delete_Safe;
            raise;
      end;
      Cleanup;
   end Test_Hidden_And_Filecount;

   procedure Test_Disk_Mode
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Opt : constant Du_Scan.Scan_Options :=
        (Apparent_Size => False, Ignore_Hidden => False,
         Filecount => False);
      Tree   : Du_Tree.Tree;
      Status : Du_Scan.Scan_Status;
      Failed : Unbounded_String;
      Expected : Long_Long_Integer := 0;
   begin
      Build_Fixture;
      begin
         Expected := LStat_Disk (Base)
           + LStat_Disk (Base & "/alpha.txt")
           + LStat_Disk (Base & "/beta.bin")
           + LStat_Disk (Base & "/.hidden")
           + LStat_Disk (Base & "/sub")
           + LStat_Disk (Base & "/sub/gamma.log")
           + LStat_Disk (Base & "/sub/deep")
           + LStat_Disk (Base & "/sub/deep/delta.dat")
           + LStat_Disk (Base & "/other")
           + LStat_Disk (Base & "/other/eps.txt");
         Du_Scan.Scan (Path_Vector (Base), Opt, Tree, Status, Failed);
         Assert (Status = Du_Scan.Ok, "disk scan ok");
         Assert (Du_Tree.Total (Tree) = Expected,
                 "disk root total equals blocks*512 sum");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "alpha.txt")).Size
                   = LStat_Disk (Base & "/alpha.txt"),
                 "alpha disk size");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "sub")).Size
                   = LStat_Disk (Base & "/sub")
                     + LStat_Disk (Base & "/sub/gamma.log")
                     + LStat_Disk (Base & "/sub/deep")
                     + LStat_Disk (Base & "/sub/deep/delta.dat"),
                 "sub disk total");
         Assert (Du_Tree.Total (Tree) >= 0, "nonnegative disk total");
      exception
         when others =>
            Delete_Safe;
            raise;
      end;
      Cleanup;
   end Test_Disk_Mode;

   procedure Test_Symlinks
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      L : constant String := Base & "/links";
      Tree   : Du_Tree.Tree;
      Status : Du_Scan.Scan_Status;
      Failed : Unbounded_String;
      Opt    : constant Du_Scan.Scan_Options :=
        (Apparent_Size => True, Ignore_Hidden => False,
         Filecount => False);
      Id     : Natural;
   begin
      Build_Fixture;
      begin
         Ada.Directories.Create_Path (L & "/realdir");
         Write_Bytes (L & "/realdir/inside.bin", 5000);
         Write_Bytes (L & "/plain.bin", 3000);
         Make_Link ("realdir", L & "/linkdir");
         Make_Link ("realdir/inside.bin", L & "/linkfile");
         Make_Link ("nowhere", L & "/dangling");

         Du_Scan.Scan (Path_Vector (L), Opt, Tree, Status, Failed);
         Assert (Status = Du_Scan.Ok, "links scan ok");
         Assert (Du_Tree.Total (Tree)
                   = LStat_Size (L) + LStat_Size (L & "/realdir")
                     + 5000 + 3000 + 7 + 18 + 7,
                 "symlink sizes are own lstat lengths");
         Id := Find_Name (Tree, "linkdir");
         Assert (Id /= 0
                   and then Du_Tree.Get_Node (Tree, Id).Kind = Du_Tree.Symlink_Node,
                 "linkdir is a symlink node");
         Assert (Du_Tree.Get_Node (Tree, Id).Size = 7, "linkdir size 7");
         for I in 1 .. Du_Tree.Count (Tree) loop
            Assert (Du_Tree.Get_Node (Tree, I).Parent /= Id,
                    "symlink dir has no children");
         end loop;
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "linkfile")).Size
                   = 18, "linkfile size 18");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "dangling")).Size
                   = 7, "dangling size 7");
         Assert (Find_Name (Tree, "inside.bin") /= 0,
                 "real dir content present");

         Du_Scan.Scan
           (Path_Vector (L & "/linkfile"), Opt, Tree, Status, Failed);
         Assert (Status = Du_Scan.Ok, "root symlink scan ok");
         Assert (Du_Tree.Total (Tree) = 18,
                 "top-level symlink not followed (own size)");
         Assert (Du_Tree.Get_Node (Tree, Tree.Root_Id).Kind
                   = Du_Tree.Symlink_Node, "top-level symlink kind");

         declare
            FOpt : constant Du_Scan.Scan_Options :=
              (Apparent_Size => True, Ignore_Hidden => False,
               Filecount => True);
         begin
            Du_Scan.Scan (Path_Vector (L), FOpt, Tree, Status, Failed);
            Assert (Du_Tree.Total (Tree) = 2,
                    "filecount counts regular files, not symlinks");
            Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "linkfile")).Size
                      = 0, "symlink filecount 0");
         end;
      exception
         when others =>
            Delete_Safe;
            raise;
      end;
      Cleanup;
   end Test_Symlinks;

   procedure Test_Missing_And_Multiple
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Opt : constant Du_Scan.Scan_Options :=
        (Apparent_Size => True, Ignore_Hidden => False,
         Filecount => False);
      Tree   : Du_Tree.Tree;
      Status : Du_Scan.Scan_Status;
      Failed : Unbounded_String;
   begin
      Build_Fixture;
      begin
         Du_Scan.Scan
           (Path_Vector (Base & "/does-not-exist"), Opt, Tree, Status, Failed);
         Assert (Status = Du_Scan.Not_Found, "missing path status");
         Assert (To_String (Failed) = Base & "/does-not-exist",
                 "failed path reported verbatim");

         Du_Scan.Scan
           (Path_Vector (Base & "/alpha.txt", Base & "/sub"),
            Opt, Tree, Status, Failed);
         Assert (Status = Du_Scan.Ok, "multi path ok");
         Assert (To_String
                   (Du_Tree.Get_Node (Tree, Tree.Root_Id).Name) = "(total)",
                 "virtual root named (total)");
         Assert (To_String
                   (Du_Tree.Get_Node (Tree, Tree.Root_Id).Path) = "(total)",
                 "virtual root path (total)");
         declare
            Sub_Size : constant Long_Long_Integer :=
              Du_Tree.Get_Node (Tree, Find_Name (Tree, "sub")).Size;
         begin
            Assert (Du_Tree.Total (Tree) = 4000 + Sub_Size,
                    "virtual total is sum of path roots");
         end;
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "alpha.txt")).Depth
                   = 1, "path root child depth 1");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "sub")).Depth
                   = 1, "dir root child depth 1");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "deep")).Depth
                   = 2, "grandchild depth 2");
         Assert (Du_Tree.Get_Node (Tree, Find_Name (Tree, "delta.dat")).Depth
                   = 3, "deep leaf depth 3");

         Du_Scan.Scan
           (Path_Vector (Base & "/alpha.txt", Base & "/nope"),
            Opt, Tree, Status, Failed);
         Assert (Status = Du_Scan.Not_Found, "second missing fails");
         Assert (To_String (Failed) = Base & "/nope",
                 "second missing path reported");

         Du_Scan.Scan
           (Path_Vector (Base & "/nope", Base & "/alpha.txt"),
            Opt, Tree, Status, Failed);
         Assert (Status = Du_Scan.Not_Found, "first missing fails");
         Assert (To_String (Failed) = Base & "/nope",
                 "first missing path reported");
      exception
         when others =>
            Delete_Safe;
            raise;
      end;
      Cleanup;
   end Test_Missing_And_Multiple;

end Test_Scan;
