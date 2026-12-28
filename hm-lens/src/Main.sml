structure Main =
struct
  fun join separator values =
    case values of
        [] => ""
      | first :: rest =>
          List.foldl (fn (value, result) => result ^ separator ^ value) first rest

  fun lineAt source targetLine =
    let
      val length = String.size source
      fun loop (index, currentLine, characters) =
        if index >= length
        then String.implode (List.rev characters)
        else
          let
            val character = String.sub (source, index)
          in
            case character of
                #"\n" =>
                  if currentLine = targetLine
                  then String.implode (List.rev characters)
                  else loop (index + 1, currentLine + 1, [])
              | #"\r" => loop (index + 1, currentLine, characters)
              | _ => loop (index + 1, currentLine, character :: characters)
          end
    in
      loop (0, 1, [])
    end

  fun spaces count =
    String.implode (List.tabulate (Int.max (count, 0), fn _ => #" "))

  fun renderError source message span =
    let
      val line = Span.line span
      val column = Span.column span
      val text = lineAt source line
    in
      "error: " ^ Int.toString line ^ ":" ^ Int.toString column ^ ": " ^ message ^
      "\n  " ^ text ^ "\n  " ^ spaces (column - 1) ^ "^\n"
    end

  fun readFile path =
    let
      val input = TextIO.openIn path
      val contents = TextIO.inputAll input
      val _ = TextIO.closeIn input
    in
      contents
    end

  fun printTrace steps =
    let
      fun printStep ({description, reason, span, ...}: Infer.trace_step, number) =
        (print ("  " ^ Int.toString number ^ ". " ^ reason ^ ": " ^ description ^
                " at " ^ Int.toString (Span.line span) ^ ":" ^
                Int.toString (Span.column span) ^ "\n");
         number + 1)
    in
      ignore (List.foldl printStep 1 steps)
    end

  fun run source showTrace =
    (let
       val expression = Parser.parse source
       val result = Infer.infer expression
       val _ = print ("type: " ^ Types.formatQualified (#ty result) ^ "\n")
       val _ =
         if showTrace andalso not (List.null (#trace result))
         then (print "unification trace:\n"; printTrace (#trace result))
         else ()
     in
       OS.Process.success
     end
     handle Lexer.Error {message, span} =>
              (print (renderError source message span); OS.Process.failure)
          | Parser.Error {message, span} =>
              (print (renderError source message span); OS.Process.failure)
          | Infer.Error {message, span} =>
              (print (renderError source message span); OS.Process.failure)
          | IO.Io {name, ...} =>
              (print ("error: cannot read " ^ name ^ "\n"); OS.Process.failure))

  fun help () =
    print ("HM Lens infers Hindley-Milner types for a small functional language.\n" ^
           "Usage: hm-lens [options] [expression]\n" ^
           "Options:\n" ^
           "  --file path    read the expression from a source file\n" ^
           "  --no-trace     print the type without the unification trace\n" ^
           "  --help         show this help\n" ^
           "  --version      show the version\n" ^
           "Read an expression from stdin when no expression is supplied.\n")

  fun main () =
    case CommandLine.arguments () of
        ["--help"] => (help (); OS.Process.success)
      | ["--version"] => (print "HM Lens 0.2.0\n"; OS.Process.success)
      | "--no-trace" :: rest =>
          let
            val source =
              case rest of
                  "--file" :: path :: [] => readFile path
                | [] => TextIO.inputAll TextIO.stdIn
                | _ => join " " rest
          in
            run source false
          end
      | "--file" :: path :: [] => run (readFile path) true
      | args => run (if List.null args then TextIO.inputAll TextIO.stdIn else join " " args) true
end

val _ = OS.Process.exit (Main.main ())