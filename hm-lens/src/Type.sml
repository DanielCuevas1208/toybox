structure Types =
struct
  datatype type_class = ShowClass

  datatype ty =
      TInt
    | TBool
    | TString
    | TFun of ty * ty
    | TRecord of (string * ty) list * ty option
    | TData of string * ty list
    | TVar of tvar ref
  and tvar =
      Unbound of {id: int, classes: type_class list ref}
    | Link of ty

  exception Unify of string

  val nextId = ref 0

  fun newVarWithClasses classes =
    let
      val id = !nextId
      val _ = nextId := id + 1
    in
      TVar (ref (Unbound {id = id, classes = ref classes}))
    end

  fun newVar () = newVarWithClasses []

  fun prune (TVar cell) =
        (case !cell of
             Unbound _ => TVar cell
           | Link linked =>
               let
                 val result = prune linked
                 val _ = cell := Link result
               in
                 result
               end)
    | prune typeValue = typeValue

  fun idOf typeValue =
    case prune typeValue of
        TVar cell =>
          (case !cell of
               Unbound {id, ...} => id
             | Link _ => raise Fail "linked variable was not pruned")
      | _ => raise Fail "type is not a variable"

  fun classesOf typeValue =
    case prune typeValue of
        TVar cell =>
          (case !cell of
               Unbound {classes, ...} => !classes
             | Link _ => [])
      | _ => []

  fun member value values =
    List.exists (fn candidate => candidate = value) values

  fun addUnique value values =
    if member value values then values else value :: values

  fun union (left, right) =
    List.foldl (fn (value, values) => addUnique value values) left right

  fun freeIds typeValue =
    let
      fun visit value ids =
        case prune value of
            TInt => ids
          | TBool => ids
          | TString => ids
          | TFun (argument, result) => visit result (visit argument ids)
          | TRecord (fields, tail) =>
              let
                val fieldIds =
                  List.foldl (fn ((_, fieldType), values) => visit fieldType values) ids fields
              in
                case tail of
                    NONE => fieldIds
                  | SOME row => visit row fieldIds
              end
          | TData (_, arguments) =>
              List.foldl (fn (argument, values) => visit argument values) ids arguments
          | TVar cell =>
              (case !cell of
                   Unbound {id, ...} => addUnique id ids
                 | Link linked => visit linked ids)
    in
      visit typeValue []
    end

  fun insertField (field as (label, _), []) = [field]
    | insertField (field as (label, _), current as (head as (headLabel, _)) :: rest) =
        if String.<= (label, headLabel)
        then field :: current
        else head :: insertField (field, rest)

  fun sortFields fields =
    List.foldl (fn (field, sorted) => insertField (field, sorted)) [] fields

  fun join separator values =
    case values of
        [] => ""
      | first :: rest =>
          List.foldl (fn (value, result) => result ^ separator ^ value) first rest

  fun variableName state id =
    case List.find (fn (knownId, _) => knownId = id) (!state) of
        SOME (_, name) => name
      | NONE =>
          let
            val index = List.length (!state)
            val name =
              if index < 26
              then "'" ^ String.str (Char.chr (Char.ord #"a" + index))
              else "'a" ^ Int.toString index
            val _ = state := (id, name) :: !state
          in
            name
          end

  fun renderBody names value =
    case prune value of
        TInt => "int"
      | TBool => "bool"
      | TString => "string"
      | TVar cell =>
          (case !cell of
               Unbound {id, ...} => variableName names id
             | Link linked => renderBody names linked)
      | TFun (argument, result) =>
          (case prune argument of
               TFun _ => "(" ^ renderBody names argument ^ ")"
             | _ => renderBody names argument) ^ " -> " ^ renderBody names result
      | TRecord (fields, tail) =>
          let
            val renderedFields =
              List.map (fn (label, fieldType) => label ^ ": " ^ renderBody names fieldType)
                  (sortFields fields)
          in
            case tail of
                NONE => "{" ^ join ", " renderedFields ^ "}"
              | SOME row => "{" ^ join ", " renderedFields ^ " | " ^ renderBody names row ^ "}"
          end
      | TData (name, []) => name
      | TData (name, [argument]) => renderBody names argument ^ " " ^ name
      | TData (name, arguments) =>
          "(" ^ join ", " (List.map (fn argument => renderBody names argument) arguments) ^
          ") " ^ name

  fun format typeValue = renderBody (ref ([]: (int * string) list)) typeValue

  fun collectConstraints typeValue =
    let
      fun addClass (id, class, constraints) =
        if List.exists (fn (knownId, knownClass) => knownId = id andalso knownClass = class) constraints
        then constraints
        else (id, class) :: constraints

      fun visit value constraints =
        case prune value of
            TInt => constraints
          | TBool => constraints
          | TString => constraints
          | TFun (argument, result) => visit result (visit argument constraints)
          | TRecord (fields, tail) =>
              let
                val fieldConstraints =
                  List.foldl (fn ((_, fieldType), values) => visit fieldType values)
                                constraints fields
              in
                case tail of
                    NONE => fieldConstraints
                  | SOME row => visit row fieldConstraints
              end
          | TData (_, arguments) =>
              List.foldl (fn (argument, values) => visit argument values) constraints arguments
          | TVar cell =>
              (case !cell of
                   Unbound {id, classes} =>
                     List.foldl (fn (class, values) => addClass (id, class, values))
                                constraints (!classes)
                 | Link linked => visit linked constraints)
    in
      visit typeValue []
    end

  fun formatQualified typeValue =
    let
      val names = ref ([]: (int * string) list)
      val renderedBody = renderBody names typeValue
      val renderedConstraints =
        List.map (fn (id, ShowClass) => "Show " ^ variableName names id)
            (List.rev (collectConstraints typeValue))
    in
      case renderedConstraints of
          [] => renderedBody
        | _ => join ", " renderedConstraints ^ " => " ^ renderedBody
    end

  fun formatPair (left, right) =
    let
      val names = ref ([]: (int * string) list)
    in
      renderBody names left ^ " ~ " ^ renderBody names right
    end

  fun occurs variable value =
    case prune value of
        TInt => false
      | TBool => false
      | TString => false
      | TFun (argument, result) => occurs variable argument orelse occurs variable result
      | TRecord (fields, tail) =>
          List.exists (fn (_, fieldType) => occurs variable fieldType) fields
          orelse (case tail of NONE => false | SOME row => occurs variable row)
      | TData (_, arguments) =>
          List.exists (fn argument => occurs variable argument) arguments
      | TVar cell =>
          (case !cell of
               Unbound _ => cell = variable
             | Link linked => occurs variable linked)

  fun addClass (classes, class) =
    if member class (!classes) then () else classes := class :: !classes

  fun ensureClass (ShowClass, value) =
    case prune value of
        TInt => ()
      | TBool => ()
      | TString => ()
      | TVar cell =>
          (case !cell of
               Unbound {classes, ...} => addClass (classes, ShowClass)
             | Link linked => ensureClass (ShowClass, linked))
      | other => raise Unify ("No Show instance for " ^ format other)

  fun mergeClasses (left, right) =
    List.app (fn class => if member class (!right) then () else right := class :: !right) (!left)

  fun removeField label fields =
    let
      fun loop (remaining, kept) =
        case remaining of
            [] => NONE
          | (candidate, value) :: rest =>
              if candidate = label
              then SOME (value, List.rev kept @ rest)
              else loop (rest, (candidate, value) :: kept)
    in
      loop (fields, [])
    end

  fun recordMismatch leftOnly rightOnly =
    let
      fun labels fields = List.map (fn (label, _) => label) fields
      val leftLabels = labels leftOnly
      val rightLabels = labels rightOnly
      val leftText = join ", " leftLabels
      val rightText = join ", " rightLabels
    in
      if not (List.null leftLabels) andalso not (List.null rightLabels)
      then "Record fields do not match; left has " ^ leftText ^ " and right has " ^ rightText
      else if not (List.null leftLabels)
      then "Record is missing field(s): " ^ leftText
      else "Record has unexpected field(s): " ^ rightText
    end

  fun unify (left, right) = unifyPruned (prune left, prune right)

  and unifyPruned (first, second) =
    case (first, second) of
        (TInt, TInt) => ()
      | (TBool, TBool) => ()
      | (TString, TString) => ()
      | (TFun (leftArgument, leftResult), TFun (rightArgument, rightResult)) =>
          (unify (leftArgument, rightArgument); unify (leftResult, rightResult))
      | (TRecord (leftFields, leftTail), TRecord (rightFields, rightTail)) =>
          records (leftFields, leftTail, rightFields, rightTail)
      | (TData (leftName, leftArguments), TData (rightName, rightArguments)) =>
          if leftName <> rightName
          then raise Unify
                 ("Cannot unify " ^ format first ^ " with " ^ format second)
          else if List.length leftArguments <> List.length rightArguments
          then raise Unify
                 ("Type constructor " ^ leftName ^ " expects " ^
                  Int.toString (List.length leftArguments) ^ " argument(s)")
          else
            (ListPair.appEq (fn (leftArgument, rightArgument) =>
                               unify (leftArgument, rightArgument))
                            (leftArguments, rightArguments);
             ())
      | (TVar leftCell, TVar rightCell) =>
          if leftCell = rightCell
          then ()
          else
            (case (!leftCell, !rightCell) of
                 (Unbound {classes = leftClasses, ...},
                  Unbound {classes = rightClasses, ...}) =>
                   (mergeClasses (leftClasses, rightClasses); leftCell := Link (TVar rightCell))
               | _ => unifyPruned (first, second))
      | (TVar cell, other) =>
          (case !cell of
               Unbound {id, classes} =>
                 if occurs cell other
                 then raise Unify ("Infinite type for " ^ variableName (ref [(id, "'a")]) id)
                 else (List.app (fn class => ensureClass (class, other)) (!classes);
                       cell := Link other)
             | Link linked => unify (linked, other))
      | (other, TVar cell) => unify (TVar cell, other)
      | _ => raise Unify ("Cannot unify " ^ format first ^ " with " ^ format second)

  and absorb (tail, fields, remainder) =
    case tail of
        SOME row => unify (row, TRecord (fields, remainder))
      | NONE => if List.null fields then () else raise Unify (recordMismatch fields [])

  and records (leftFields, leftTail, rightFields, rightTail) =
    let
      fun match [] remaining = ([], remaining)
        | match ((label, fieldType) :: rest) remaining =
            (case removeField label remaining of
                 NONE =>
                   let
                     val (leftOnly, rightOnly) = match rest remaining
                   in
                     ((label, fieldType) :: leftOnly, rightOnly)
                   end
               | SOME (otherType, newRemaining) =>
                   (unify (fieldType, otherType); match rest newRemaining))
      val (leftOnly, rightOnly) = match leftFields rightFields
    in
      case (leftOnly, rightOnly, leftTail, rightTail) of
          ([], [], NONE, NONE) => ()
        | ([], [], SOME leftRow, NONE) => unify (leftRow, TRecord ([], NONE))
        | ([], [], NONE, SOME rightRow) => unify (rightRow, TRecord ([], NONE))
        | ([], [], SOME leftRow, SOME rightRow) => unify (leftRow, rightRow)
        | (_, [], leftRow, SOME rightRow) => absorb (SOME rightRow, leftOnly, leftRow)
        | ([], _, SOME leftRow, rightRow) => absorb (SOME leftRow, rightOnly, rightRow)
        | (_, _, SOME leftRow, SOME rightRow) =>
            let
              val sharedRow = newVar ()
              val _ = unify (leftRow, TRecord (rightOnly, SOME sharedRow))
              val _ = unify (rightRow, TRecord (leftOnly, SOME sharedRow))
            in
              ()
            end
        | _ => raise Unify (recordMismatch leftOnly rightOnly)
    end
end