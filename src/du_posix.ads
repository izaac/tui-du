--  Du_Posix: thin fixed-argument bindings to lstat(2) and isatty(3).
--  The C shim hides struct stat differences between macOS and Linux.

with Interfaces.C;
with Interfaces.C.Strings;

package Du_Posix is

   type Entry_Kind is (Missing, Regular, Directory, Symlink, Other);

   --  lstat(2) on Path. Missing covers both a missing path and any stat
   --  error. Size is st_size in bytes; Blocks is st_blocks in 512-byte
   --  units. Never follows a symlink in the final component.
   procedure Lstat
     (Path   : String;
      Kind   : out Entry_Kind;
      Size   : out Long_Long_Integer;
      Blocks : out Long_Long_Integer);

   --  isatty(fd); fd 1 is standard output.
   function Is_TTY (Fd : Integer := 1) return Boolean;

private

   function C_Lstat
     (Path   : Interfaces.C.Strings.chars_ptr;
      Kind   : access Interfaces.C.int;
      Size   : access Long_Long_Integer;
      Blocks : access Long_Long_Integer) return Interfaces.C.int
   with Import, Convention => C, External_Name => "tui_du_lstat";

   function C_Isatty (Fd : Interfaces.C.int) return Interfaces.C.int
   with Import, Convention => C, External_Name => "tui_du_isatty";

end Du_Posix;
