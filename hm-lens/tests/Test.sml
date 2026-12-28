structure Test =
struct
  val passed = ref ([]: string list)
  val failed = ref ([]: string list)

  fun recordPass name = passed := name :: !passed

  fun recordFail name detail = failed := (name ^ ": " ^ detail) :: !failed

  fun inferSource source = Infer.infer (Parser.parse source)

  fun expectType name source expected =
    let
      val actual = Types.formatQualified (#ty (inferSource source))
    in
      if actual = expected
      then recordPass name
      else recordFail name ("expected '" ^ expected ^ "', got '" ^ actual ^ "'")
    end
    handle
        Lexer.Error {message, ...} => recordFail name ("lexer error: " ^ message)
      | Parser.Error {message, ...} => recordFail name ("parser error: " ^ message)
      | Infer.Error {message, ...} => recordFail name ("infer error: " ^ message)

  fun describe (line, column, kind, message) =
    kind ^ " at " ^ Int.toString line ^ ":" ^ Int.toString column ^ ": " ^ message

  fun contains whole part =
    let
      val wholeLength = String.size whole
      val partLength = String.size part
      fun startsAt offset =
        offset + partLength <= wholeLength andalso
        String.substring (whole, offset, partLength) = part
      fun loop offset =
        if offset > wholeLength - partLength then false
        else if startsAt offset then true else loop (offset + 1)
    in
      partLength = 0 orelse loop 0
    end

  fun checkError name source messagePart line column kind message span =
    if not (contains message messagePart)
    then recordFail name ("message '" ^ message ^ "' lacks '" ^ messagePart ^ "'")
    else if Span.line span <> line
    then recordFail name ("expected line " ^ Int.toString line ^ ", got " ^ Int.toString (Span.line span))
    else if Span.column span <> column
    then recordFail name ("expected column " ^ Int.toString column ^ ", got " ^ Int.toString (Span.column span))
    else recordPass name

  fun expectError name source messagePart line column =
    (ignore (inferSource source);
     recordFail name "expected an error but inference succeeded")
    handle
        Lexer.Error {message, span} => checkError name source messagePart line column "lexer" message span
      | Parser.Error {message, span} => checkError name source messagePart line column "parser" message span
      | Infer.Error {message, span} => checkError name source messagePart line column "infer" message span

  fun expectTraceReasons name source expected =
    let
      val result = inferSource source
      val reasons =
        List.map (fn {reason, ...}: Infer.trace_step => reason) (#trace result)
    in
      if reasons = expected
      then recordPass name
      else
        recordFail name
          ("expected trace reasons " ^ Types.join ", " expected ^
           ", got " ^ Types.join ", " reasons)
    end

  fun main () =
    let
      val _ =
        List.app (fn (name, source, expected) =>
                    expectType name source expected)
          [
            ("int literal", "42", "int"),
            ("bool literal", "true", "bool"),
            ("string literal", "\"hi\"", "string"),
            ("identity", "fn x => x", "'a -> 'a"),
            ("let identity", "let val id = fn x => x in id end", "'a -> 'a"),
            ("composition",
             "fn f => fn g => fn x => f (g x)",
             "('a -> 'b) -> ('c -> 'a) -> 'c -> 'b"),
            ("if true branch", "if true then 1 else 2", "int"),
            ("if returns identity", "if true then fn x => x else fn x => x", "'a -> 'a"),
            ("let polymorphism",
             "let val id = fn x => x in {a = id 1, b = id true} end",
             "{a: int, b: bool}"),
            ("record literal", "{x = 1, y = true}", "{x: int, y: bool}"),
            ("record projection", "fn r => #x r", "{x: 'a | 'b} -> 'a"),
            ("row polymorphism",
             "let val f = fn r => #x r in f {x = 1, y = 2} end",
             "int"),
            ("projection after update",
             "let val move = fn p => {x = #x p, y = #y p} in move {x = 1, y = 2} end",
             "{x: int, y: int}"),
            ("show builtin", "show", "Show 'a => 'a -> string"),
            ("show on int", "show 1", "string"),
            ("show resolves constraint", "show (if true then 1 else 2)", "string"),
            ("show via let",
             "let val greet = fn x => show x in {a = greet 1, b = greet true} end",
             "{a: string, b: string}"),
            ("show constraint generalizes",
             "let val f = fn x => show x in f end",
             "Show 'a => 'a -> string"),
            ("record function reuse",
             "let val f = fn r => #x r in {a = f {x = 1, y = true}, b = f {x = \"s\"}} end",
             "{a: int, b: string}"),
            ("projection on literal record",
             "#x {x = 1, y = 2}",
             "int"),
            ("record via identity",
             "let val id = fn x => x in id {a = 1} end",
             "{a: int}"),
            ("nested let",
             "let val f = fn x => x in let val g = fn y => y in {a = f 1, b = g true} end end",
             "{a: int, b: bool}"),
            ("string through identity", "fn x => x \"s\"", "(string -> 'a) -> 'a"),
            ("nested records",
             "{outer = {inner = 1}, flat = true}",
             "{flat: bool, outer: {inner: int}}"),
            ("case literal pattern",
             "case 1 of 1 => true | _ => false",
             "bool"),
            ("case binds variable", "case 1 of x => x", "int"),
            ("wildcard pattern", "case true of _ => 1", "int"),
            ("bool pattern", "case true of true => 1 | false => 2", "int"),
            ("string pattern",
             "case \"hi\" of \"hi\" => true | _ => false",
             "bool"),
            ("option constructor type", "fn x => SOME x", "'a -> 'a option"),
            ("option value type",
             "case SOME 1 of SOME x => x | NONE => 0",
             "int"),
            ("option through case",
             "let val pick = fn o => case o of SOME x => x | NONE => 0 in {a = pick (SOME 1), b = pick NONE} end",
             "{a: int, b: int}"),
            ("nil type", "Nil", "'a list"),
            ("cons type", "Cons", "'a -> 'a list -> 'a list"),
            ("list head",
             "case Cons 1 (Cons 2 Nil) of Cons x xs => x | Nil => 0",
             "int"),
            ("list tail",
             "case Cons 1 Nil of Cons x xs => xs | Nil => Nil",
             "int list"),
            ("option list function",
             "fn l => case l of Nil => NONE | Cons x _ => SOME x",
             "'a list -> 'a option"),
            ("nested constructor pattern",
             "case Cons (SOME 1) Nil of Cons (SOME x) _ => x | _ => 0",
             "int"),
            ("case polymorphic result",
             "fn o => case o of SOME x => SOME x | NONE => NONE",
             "'a option -> 'a option"),
            ("list function reuse",
             "let val first = fn l => case l of Cons x _ => x | Nil => 0 in {a = first (Cons 1 Nil), b = first Nil} end",
             "{a: int, b: int}"),
            ("nested case",
             "case SOME 1 of SOME x => (case x of 1 => true | _ => false) | NONE => false",
             "bool"),
            ("case with record branches",
             "case SOME 1 of SOME x => {v = x} | NONE => {v = 0}",
             "{v: int}")
          ]

      val _ =
        List.app (fn (name, source, reasons) =>
                    expectTraceReasons name source reasons)
          [
            ("if condition trace", "if true then 1 else 2", ["if condition", "if branches"]),
            ("branch trace", "if true then 1 else 2", ["if condition", "if branches"]),
            ("application trace", "show 1", ["function application"]),
            ("projection trace", "fn r => #x r", ["record projection #x"]),
            ("case trace",
             "case NONE of SOME x => x | NONE => 0",
             ["case pattern", "case pattern", "case pattern", "case branches"])
          ]

      val _ =
        List.app (fn (name, source, messagePart, line, column) =>
                    expectError name source messagePart line column)
          [
            ("unknown name", "unknown_name", "Unknown name 'unknown_name'", 1, 1),
            ("multiline error location",
             "let val x = 1\nin\n  missing\nend",
             "Unknown name 'missing'", 3, 3),
            ("non-bool if condition", "if 1 then true else false", "Cannot unify int with bool", 1, 4),
            ("branch type mismatch", "if true then 1 else \"s\"", "Cannot unify int with string", 1, 1),
            ("infinite type", "fn x => x x", "Infinite type", 1, 9),
            ("projection on int", "#x 1", "Cannot unify int with", 1, 1),
            ("no show for function", "show (fn x => x)", "No Show instance for", 1, 1),
            ("record field mismatch",
             "let val g = fn r => #y r in g {x = 1} end",
             "left has y and right has x", 1, 29),
            ("duplicate record label", "{x = 1, x = 2}", "Duplicate record label 'x'", 1, 2),
            ("let requires val", "let x in x end", "Expected 'val', found x", 1, 5),
            ("unterminated string", "\"oops", "Unterminated string literal", 1, 6),
            ("unexpected character", "?", "Unexpected character", 1, 1),
            ("case scrutinee mismatch",
             "case 1 of SOME x => x | NONE => 0",
             "Cannot unify int with", 1, 11),
            ("case branch mismatch",
             "case SOME 1 of SOME x => x | NONE => \"s\"",
             "Cannot unify int with string", 1, 1),
            ("unknown constructor",
             "case 1 of Foo x => x",
             "Unknown constructor 'Foo'", 1, 11),
            ("variable pattern applied",
             "case 1 of x y => y",
             "Unknown constructor 'x'", 1, 11),
            ("constructor takes no arguments",
             "case 1 of NONE x => x",
             "takes no more arguments", 1, 11),
            ("option arity mismatch",
             "case (SOME 1) of Nil => 0 | Cons _ _ => 0",
             "Cannot unify int option with", 1, 18)
          ]

      val summary =
        String.concat
          [Int.toString (List.length (!passed)), " passed, ",
           Int.toString (List.length (!failed)), " failed"]
    in
      List.app (fn name => print ("PASS  " ^ name ^ "\n")) (List.rev (!passed));
      List.app (fn detail => print ("FAIL  " ^ detail ^ "\n")) (List.rev (!failed));
      print (summary ^ "\n");
      if List.null (!failed) then OS.Process.success else OS.Process.failure
    end
end

val _ = OS.Process.exit (Test.main ())
