structure Token =
struct
  datatype token =
      TInt of int * Span.span
    | TString of string * Span.span
    | TIdent of string * Span.span
    | TRUE of Span.span
    | FALSE of Span.span
    | FN of Span.span
    | LET of Span.span
    | VAL of Span.span
    | IN of Span.span
    | END of Span.span
    | IF of Span.span
    | THEN of Span.span
    | ELSE of Span.span
    | LPAREN of Span.span
    | RPAREN of Span.span
    | LBRACE of Span.span
    | RBRACE of Span.span
    | COMMA of Span.span
    | EQUAL of Span.span
    | ARROW of Span.span
    | HASH of Span.span
    | CASE of Span.span
    | OF of Span.span
    | PIPE of Span.span
    | WILDCARD of Span.span
    | EOF of Span.span

  fun span token =
    case token of
        TInt (_, value) => value
      | TString (_, value) => value
      | TIdent (_, value) => value
      | TRUE value => value
      | FALSE value => value
      | FN value => value
      | LET value => value
      | VAL value => value
      | IN value => value
      | END value => value
      | IF value => value
      | THEN value => value
      | ELSE value => value
      | LPAREN value => value
      | RPAREN value => value
      | LBRACE value => value
      | RBRACE value => value
      | COMMA value => value
      | EQUAL value => value
      | ARROW value => value
      | HASH value => value
      | CASE value => value
      | OF value => value
      | PIPE value => value
      | WILDCARD value => value
      | EOF value => value

  fun name token =
    case token of
        TInt (value, _) => Int.toString value
      | TString (_, _) => "string literal"
      | TIdent (value, _) => value
      | TRUE _ => "true"
      | FALSE _ => "false"
      | FN _ => "fn"
      | LET _ => "let"
      | VAL _ => "val"
      | IN _ => "in"
      | END _ => "end"
      | IF _ => "if"
      | THEN _ => "then"
      | ELSE _ => "else"
      | LPAREN _ => "'('"
      | RPAREN _ => "')'"
      | LBRACE _ => "'{'"
      | RBRACE _ => "'}'"
      | COMMA _ => "','"
      | EQUAL _ => "'='"
      | ARROW _ => "'=>'"
      | HASH _ => "'#'"
      | CASE _ => "case"
      | OF _ => "of"
      | PIPE _ => "'|'"
      | WILDCARD _ => "'_'"
      | EOF _ => "end of input"
end