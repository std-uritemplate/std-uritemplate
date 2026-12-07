# Contributing

## Adding a new language

This section explains the steps that are currently used to add a new language implementation:

1. Clone this repository with submodules `git clone --recurse-submodules ...`
2. Create a new folder named after the language
3. Create a `<lang>/init.sh` script that will do the setup and, if applicable, compile and bundle the implementation
4. Create a `<lang>/test.sh` script that should:
    - read `argv[0]` read the content of the referenced file and use it as the first argument (`template`)
    - read `argv[1]` read the content to a Map/Dictionary structure from json and use it as the second argument (`substitutions`)
    - invoke `StdUriTemplate.expand(template, substitutions)` and return the result to std-out(tip: you can use std-err for debugging purposes), in case of exceptions, return the string "false"
5. Test locally the implementation by filtering one example file at the time, a suggested order would be:
    - `./tests/test.sh <lang> spec-examples.json`
    - `./tests/test.sh <lang> spec-examples-by-section.json`
    - `./tests/test.sh <lang> extended-tests.json`
    - `./tests/test.sh <lang> negative-tests.json`
6. There are extended tests to cover edge cases, make sure they pass running:
    - `./tests/test.sh <lang> edge-cases.json`
7. If a test doesn't pass you can easily re-run just the latest invocation by running: `./tests/re-test.sh <lang>`
8. Verify one last time that everything works by running `./tests/test.sh <lang>`
    - optionally compare against the reference implementation on generated inputs: `DIFF_TARGETS=java,<lang> uv run --directory tests/differential pytest -n auto` (see `tests/differential/README.md`)
9. Create a `<lang>/unit.sh` script that runs the implementation's [unit tests](#unit-tests), and run it with `./tests/unit.sh <lang>`
10. Add the language to the GH Action Matrix CI:
    - add the language to the matrix
    - add the setup with appropriate conditionals
    - run it in CI to verify that everything is passing
11. Add the corresponding dependabot configuration in `.github/dependabot.yml`
12. Add the setup to publish the implementation to a package manager or support this discussion with the repo maintainers
13. Add the documentation regarding how to use the library as a dependency

## Unit tests

The shared fixtures in `uritemplate-test` and `uritemplate-test-additional` are the contract for every implementation; add a case there whenever JSON can express it.
Unit tests cover only what the fixtures cannot: native types, inputs that JSON cannot carry, and error types.
Each implementation runs them with its ecosystem's standard test framework, as a development-only dependency, from `<lang>/unit.sh`; CI runs `./tests/unit.sh <lang>` after the shared tests.

## Advanced details

### Speed

The original Java implementation have been benchmarked against alternative implementations [here](https://github.com/std-uritemplate/std-uritemplate/tree/jmh).
Now it has a rough speed comparable with more advanced and mainstream implementation without sacrificing too much on readability and portability.
We do consider this the sweet spot for this project:

- fast enough to be competitive
- readable and maintainable across languages

### Publishing

Publishing should be fully automated and it will be performed anytime the repository is tagged on the `main` branch.
Please contact the repository owners to set up any required secrets or trusted publishers.

Python releases use [PyPI Trusted Publishing](https://docs.pypi.org/trusted-publishers/adding-a-publisher/).
Configure a GitHub Actions trusted publisher for the PyPI project `std-uritemplate` with owner `std-uritemplate`,
repository `std-uritemplate`, and workflow `release.yml`. Leave the environment field blank.

A full release of all of the implementations is performed with:

```bash
./release.sh <version>
```

> Note: only include the version number e.g. 1.0.6, additional tags with the v prefix will be created automatically.

### Map key order

Every implementation expands map keys sorted in Unicode code point order (the order of their UTF-8 bytes), so the result does not depend on the map type: Go and Swift maps have no order, and JSON decoders do not always keep it ([reference](https://github.com/uri-templates/uritemplate-test/pull/58#issuecomment-1640029982)).


### Dart

Make sure to [format the code](https://dart.dev/tools/dart-format) using `dart format .`.

You can also [view errors](https://dart.dev/tools/dart-analyze) using `dart analyze`.