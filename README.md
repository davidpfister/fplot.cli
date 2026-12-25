# fplot

Saves [fplotlib](https://github.com/fortran-lang/fplotlib) figures as JSON, and
draws them from the command line.

```fortran
use fplotlib
use fplot_json, only: save_json
call plot(x, y)
call save_json('fig.json')
```

```sh
fplot fig.json fig.pdf      # or .svg, .png, .eps
fplot fig.json clean.json   # rewrite the JSON
```

There is no model of its own: the JSON is `figure_t` of `fplotlib_state`, the
type in which fplotlib parks a figure, serialized through the reflection code
that [metafor](https://github.com/davidpfister/metafor.f) generates from the
source of fplotlib.

| Path | Contents |
|---|---|
| `app/main.f90` | The program, with `console` / `main` / `endmain` of `app.inc` |
| `src/fplot_json.f90` | `save_json` and `load_json` |
| `src/generated` | Written by metafor from fplotlib's source (do not edit) |
| `src/serial` | The JSON serializer of metafor's example, extended (see `serial_reflect.f90`) |
| `include/app.inc` | From [fortiche](https://github.com/davidpfister/fortiche), with the rewritten command-line parser |

## The JSON

Names and values are those of `fplotlib_state.f90`. Components that have their
default value are left out, so a figure can be written by hand:

```json
{"ax": [{"title": "By hand", "series": [
  {"x": [0, 1, 2], "y": [3, 1, 2]},
  {"x": [0, 1, 2], "y": [2, null, 3], "color": "#ff7f0e", "marker": 1}
]}]}
```

- Codes are fplotlib's integers: `"kind": 1` is `SERIES_BAR`.
- The counts of panels, series, points, texts and contours may be left out;
  those of ticks (`n_xticks`) may not.
- `null` in a list of numbers is a missing sample.
- A name that is not a component is an error.
- A style (`style_use`) is not saved: its colors are global variables of
  fplotlib, not part of `figure_t`.

## Build

```sh
fpm build --profile release
fpm test --profile debug
```

The test draws 22 figures, saves and reloads each, and compares the SVG files
byte for byte. gfortran 13 needs one of the two profiles.

The types are internal to fplotlib and can change: its version is pinned in
`fpm.toml`. After changing it, run `fpm @generate` with a metafor of the
same version as in `fpm.toml` on the `PATH`.

`src/serial` is under metafor's license, `LICENSE-metafor`; `include/app.inc`
carries its own notice.
