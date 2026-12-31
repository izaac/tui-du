with AUnit.Test_Cases;
with AUnit.Test_Info;

package Test_Cli is
   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test_Case);
   overriding function Name (T : Test_Case) return AUnit.Message_String;
   overriding function Location (T : Test_Case)
     return AUnit.Test_Info.Tested_Location;

   procedure Test_Defaults (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Boolean_Flags
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Short_Boolean_Groups
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Value_Forms (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Output_Formats
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Min_Size_Forms
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Paths_And_Double_Dash
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Bad_Arguments
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Help_Version_Precedence
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Text_Content
     (T : in out AUnit.Test_Cases.Test_Case'Class);
end Test_Cli;
