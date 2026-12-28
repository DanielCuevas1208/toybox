structure Parser =
struct
  exception Error of {message: string, span: Span.span}

  type state = {tokens: Token.token list ref}

  fun parse source =
    let
      val state = {tokens = ref (Lexer.lex source)}

      fun peek () =
        case !(#tokens state) of
            token :: _ => token
          | [] => raise Fail "parser token stream is empty"

      fun take () =
        case !(#tokens state) of
            token :: rest => (#tokens state := rest; token)
          | [] => raise Fail "parser token stream is empty"

      fun fail message token =
        raise Error {message = message, span = Token.span token}

      fun takeIdent () =
        case take () of
            Token.TIdent (name, span) => (name, span)
          | token => fail "Expected an identifier" token

      fun expect expected predicate =
        let
          val token = take ()
        in
          if predicate token
          then token
          else fail ("Expected " ^ expected ^ ", found " ^ Token.name token) token
        end

      fun startsPrefix token =
        case token of
            Token.TInt _ => true
          | Token.TString _ => true
          | Token.TIdent _ => true
          | Token.TRUE _ => true
          | Token.FALSE _ => true
          | Token.LPAREN _ => true
          | Token.LBRACE _ => true
          | Token.HASH _ => true
          | Token.CASE _ => true
          | _ => false

      fun hasDuplicate name fields =
        List.exists (fn (seen, _, _) => seen = name) fields

      fun startsPatAtom token =
        case token of
            Token.WILDCARD _ => true
          | Token.TInt _ => true
          | Token.TString _ => true
          | Token.TIdent _ => true
          | Token.TRUE _ => true
          | Token.FALSE _ => true
          | Token.LPAREN _ => true
          | _ => false

      fun parseExpr () =
        case peek () of
            Token.LET _ => parseLet ()
          | Token.IF _ => parseIf ()
          | Token.FN _ => parseFn ()
          | Token.CASE _ => parseCase ()
          | _ => parseApplication ()

      and parseApplication () =
        let
          val first = parsePrefix ()
          fun loop current =
            if startsPrefix (peek ())
            then
              let
                val argument = parsePrefix ()
                val application =
                  Ast.App {function = current,
                           argument = argument,
                           span = Span.combine (Ast.span current, Ast.span argument)}
              in
                loop application
              end
            else current
        in
          loop first
        end

      and parsePrefix () =
        case peek () of
            Token.HASH hashSpan =>
              let
                val _ = take ()
                val (label, labelSpan) = takeIdent ()
                val record = parsePrefix ()
              in
                Ast.Project {label = label,
                             labelSpan = labelSpan,
                             record = record,
                             span = Span.combine (hashSpan, Ast.span record)}
              end
          | _ => parseAtom ()

      and parseAtom () =
        case take () of
            Token.TInt (value, span) => Ast.IntLit {value = value, span = span}
          | Token.TRUE span => Ast.BoolLit {value = true, span = span}
          | Token.FALSE span => Ast.BoolLit {value = false, span = span}
          | Token.TString (value, span) => Ast.StringLit {value = value, span = span}
          | Token.TIdent (name, span) => Ast.Var {name = name, span = span}
          | Token.LPAREN _ =>
              let
                val expression = parseExpr ()
                val _ = expect "')'" (fn token => case token of Token.RPAREN _ => true | _ => false)
              in
                expression
              end
          | Token.LBRACE leftSpan => parseRecord leftSpan
          | token => fail "Expected an expression" token

      and parseFn () =
        let
          val fnToken = take ()
          val (parameter, _) = takeIdent ()
          val _ = expect "'=>'" (fn token => case token of Token.ARROW _ => true | _ => false)
          val body = parseExpr ()
        in
          Ast.Fn {parameter = parameter,
                  body = body,
                  span = Span.combine (Token.span fnToken, Ast.span body)}
        end

      and parseLet () =
        let
          val letToken = take ()
          val _ = expect "'val'" (fn token => case token of Token.VAL _ => true | _ => false)
          val (name, _) = takeIdent ()
          val _ = expect "'='" (fn token => case token of Token.EQUAL _ => true | _ => false)
          val bound = parseExpr ()
          val _ = expect "'in'" (fn token => case token of Token.IN _ => true | _ => false)
          val body = parseExpr ()
          val endToken = expect "'end'" (fn token => case token of Token.END _ => true | _ => false)
        in
          Ast.Let {name = name,
                   bound = bound,
                   body = body,
                   span = Span.combine (Token.span letToken, Token.span endToken)}
        end

      and parseIf () =
        let
          val ifToken = take ()
          val condition = parseExpr ()
          val _ = expect "'then'" (fn token => case token of Token.THEN _ => true | _ => false)
          val consequent = parseExpr ()
          val _ = expect "'else'" (fn token => case token of Token.ELSE _ => true | _ => false)
          val alternative = parseExpr ()
        in
          Ast.If {condition = condition,
                  consequent = consequent,
                  alternative = alternative,
                  span = Span.combine (Token.span ifToken, Ast.span alternative)}
        end

      and parseCase () =
        let
          val caseToken = take ()
          val scrutinee = parseExpr ()
          val _ = expect "'of'" (fn token => case token of Token.OF _ => true | _ => false)

          fun branches () =
            let
              val pattern = parsePat ()
              val _ = expect "'=>'" (fn token => case token of Token.ARROW _ => true | _ => false)
              val body = parseExpr ()
            in
              (pattern, body) ::
              (case peek () of
                   Token.PIPE _ => (take (); branches ())
                 | _ => [])
            end

          val branchList = branches ()
          val finishSpan =
            case List.last branchList of
                (_, body) => Ast.span body
        in
          Ast.Case {scrutinee = scrutinee,
                    branches = branchList,
                    span = Span.combine (Token.span caseToken, finishSpan)}
        end

      and parsePat () =
        let
          val head = parsePatAtom ()
        in
          case head of
              Ast.PIdent {name, span, ...} =>
                if startsPatAtom (peek ())
                then
                  let
                    fun collect (current, lastSpan) =
                      if startsPatAtom (peek ())
                      then
                        let
                          val argument = parsePatAtom ()
                        in
                          collect (argument :: current, Ast.patSpan argument)
                        end
                      else (List.rev current, lastSpan)
                    val (arguments, lastSpan) = collect ([], span)
                  in
                    Ast.PIdent {name = name,
                                args = arguments,
                                span = Span.combine (span, lastSpan)}
                  end
                else head
            | other => other
        end

      and parsePatAtom () =
        case take () of
            Token.WILDCARD span => Ast.PWild {span = span}
          | Token.TInt (value, span) => Ast.PInt {value = value, span = span}
          | Token.TRUE span => Ast.PBool {value = true, span = span}
          | Token.FALSE span => Ast.PBool {value = false, span = span}
          | Token.TString (value, span) => Ast.PString {value = value, span = span}
          | Token.TIdent (name, span) => Ast.PIdent {name = name, args = [], span = span}
          | Token.LPAREN _ =>
              let
                val pattern = parsePat ()
                val _ = expect "')'" (fn token => case token of Token.RPAREN _ => true | _ => false)
              in
                pattern
              end
          | token => fail "Expected a pattern" token

      and parseRecord leftSpan =
        let
          fun fields () =
            case peek () of
                Token.RBRACE rightSpan => (take (); ([], rightSpan))
              | Token.TIdent (label, labelSpan) =>
                  let
                    val _ = take ()
                    val _ = expect "'='" (fn token => case token of Token.EQUAL _ => true | _ => false)
                    val value = parseExpr ()
                    val rest =
                      case peek () of
                          Token.COMMA _ => (take (); fields ())
                        | Token.RBRACE rightSpan => (take (); ([], rightSpan))
                        | token => fail "Expected ',' or '}' after a record field" token
                  in
                    if hasDuplicate label (#1 rest)
                    then raise Error {message = "Duplicate record label '" ^ label ^ "'",
                                      span = labelSpan}
                    else ((label, labelSpan, value) :: #1 rest, #2 rest)
                  end
              | token => fail "Expected a record label or '}'" token
          val (recordFields, rightSpan) = fields ()
        in
          Ast.Record {fields = recordFields,
                      span = Span.combine (leftSpan, rightSpan)}
        end

      val result = parseExpr ()
      val _ = expect "end of input" (fn token => case token of Token.EOF _ => true | _ => false)
    in
      result
    end
end