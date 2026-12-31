with AUnit.Test_Cases;
with AUnit.Test_Info;

package Test_Render is
   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test_Case);
   overriding function Name (T : Test_Case) return AUnit.Message_String;
   overriding function Location (T : Test_Case)
     return AUnit.Test_Info.Tested_Location;

   procedure Test_Format_And_Formulas
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Layout_And_Connectors
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Full_Paths_And_Narrow
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Color_Emission
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Snapshots (T : in out AUnit.Test_Cases.Test_Case'Class);
end Test_Render;
