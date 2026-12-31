with AUnit.Test_Cases;
with AUnit.Test_Info;

package Test_Scan is
   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test_Case);
   overriding function Name (T : Test_Case) return AUnit.Message_String;
   overriding function Location (T : Test_Case)
     return AUnit.Test_Info.Tested_Location;

   procedure Test_Apparent_Fixture
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Hidden_And_Filecount
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Disk_Mode (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Symlinks (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Missing_And_Multiple
     (T : in out AUnit.Test_Cases.Test_Case'Class);
end Test_Scan;
