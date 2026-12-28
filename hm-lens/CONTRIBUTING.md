# Contributing

Thank you for your interest in HM Lens.

## Scope

HM Lens is a teaching tool. It shows how type inference works. Keep the project small. Add one capability at a time. Do not expand the scope of the tool.

## Setup

Install MLton or MLKit. See the README for build commands.

## Conventions

Write Standard ML in the existing style. Match the surrounding code. Add a deterministic test for every change. Keep public documentation in ASD-STE100 style.

## Testing

Run the MLton suite:

```
make test
```

Run the MLKit suite:

```
make test-mlkit
```

Both suites must pass before you open a pull request.

## Roadmap

See the README. Pick the next item from the roadmap. Update the roadmap when you finish an item.
