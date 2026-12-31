with AUnit.Test_Cases;
with AUnit.Test_Info;

package Test_Tree is
   type Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding procedure Register_Tests (T : in out Test_Case);
   overriding function Name (T : Test_Case) return AUnit.Message_String;
   overriding function Location (T : Test_Case)
     return AUnit.Test_Info.Tested_Location;

   procedure Test_Order_And_Ties
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Depth_And_Min_Size
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Only_Dir_And_File
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Lines_Skip_Reverse
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_And_Filecount
     (T : in out AUnit.Test_Cases.Test_Case'Class);
end Test_Tree;
