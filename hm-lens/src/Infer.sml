structure Infer =
struct
  datatype scheme = Scheme of {ids: int list, body: Types.ty}
  type environment = (string * scheme) list

  type trace_step = {description: string, reason: string, span: Span.span}

  type result = {ty: Types.ty, trace: trace_step list}

  exception Error of {message: string, span: Span.span}

  fun member value values =
    List.exists (fn candidate => candidate = value) values

  fun addUnique value values =
    if member value values then values else value :: values

  fun envFreeIds environment =
    let
      fun schemeIds (Scheme {ids, body}) =
        List.filter (fn id => not (member id ids)) (Types.freeIds body)
    in
      List.foldl (fn ((_, value), ids) =>
                    List.foldl (fn (id, values) => addUnique id values)
                              ids
                              (schemeIds value))
                  [] environment
    end

  fun lookup name environment =
    case List.find (fn (candidate, _) => candidate = name) environment of
        SOME (_, value) => value
      | NONE => raise Fail "environment lookup failed"

  fun instantiate (Scheme {ids, body}) =
    let
      val replacements = ref ([]: (int * Types.ty) list)

      fun findReplacement id =
        case List.find (fn (knownId, _) => knownId = id) (!replacements) of
            SOME (_, value) => SOME value
          | NONE => NONE

      fun replace value =
        case Types.prune value of
            Types.TInt => Types.TInt
          | Types.TBool => Types.TBool
          | Types.TString => Types.TString
          | Types.TFun (argument, result) => Types.TFun (replace argument, replace result)
          | Types.TRecord (fields, tail) =>
              Types.TRecord (List.map (fn (label, fieldType) => (label, replace fieldType)) fields,
                             case tail of NONE => NONE | SOME row => SOME (replace row))
          | Types.TData (name, arguments) =>
              Types.TData (name, List.map replace arguments)
          | Types.TVar cell =>
              (case !cell of
                   Types.Unbound {id, classes} =>
                     if not (member id ids)
                     then Types.TVar cell
                     else
                       (case findReplacement id of
                            SOME replacement => replacement
                          | NONE =>
                              let
                                val replacement = Types.newVarWithClasses (!classes)
                                val _ = replacements := (id, replacement) :: !replacements
                              in
                                replacement
                              end)
                 | Types.Link linked => replace linked)
    in
      replace body
    end

  fun generalize environment typeValue =
    let
      val typeIds = Types.freeIds typeValue
      val environmentIds = envFreeIds environment
      val generalized =
        List.filter (fn id => not (member id environmentIds)) typeIds
    in
      Scheme {ids = generalized, body = typeValue}
    end

  fun builtins () =
    let
      val showArgument = Types.newVarWithClasses [Types.ShowClass]
      val showScheme =
        Scheme {ids = [Types.idOf showArgument],
                body = Types.TFun (showArgument, Types.TString)}

      val noneArgument = Types.newVar ()
      val noneScheme =
        Scheme {ids = [Types.idOf noneArgument],
                body = Types.TData ("option", [noneArgument])}

      val someArgument = Types.newVar ()
      val someScheme =
        Scheme {ids = [Types.idOf someArgument],
                body = Types.TFun (someArgument, Types.TData ("option", [someArgument]))}

      val nilArgument = Types.newVar ()
      val nilScheme =
        Scheme {ids = [Types.idOf nilArgument],
                body = Types.TData ("list", [nilArgument])}

      val consArgument = Types.newVar ()
      val consScheme =
        Scheme {ids = [Types.idOf consArgument],
                body = Types.TFun (consArgument,
                       Types.TFun (Types.TData ("list", [consArgument]),
                                   Types.TData ("list", [consArgument])))}
    in
      [("show", showScheme),
       ("NONE", noneScheme),
       ("SOME", someScheme),
       ("Nil", nilScheme),
       ("Cons", consScheme)]
    end

  fun isConstructor name =
    List.exists (fn candidate => candidate = name) ["NONE", "SOME", "Nil", "Cons"]

  fun infer expression =
    let
      val trace = ref ([]: trace_step list)

      fun unifyAt span left right reason =
        let
          val description = Types.formatPair (left, right)
          val _ =
            (Types.unify (left, right)
             handle Types.Unify message => raise Error {message = message, span = span})
        in
          trace := {description = description, reason = reason, span = span} :: !trace
        end

      fun typePattern environment pattern =
        case pattern of
            Ast.PWild _ => (Types.newVar (), [])
          | Ast.PInt _ => (Types.TInt, [])
          | Ast.PBool _ => (Types.TBool, [])
          | Ast.PString _ => (Types.TString, [])
          | Ast.PIdent {name, args, span} =>
              if isConstructor name
              then typeConstructorPattern environment name args span
              else
                case args of
                    [] =>
                      let
                        val value = Types.newVar ()
                      in
                        (value, [(name, Scheme {ids = [], body = value})])
                      end
                  | _ => raise Error {message = "Unknown constructor '" ^ name ^ "'", span = span}

      and typeConstructorPattern environment name args span =
        let
          val constructorType =
            (instantiate (lookup name environment)
             handle Fail _ =>
                    raise Error {message = "Unknown constructor '" ^ name ^ "'", span = span})

          fun walk current bindings remaining =
            case (Types.prune current, remaining) of
                (Types.TFun (argument, result), argumentPattern :: rest) =>
                  let
                    val (argumentType, argumentBindings) = typePattern environment argumentPattern
                    val _ = unifyAt (Ast.patSpan argumentPattern)
                                    argumentType argument "case pattern"
                  in
                    walk result (bindings @ argumentBindings) rest
                  end
              | (_, []) => (current, bindings)
              | _ => raise Error {message = "Constructor '" ^ name ^ "' takes no more arguments",
                                  span = span}
        in
          walk constructorType [] args
        end

      fun inferExpression environment value =
        case value of
            Ast.IntLit _ => Types.TInt
          | Ast.BoolLit _ => Types.TBool
          | Ast.StringLit _ => Types.TString
          | Ast.Var {name, span} =>
              (instantiate (lookup name environment)
               handle Fail _ => raise Error {message = "Unknown name '" ^ name ^ "'", span = span})
          | Ast.Fn {parameter, body, ...} =>
              let
                val argument = Types.newVar ()
                val bodyType = inferExpression ((parameter, Scheme {ids = [], body = argument}) :: environment) body
              in
                Types.TFun (argument, bodyType)
              end
          | Ast.App {function, argument, span} =>
              let
                val functionType = inferExpression environment function
                val argumentType = inferExpression environment argument
                val resultType = Types.newVar ()
              in
                unifyAt span functionType (Types.TFun (argumentType, resultType)) "function application";
                resultType
              end
          | Ast.Let {name, bound, body, ...} =>
              let
                val boundType = inferExpression environment bound
                val boundScheme = generalize environment boundType
              in
                inferExpression ((name, boundScheme) :: environment) body
              end
          | Ast.If {condition, consequent, alternative, span} =>
              let
                val conditionType = inferExpression environment condition
                val _ = unifyAt (Ast.span condition) conditionType Types.TBool "if condition"
                val consequentType = inferExpression environment consequent
                val alternativeType = inferExpression environment alternative
                val _ = unifyAt span consequentType alternativeType "if branches"
              in
                consequentType
              end
          | Ast.Case {scrutinee, branches, span} =>
              let
                val scrutineeType = inferExpression environment scrutinee

                fun checkBranch (pattern, body) =
                  let
                    val (patternType, bindings) = typePattern environment pattern
                    val _ = unifyAt (Ast.patSpan pattern) scrutineeType patternType "case pattern"
                  in
                    inferExpression (bindings @ environment) body
                  end

                val (firstType, remaining) =
                  case branches of
                      [] => raise Fail "case expression has no branches"
                    | first :: rest => (checkBranch first, rest)
                val _ =
                  List.app (fn branch =>
                    let
                      val bodyType = checkBranch branch
                    in
                      unifyAt span firstType bodyType "case branches"
                    end)
                    remaining
              in
                firstType
              end
          | Ast.Record {fields, ...} =>
              Types.TRecord
                (List.map (fn (label, _, field) =>
                        (label, inferExpression environment field)) fields,
                 NONE)
          | Ast.Project {label, record, span, ...} =>
              let
                val recordType = inferExpression environment record
                val fieldType = Types.newVar ()
                val rowType = Types.newVar ()
                val expected = Types.TRecord ([(label, fieldType)], SOME rowType)
                val _ = unifyAt span recordType expected ("record projection #" ^ label)
              in
                fieldType
              end

      val inferred = inferExpression (builtins ()) expression
    in
      {ty = inferred, trace = List.rev (!trace)}
    end
end