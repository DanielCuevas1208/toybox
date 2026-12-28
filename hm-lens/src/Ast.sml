structure Ast =
struct
  datatype expr =
      IntLit of {value: int, span: Span.span}
    | BoolLit of {value: bool, span: Span.span}
    | StringLit of {value: string, span: Span.span}
    | Var of {name: string, span: Span.span}
    | Fn of {parameter: string, body: expr, span: Span.span}
    | App of {function: expr, argument: expr, span: Span.span}
    | Let of {name: string, bound: expr, body: expr, span: Span.span}
    | If of {condition: expr, consequent: expr, alternative: expr, span: Span.span}
    | Record of {fields: (string * Span.span * expr) list, span: Span.span}
    | Project of {label: string, labelSpan: Span.span, record: expr, span: Span.span}
    | Case of {scrutinee: expr, branches: (pat * expr) list, span: Span.span}

  and pat =
      PWild of {span: Span.span}
    | PInt of {value: int, span: Span.span}
    | PBool of {value: bool, span: Span.span}
    | PString of {value: string, span: Span.span}
    | PIdent of {name: string, args: pat list, span: Span.span}

  fun span expression =
    case expression of
        IntLit {span, ...} => span
      | BoolLit {span, ...} => span
      | StringLit {span, ...} => span
      | Var {span, ...} => span
      | Fn {span, ...} => span
      | App {span, ...} => span
      | Let {span, ...} => span
      | If {span, ...} => span
      | Record {span, ...} => span
      | Project {span, ...} => span
      | Case {span, ...} => span

  fun patSpan pattern =
    case pattern of
        PWild {span, ...} => span
      | PInt {span, ...} => span
      | PBool {span, ...} => span
      | PString {span, ...} => span
      | PIdent {span, ...} => span
end