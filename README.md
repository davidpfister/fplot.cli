# fplot

A command line for [fplotlib](https://github.com/fortran-lang/fplotlib):
figures described in JSON, drawn to SVG, PNG, PDF or EPS.

```sh
fplot render examples/dashboard.json
fplot render examples/wave.json -o wave.pdf --set axes.1.series.2.color=tab:red
fplot new bar | fplot render - -o bar.png
```

## Commands

| Command | Effect |
|---|---|
| `fplot render FILE [-o OUT]` | Draw a figure; the extension of `OUT` picks the format |
| `fplot check FILE` | Check a figure, write nothing |
| `fplot dump FILE [--all]` | Print the figure as read; `--all` shows unset fields as `null` |
| `fplot new [KIND]` | Print a small figure to start from |
| `fplot kinds` | List the kinds of series |
| `fplot fields WHAT` | List the fields of `figure`, `axes`, `text` or a kind of series |

`FILE` is `-` for standard input. `render`, `check` and `dump` take
`--set PATH=VALUE` as often as needed: names and element numbers, counted from
1, joined by dots. Exit status: 0 done, 1 wrong arguments or figure, 2 output
not written.

## A figure

```json
{
  "output": "wave.svg",
  "axes": [
    {
      "title": "Decay $e^{-t}$",
      "xlabel": "t",
      "legend": true,
      "series": [
        {"kind": "plot", "x": [0, 1, 2, 3], "y": [1, 0.37, null, 0.05], "fmt": "o-", "label": "data"},
        {"kind": "axhline", "value": 0.5, "linestyle": "--"}
      ]
    }
  ]
}
```

- A field left out takes fplotlib's default.
- `null` in a list of numbers is a missing sample: the line breaks there.
- A misspelt field, a field its kind does not use, lists of different lengths
  and unknown colors are errors that name the place (`axes.1.series.2.color`).
- Members whose name starts with `_` or `$` are ignored: use them for comments.
- A panel with `"twinx": true` draws over the previous one, with its own y axis.

## Build

Needs [fpm](https://fpm.fortran-lang.org) 0.14 and gfortran.

```sh
fpm build --profile release
fpm test --profile debug
fpm install --profile release
```

gfortran 13 needs one of the two profiles: without it, the expanded macros of
`app.inc` exceed its line length.

### After changing `src/user`

The reflection code in `src/generated` must be written again. Build metafor's
generator once, **with gfortran 14 or later** (built with gfortran 13 it writes
empty binding names), and put it on the `PATH`:

```sh
git clone https://github.com/davidpfister/metafor.f && cd metafor.f
fpm install --compiler gfortran-14
```

Then `fpm @build`, `fpm @run`, `fpm @test` and `fpm @install` regenerate first
(see `fpm.rsp`). In CI, `metafor --check -o src/generated src/user` fails when
the folder is out of date.

## How it works

| Path | Contents |
|---|---|
| `app/main.f90` | The program, written with `console` / `main` / `endmain` of `app.inc` |
| `include/app.inc` | From [fortiche](https://github.com/davidpfister/fortiche), with its command-line parser rewritten |
| `src/user/fplot_model.f90` | The figure as derived types: what the JSON holds |
| `src/user/fplot_renderer.f90` | One `draw_<kind>` binding per kind, calling fplotlib |
| `src/generated` | Reflection code written by metafor (do not edit) |
| `src/serial` | JSON reader and writer over metafor's `fields`, `get`, `set`, `create` |
| `src/fplot_kinds.f90` | The fields each kind needs and takes |

metafor does the reading and writing of JSON, `--set`, the lists of `fplot
fields`, and the choice of the drawing procedure: `"kind": "bar"` is
`invoke(renderer, 'draw_bar', series)`. The components of the model are
allocatable, and an unallocated actual argument is an absent optional argument,
so an unset field reaches fplotlib as "not given".

To add a kind: write `draw_<kind>` in `fplot_renderer`, add a line to
`fplot_kinds` and a sample to `fplot_samples`, and run `fpm @test`.

## Notes

- Lists of strings are arrays of a small type, `string_t`: gfortran 13 and 14
  mishandle character arrays behind the `class(*)` pointers metafor uses.
- fplotlib has one colorbar per panel, and sets its label at a fixed distance:
  long tick labels run into it.
- fplotlib stops the program itself on some wrong values, such as an `alpha`
  above 1; its message starts with `fplotlib:`.
- `src/user/fplot_renderer.f90` uses two variables of `fplotlib_state` to keep
  the colorbar right under contour lines. The dependencies are pinned in
  `fpm.toml`; check that spot when updating fplotlib.

## Licenses

`include/app.inc` carries its own notice. `src/serial` derives from the
serialization example of metafor.f (MIT, Copyright (c) 2025 davidpfister), whose
license is in `LICENSE-metafor`.
