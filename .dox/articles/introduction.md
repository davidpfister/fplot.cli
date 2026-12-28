# Introduction {#introduction}

## What fplot is

[fplotlib](https://github.com/fortran-lang/fplotlib) draws figures from Fortran, in the way of Matplotlib. `fplot` saves these figures as JSON, and draws them again from the command line. The computation that makes a figure can then be separated from its rendering: the same file gives a PNG for a report and a PDF for a paper, without running the program again.

## No other model

`fplot` does not define a file format. When a program switches from one figure to another, fplotlib parks the first one in an object of type `figure_t`. This object holds everything needed to draw the figure, and `fplot` writes it as it is.

The type has more than 300 components, counting those of the types it contains. None of them is named in the sources of `fplot`: [metafor](https://github.com/davidpfister/metafor.f) reads the sources of fplotlib and generates the code that lists, reads and sets the components by name (folder `src/generated`). The @ref group_serializer "serializer" works from there.

This has two consequences:
- the names and the values in the JSON are those of fplotlib. A bar series has `"kind": 1`, as in `fplotlib_state.f90`, and not `"kind": "bar"`;
- these types are internal to fplotlib and may change from one version to the next. The version is pinned in `fpm.toml`, and the generated code has to be written again when it changes (see @ref usage).

## Styles

A style, set with `style_use` or `rc`, changes variables of fplotlib that are not part of `figure_t`. This is the one place where `fplot` has a type of its own: @ref fplot_style::style_t "style_t" gathers these variables, and is written in the member `style` of the figure. The @ref group_style "module" can also be used by itself, to keep or change a style.
