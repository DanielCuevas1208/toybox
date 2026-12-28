structure Span =
struct
  type position = {offset: int, line: int, column: int}
  type span = {start: position, finish: position}

  val origin = {offset = 0, line = 1, column = 1}

  fun point position = {start = position, finish = position}

  fun make (start, finish) = {start = start, finish = finish}

  fun startOffset ({start = {offset, ...}, ...}: span) = offset
  fun finishOffset ({finish = {offset, ...}, ...}: span) = offset
  fun line ({start = {line, ...}, ...}: span) = line
  fun column ({start = {column, ...}, ...}: span) = column

  fun combine ({start, ...}: span, {finish, ...}: span) =
    {start = start, finish = finish}
end
