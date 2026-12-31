with AUnit.Test_Cases;
with Test_Calc;
with Test_Cli;
with Test_Render;
with Test_Scan;
with Test_Tree;

package body Test_Suite is
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite :=
        new AUnit.Test_Suites.Test_Suite;
      Calc_Case   : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Calc.Test_Case;
      Cli_Case    : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Cli.Test_Case;
      Scan_Case   : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Scan.Test_Case;
      Tree_Case   : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Tree.Test_Case;
      Render_Case : constant AUnit.Test_Cases.Test_Case_Access :=
        new Test_Render.Test_Case;
   begin
      Ret.Add_Test (Calc_Case);
      Ret.Add_Test (Cli_Case);
      Ret.Add_Test (Scan_Case);
      Ret.Add_Test (Tree_Case);
      Ret.Add_Test (Render_Case);
      return Ret;
   end Suite;
end Test_Suite;
