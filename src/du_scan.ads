--  Du_Scan: recursive read-only directory walk building a Du_Tree.Tree.
--  Sizes follow dust 1.2.7: apparent mode uses st_size, disk mode uses
--  st_blocks * 512, and a directory's total is its own metadata cost plus
--  all descendants. Symlinks are never followed; hidden entries are skipped
--  entirely with -i; unreadable directories contribute only their own cost.
--  Filecount mode counts nested regular files as one, symlinks and other
--  nodes as zero, and a top-level file argument as zero (dust quirk).

with Ada.Strings.Unbounded;
with Du_CLI;
with Du_Tree;

package Du_Scan is

   type Scan_Options is record
      Apparent_Size : Boolean := False;
      Ignore_Hidden : Boolean := False;
      Filecount     : Boolean := False;
   end record;

   type Scan_Status is (Ok, Not_Found);

   procedure Scan
     (Paths       : Du_CLI.String_Vectors.Vector;
      Opt         : Scan_Options;
      T           : out Du_Tree.Tree;
      Status      : out Scan_Status;
      Failed_Path : out Ada.Strings.Unbounded.Unbounded_String);

end Du_Scan;
