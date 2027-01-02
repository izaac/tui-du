--  Du_CLI: pure command-line parser and help/version text for tui-du.
--  No IO; it depends only on the standard library, Du_Calc and the generated
--  configuration package, so it can be tested headless. Arguments are
--  processed strictly left to right: the first -h/--help or -V/--version wins
--  over later arguments, and the first bad argument stops the scan with
--  Bad_Args. Positional paths collect in order into Paths; an empty vector
--  means the caller uses ".".

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Du_Calc;
with Tui_Du_Config;

package Du_CLI is

   use type Ada.Strings.Unbounded.Unbounded_String;

   type Action is (Run, Show_Help, Show_Version, Bad_Args);

   subtype Action_Kind is Action;

   subtype Output_Format is Du_Calc.Format_Kind;

   package String_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Ada.Strings.Unbounded.Unbounded_String);

   type Parse_Result is record
      Action              : Action_Kind := Run;
      Message             : Ada.Strings.Unbounded.Unbounded_String;
      Paths               : String_Vectors.Vector;
      Depth               : Natural := 0;
      Has_Depth           : Boolean := False;
      Number_Of_Lines     : Natural := 0;
      Has_Number_Of_Lines : Boolean := False;
      Full_Paths          : Boolean := False;
      Apparent_Size       : Boolean := False;
      No_Colors           : Boolean := False;
      Force_Colors        : Boolean := False;
      No_Percent_Bars     : Boolean := False;
      Bars_On_Right       : Boolean := False;
      Min_Size            : Long_Long_Integer := 0;
      Has_Min_Size        : Boolean := False;
      Skip_Total          : Boolean := False;
      Ignore_Hidden       : Boolean := False;
      Only_Dir            : Boolean := False;
      Only_File           : Boolean := False;
      Filecount           : Boolean := False;
      Format              : Output_Format := Du_Calc.Auto;
      Terminal_Width      : Positive := 80;
      Has_Terminal_Width  : Boolean := False;
      Reverse_Order             : Boolean := False;
      Screen_Reader       : Boolean := False;
      Dim                 : Boolean := False;
      Threads             : Positive := 1;
      No_Progress         : Boolean := False;
      Stack_Size          : Natural := 0;
   end record;

   type String_List is
     array (Positive range <>) of Ada.Strings.Unbounded.Unbounded_String;

   --  Release version comes from the generated Alire config package.
   Version : constant String := Tui_Du_Config.Crate_Version;

   function Parse (Args : String_List) return Parse_Result with
     Post =>
       (if Parse'Result.Action = Bad_Args then
          Parse'Result.Message /= ""
          and then Parse'Result.Paths.Is_Empty
        elsif Parse'Result.Action = Run then
          Parse'Result.Message = "");

   function Version_Text return String with
     Post => Version_Text'Result = "tui-du " & Version;

   function Help_Text return String with
     Post => Help_Text'Result /= "";

end Du_CLI;
