--  Du_Tree: pure node store and display-row selection for tui-du.
--  Nodes are added in scan order and identified by 1-based Id; the root
--  node's Size is the total used for percentages and bar extents.
--  Selection reproduces dust 1.2.7 ordering: post-order depth-first walk
--  over children sorted ascending by (size, name), one virtual root for
--  multiple path arguments, -F flattened files at depth 1, and -n taking
--  the last N non-root rows of that order.

with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

package Du_Tree is

   type Node_Kind is (File_Node, Dir_Node, Symlink_Node, Other_Node);

   type Node is record
      Id     : Natural := 0;
      Parent : Natural := 0;
      Name   : Ada.Strings.Unbounded.Unbounded_String;
      Path   : Ada.Strings.Unbounded.Unbounded_String;
      Kind   : Node_Kind := File_Node;
      Size   : Long_Long_Integer := 0;
      Depth  : Natural := 0;
   end record;

   package Node_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Node);

   type Tree is record
      Nodes         : Node_Vectors.Vector;
      Root_Id       : Natural := 0;
      --  True when Root_Id is the synthetic (total) node created for
      --  multiple path arguments. Dust counts --depth relative to each
      --  path argument then, so filter depth is Node.Depth - 1.
      Multiple_Roots : Boolean := False;
   end record;

   function Add_Node
     (T      : in out Tree;
      Name   : String;
      Path   : String;
      Kind   : Node_Kind;
      Size   : Long_Long_Integer;
      Depth  : Natural;
      Parent : Natural) return Natural;

   function Get_Node (T : Tree; Id : Natural) return Node;

   procedure Set_Size
     (T : in out Tree; Id : Natural; Size : Long_Long_Integer);

   function Count (T : Tree) return Natural;

   function Total (T : Tree) return Long_Long_Integer;

   type Selection_Options is record
      Max_Depth           : Natural := Natural'Last;
      Has_Min_Size        : Boolean := False;
      Min_Size            : Long_Long_Integer := 0;
      Only_Dir            : Boolean := False;
      Only_File           : Boolean := False;
      Skip_Total          : Boolean := False;
      Has_Number_Of_Lines : Boolean := False;
      Number_Of_Lines     : Natural := 0;
      Default_Limit       : Natural := Natural'Last;
      Reverse_Order       : Boolean := False;
      --  Filecount mode breaks -n size ties by reverse post-order display
      --  order (dust quirk); size mode breaks them by reverse pre-order.
      Filecount           : Boolean := False;
   end record;

   type Row is record
      Node_Id : Natural := 0;
      Depth   : Natural := 0;
   end record;

   package Row_Vectors is new Ada.Containers.Vectors
     (Index_Type => Positive, Element_Type => Row);

   function Select_Rows
     (T : Tree; Opt : Selection_Options) return Row_Vectors.Vector;

end Du_Tree;
