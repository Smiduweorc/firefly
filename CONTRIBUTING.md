# Contributing

Install with `bun install`. Bun is the package manager and `bun.lock` is the
lockfile. Tests run under both Bun and Node, so check both before opening a
pull request.

`tsc` is TypeScript 7, installed as `typescript7`. The `typescript` package
name points at `@typescript/typescript6` because TypeDoc still loads the
TypeScript 6 JavaScript API, which TypeScript 7 does not have. Remove the
alias once TypeDoc supports TypeScript 7.
