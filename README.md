# rattle-args

A small command-line argument parser library for Rattle (crate `rattle_args`).

It is written in Rattle's Rust dialect (`#![dialect(Rust)]`), so Rattle proves its memory safety
but there are no functional contracts or proofs.

## Features

- Flags and value-taking options, with short (`-n`) and/or long (`--name`) names
- Positional arguments, required or optional, with a final repeatable positional
- `--name value`, `--name=value`, `-n value`, `-nVALUE`, `-n=VALUE`, and grouped short flags (`-abc`)
- `--` to end option parsing; `-` and negative numbers work as positional values
- Defaults (`Arg::default`), required options/positionals, repeatable options/positionals (`Arg::multiple`)
- Repeated non-multiple options: the last value wins; `Matches::count` still counts all occurrences
- Typed value parsing with `Matches::value_as::<T>()`
- Generated `--help`/`-h` and `--version`/`-V` text
- Minimal subcommands (`Command::subcommand`)

Intentionally left out to keep it small: shell completions, config files, environment-variable
fallback, coloured output, help text wrapping, argument groups/conflicts, aliases, value-choice
validation, and global options after a subcommand.

## Example

```rattle
#![dialect(Rust)]

use rattle_args::{Arg, Command};

fn main() {
    let command = Command::new("greet")
        .about("Print a friendly greeting.")
        .version("0.1.0")
        .arg(Arg::flag("verbose").short('v').help("Show parsed details"))
        .arg(
            Arg::option("name")
                .short('n')
                .value_name("NAME")
                .default("world")
                .help("Who to greet"),
        )
        .arg(
            Arg::option("repeat")
                .short('r')
                .value_name("COUNT")
                .default("1")
                .help("How many times"),
        )
        .arg(
            Arg::option("tag")
                .short('t')
                .value_name("TAG")
                .multiple()
                .help("Add a tag (repeatable)"),
        )
        .arg(Arg::positional("files").multiple().help("Optional files"));

    match command.parse_env() {
        Ok(matches) => {
            let name = match matches.value("name") {
                Some(value) => value,
                None => "world",
            };
            let repeat: usize = match matches.value_as::<usize>("repeat") {
                Ok(Some(value)) => value,
                Ok(None) => 1,
                Err(error) => {
                    eprintln!("error: {error}");
                    return;
                }
            };
            for _ in 0..repeat {
                println!("Hello, {name}!");
            }
        }
        Err(error) if error.is_help() || error.is_version() => println!("{error}"),
        Err(error) => eprintln!("error: {error}"),
    }
}
```

`Command::parse(&[String])` parses arguments **without** the program name.
`parse_env()` skips the program name and returns `ErrorKind::InvalidValue` if an argument
is not valid UTF-8. The first argument after the program name is numbered 1.
`parse_strs(&[&str])` is a test-friendly wrapper.

## API

### Defining a command

```rattle
Command::new(name)
    .about(text)
    .version(text)
    .arg(arg)
    .subcommand(other_command)
```

Build an `Arg` with one of:

```rattle
Arg::flag(name)       // boolean switch
Arg::option(name)     // option taking one value
Arg::positional(name) // positional value
```

and refine it with `.short('x')`, `.long("name")`, `.help("...")`, `.value_name("VAL")`,
`.required()`, `.multiple()`, `.default("...")`. Long names default to the argument's name.

### Reading results

`Matches` has:

| Method | Meaning |
|---|---|
| `is_present(name)` / `flag(name)` | whether the argument appeared (defaults do not count) |
| `count(name)` | number of occurrences / values |
| `value(name)` | first/only value, or its default |
| `values(name)` | all values for a repeated argument, or its one default |
| `value_as::<T>(name)` | parse the value with `FromStr`; `Err` is `ErrorKind::InvalidValue` |
| `subcommand_name()` | selected subcommand name, if any |
| `subcommand()` | `Option<(&str, &Matches)>` |

### Errors and help

`parse` returns `Result<Matches, ParseError>`. `ParseError` implements `Display` and
`std::error::Error`; `error.kind()` gives an `ErrorKind`, and `error.message()` gives the text.
`--help`/`-h` and `--version`/`-V` are returned as `ErrorKind::Help` and `ErrorKind::Version`
(not as process exits), so the caller decides whether to print and exit. `render_help()`,
`render_usage()` and `render_version()` are also public on `Command`.

Error kinds: `UnknownOption`, `MissingValue`, `UnexpectedValue`, `MissingArgument`,
`UnexpectedArgument`, `InvalidValue`, `UnknownSubcommand`, `Definition`, `Help`, `Version`.
`Definition` reports an invalid command description (duplicate names, bad ordering, etc.).

### Parsing rules

- Arguments are processed left to right. Long options accept `--opt value` and `--opt=value`;
  flags reject values (`--verbose=1` is an error).
- Short options accept `-o value`, `-oVALUE`, `-o=VALUE`. Groups may combine flags (`-abc`); when
  an option that takes a value appears in a group, the rest of that token is its value (or the
  next token if none remains).
- An option consumes the next token as its value unless that token looks like another option
  (starts with `-` and is not `-` or a negative number). Use `--opt=value`, attached short form
  (`-oVALUE`), or `--` for tricky values.
- `--` makes every remaining token positional. `-` alone is positional.
- Positionals fill in declaration order. Optional positionals must follow required ones; a
  `.multiple()` positional must be last.
- For a non-multiple option, the last value wins and `count` counts all occurrences. A flag's
  `count` counts how many times it was set. `.multiple()` keeps every value in `values`.
- A default fills `value`/`values` but leaves `is_present` false and `count` zero.
- `--help` and `--version` work even when required arguments are missing.
- With subcommands, exactly one subcommand is required. The parent accepts its own options
  before the subcommand name; everything after the subcommand name belongs to the subcommand. A
  command with subcommands cannot also declare positional arguments.

## Testing and building

This repository is a Bazel module that expects a Rattle checkout at `../rattle` (see
`MODULE.bazel`; adjust the path if your checkout is elsewhere). With a compiler at
`rattle/build/rattle`:

```sh
cd rattle-args
bazel build //:rattle_args
bazel run //:smoke
bazel run //:demo -- --help
sh tests/parse_env.sh bazel-bin/demo
```

## License

MIT © 2026 Nitin Bansal. See [LICENSE](LICENSE).
