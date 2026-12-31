package body Du_Posix is

   use type Interfaces.C.int;

   procedure Lstat
     (Path   : String;
      Kind   : out Entry_Kind;
      Size   : out Long_Long_Integer;
      Blocks : out Long_Long_Integer)
   is
      C_Path  : Interfaces.C.Strings.chars_ptr :=
        Interfaces.C.Strings.New_String (Path);
      C_Kind  : aliased Interfaces.C.int := 0;
      C_Size  : aliased Long_Long_Integer := 0;
      C_Block : aliased Long_Long_Integer := 0;
      Rc      : Interfaces.C.int;
   begin
      Kind := Missing;
      Size := 0;
      Blocks := 0;
      Rc := C_Lstat
        (C_Path, C_Kind'Access, C_Size'Access, C_Block'Access);
      Interfaces.C.Strings.Free (C_Path);
      if Rc = 0 then
         case C_Kind is
            when 1 => Kind := Regular;
            when 2 => Kind := Directory;
            when 3 => Kind := Symlink;
            when 4 => Kind := Other;
            when others => Kind := Missing;
         end case;
         Size := C_Size;
         Blocks := C_Block;
      end if;
   end Lstat;

   function Is_TTY (Fd : Integer := 1) return Boolean is
   begin
      return C_Isatty (Interfaces.C.int (Fd)) /= 0;
   end Is_TTY;

end Du_Posix;
