# HM Lens

Follow a type inference step by step. HM Lens prints the inferred type of an expression and the unification trace that explains it.

## Requirements

You need MLton or MLKit to build HM Lens. Install one compiler before you build.

## Build and test

Build with MLton:

```
make build
```

Run the tests:

```
make test
```

Build and test with MLKit:

```
make build-mlkit
make test-mlkit
```

Both compilers build the same source. They produce the same results.

## Usage

Run `hm-lens` from a command line. Pass the expression as an argument:

```
./hm-lens "let val id = fn x => x in id 42 end"
```

Read the expression from a file:

```
./hm-lens --file examples/polymorphism.hm
```

Hide the trace:

```
./hm-lens --no-trace "fn x => x"
```

Read from standard input:

```
echo "show 1" | ./hm-lens
```

Get help:

```
./hm-lens --help
```

## Reading a type trace

HM Lens reads one expression and prints the inferred type. It also prints the unification trace. The trace shows each step of the algorithm. Each step names the source location. You can watch the type grow step by step.

## Features

- Let bindings, functions, conditionals, and records.
- Hindley-Milner type inference.
- Polymorphic records with row variables.
- Algebraic data types: `option` and `list`.
- Pattern matching with `case`.
- A simple `Show` type class.
- Error messages with line and column numbers.

## Sample output

This program binds a polymorphic identity function:

```
let val id = fn x => x
in {a = id 1, b = id true}
end
```

HM Lens prints the inferred type and the trace:

```
type: {a: int, b: bool}
unification trace:
  1. function application: 'a -> 'a ~ int -> 'b at 2:9
  2. function application: 'a -> 'a ~ bool -> 'b at 2:19
```

A type error shows the source location:

```
error: 1:4: Cannot unify int with bool
  if 1 then true else false
     ^
```

This program reads the head of a list:

```
case Cons 1 (Cons 2 Nil) of
  Cons x xs => x
| Nil => 0
```

HM Lens infers the type `int`. It also prints the trace. The trace shows each constructor match.

## The language

The expression language is small and pure. It has no operators.

| Syntax | Meaning |
|---|---|
| `42`, `true`, `"hi"` | Literals |
| `x` | Variable |
| `fn x => e` | Function |
| `f a` | Application |
| `let val x = e in body end` | Binding |
| `if c then a else b` | Conditional |
| `case e of p => a \| p => b` | Pattern matching |
| `NONE`, `SOME e` | Option values |
| `Nil`, `Cons h t` | List values |
| `{x = e, y = f}` | Record |
| `#x r` | Record projection |
| `show e` | Convert a value to a string |

Patterns can match constructors, literals, and variables. `_` matches any value. Constructors in patterns bind their arguments.

## How inference works

The pipeline has three stages. The lexer splits the source into tokens. The parser builds the abstract syntax tree. The inferrer walks the tree and assigns type variables. Unification solves the equations between variables. Generalization turns free variables into polymorphic types.

The architecture is modular. Each stage lives in its own file.

```
src/Span.sml     source positions
src/Token.sml    token types
src/Ast.sml      abstract syntax
src/Lexer.sml    lexer
src/Parser.sml   parser
src/Type.sml     types and unification
src/Infer.sml    type inference
src/Main.sml     command line entry point
tests/Test.sml   deterministic test suite
examples/        sample programs
```

## The type system

Polymorphism. A `let` binding generalizes over free type variables. One identity function serves both numbers and booleans.

Records. Records use row variables. A function on one field accepts any larger record.

Algebraic data types. The `option` and `list` types are built in. Each type has polymorphic constructors. `NONE` has type `'a option`. `SOME` has type `'a -> 'a option`. `Nil` has type `'a list`. `Cons` has type `'a -> 'a list -> 'a list`.

Type classes. The `Show` class marks values that print as text. Only one class ships today.

## Tests

The test suite checks correct programs and type errors. It verifies the expected type and the error location.

Run the suite with one command:

```
make test
```

## Limitations

The language has no arithmetic or comparison operators. There is no recursion. Records unify by field structure, not by name. Only one type class exists. Only `option` and `list` have constructors. Users cannot declare new data types. Higher-rank types are out of scope.

## Roadmap

Done:

- Pattern matching and algebraic data types.

Remaining:

- Recursion and recursive types.
- An interpreter for the language.
- More type classes.
- A module system.

## License

HM Lens is available under the MIT license.
