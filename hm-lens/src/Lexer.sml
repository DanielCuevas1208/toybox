structure Lexer =
struct
  exception Error of {message: string, span: Span.span}

  fun lex source =
    let
      val length = String.size source

      fun at index = String.sub (source, index)
      fun has index = index < length

      fun advance ({offset, line, column}: Span.position, character) =
        if character = #"\n"
        then {offset = offset + 1, line = line + 1, column = 1}
        else {offset = offset + 1, line = line, column = column + 1}

      fun advanceTwo (position, first, second) =
        advance (advance (position, first), second)

      fun isNameStart character =
        Char.isAlpha character orelse character = #"_"

      fun isNamePart character =
        isNameStart character orelse Char.isDigit character

      fun keyword (word, span) =
        case word of
            "fn" => Token.FN span
          | "let" => Token.LET span
          | "val" => Token.VAL span
          | "in" => Token.IN span
          | "end" => Token.END span
          | "if" => Token.IF span
          | "then" => Token.THEN span
          | "else" => Token.ELSE span
          | "case" => Token.CASE span
          | "of" => Token.OF span
          | "true" => Token.TRUE span
          | "false" => Token.FALSE span
          | "_" => Token.WILDCARD span
          | _ => Token.TIdent (word, span)

      fun readName (index, position) =
        let
          fun loop (current, currentPosition, characters) =
            if has current andalso isNamePart (at current)
            then loop (current + 1,
                       advance (currentPosition, at current),
                       at current :: characters)
            else (String.implode (List.rev characters), current, currentPosition)
        in
          loop (index, position, [])
        end

      fun readNumber (index, position) =
        let
          fun loop (current, currentPosition, characters) =
            if has current andalso Char.isDigit (at current)
            then loop (current + 1,
                       advance (currentPosition, at current),
                       at current :: characters)
            else (String.implode (List.rev characters), current, currentPosition)
        in
          loop (index, position, [])
        end

      fun readString (index, position) =
        let
          fun loop (current, currentPosition, characters) =
            if not (has current)
            then raise Error {message = "Unterminated string literal", span = Span.point currentPosition}
            else
              let
                val character = at current
              in
                if character = #"\""
                then (String.implode (List.rev characters),
                      current + 1,
                      advance (currentPosition, character))
                else if character = #"\\"
                then
                  if not (has (current + 1))
                  then raise Error {message = "Unterminated string escape", span = Span.point currentPosition}
                  else
                    let
                      val escaped = at (current + 1)
                      val value =
                        case escaped of
                            #"n" => #"\n"
                          | #"t" => #"\t"
                          | #"r" => #"\r"
                          | #"\\" => #"\\"
                          | #"\"" => #"\""
                          | _ => raise Error {message = "Unknown string escape", span = Span.point currentPosition}
                    in
                      loop (current + 2,
                            advanceTwo (currentPosition, character, escaped),
                            value :: characters)
                    end
                else if character = #"\n"
                then raise Error {message = "String literals cannot span lines", span = Span.point currentPosition}
                else loop (current + 1,
                           advance (currentPosition, character),
                           character :: characters)
              end
        in
          loop (index, position, [])
        end

      fun skipComment (index, position, depth) =
        if not (has index)
        then raise Error {message = "Unterminated comment", span = Span.point position}
        else
          let
            val character = at index
            val next = if has (index + 1) then SOME (at (index + 1)) else NONE
          in
            case next of
                SOME #"*" =>
                  if character = #"("
                  then skipComment (index + 2,
                                    advanceTwo (position, character, #"*"),
                                    depth + 1)
                  else skipComment (index + 1, advance (position, character), depth)
              | SOME #")" =>
                  if character = #"*"
                  then if depth = 1
                       then (index + 2, advanceTwo (position, character, #")"))
                       else skipComment (index + 2,
                                         advanceTwo (position, character, #")"),
                                         depth - 1)
                  else skipComment (index + 1, advance (position, character), depth)
              | _ => skipComment (index + 1, advance (position, character), depth)
          end

      fun loop (index, position, tokens) =
        if not (has index)
        then List.rev (Token.EOF (Span.point position) :: tokens)
        else
          let
            val character = at index
            val next = if has (index + 1) then SOME (at (index + 1)) else NONE
          in
            if Char.isSpace character
            then loop (index + 1, advance (position, character), tokens)
            else if character = #"(" andalso next = SOME #"*"
            then
              let
                val (nextIndex, nextPosition) =
                  skipComment (index + 2, advanceTwo (position, character, #"*"), 1)
              in
                loop (nextIndex, nextPosition, tokens)
              end
            else if isNameStart character
            then
              let
                val (word, nextIndex, nextPosition) = readName (index, position)
                val span = Span.make (position, nextPosition)
              in
                loop (nextIndex, nextPosition, keyword (word, span) :: tokens)
              end
            else if Char.isDigit character
            then
              let
                val (digits, nextIndex, nextPosition) = readNumber (index, position)
                val number =
                  case Int.fromString digits of
                      SOME value => value
                    | NONE => raise Error {message = "Invalid integer literal", span = Span.make (position, nextPosition)}
              in
                loop (nextIndex, nextPosition,
                      Token.TInt (number, Span.make (position, nextPosition)) :: tokens)
              end
            else if character = #"\""
            then
              let
                val (value, nextIndex, nextPosition) =
                  readString (index + 1, advance (position, character))
              in
                loop (nextIndex, nextPosition,
                      Token.TString (value, Span.make (position, nextPosition)) :: tokens)
              end
            else
              let
                val finish = advance (position, character)
                val span = Span.make (position, finish)
              in
                case (character, next) of
                    (#"=", SOME #">") =>
                      let
                        val arrowFinish = advanceTwo (position, character, #">")
                      in
                        loop (index + 2, arrowFinish,
                              Token.ARROW (Span.make (position, arrowFinish)) :: tokens)
                      end
                  | (#"(", _) => loop (index + 1, finish, Token.LPAREN span :: tokens)
                  | (#")", _) => loop (index + 1, finish, Token.RPAREN span :: tokens)
                  | (#"{", _) => loop (index + 1, finish, Token.LBRACE span :: tokens)
                  | (#"}", _) => loop (index + 1, finish, Token.RBRACE span :: tokens)
                  | (#",", _) => loop (index + 1, finish, Token.COMMA span :: tokens)
                  | (#"=", _) => loop (index + 1, finish, Token.EQUAL span :: tokens)
                  | (#"#", _) => loop (index + 1, finish, Token.HASH span :: tokens)
                  | (#"|", _) => loop (index + 1, finish, Token.PIPE span :: tokens)
                  | _ => raise Error {message = "Unexpected character", span = span}
              end
          end
    in
      loop (0, Span.origin, [])
    end
end