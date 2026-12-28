# Basic Usage {#usage}

## Installation

Add the project to the dependencies of your `fpm.toml`:

@code{.toml}
[dependencies]
fplot = { git = "https://github.com/davidpfister/fplot" }
@endcode

## Saving a figure

Replace, or complete, the call to `savefig`:

@code{.f90}
program wave
    use fplotlib
    use fplot_json, only: save_json
    implicit none
    real(dp) :: x(61)
    integer :: i

    x = [(0.1_dp*i, i=0, 60)]
    call plot(x, sin(x), label='$\sin x$')
    call legend()
    call save_json('wave.json')
end program
@endcode

## Drawing it

@code{.sh}
fplot wave.json -o wave.png
fplot wave.json -o wave.pdf
@endcode

or from a program, with @ref fplot_json::load_json "load_json":

@code{.f90}
call load_json('wave.json', errmsg)
if (len(errmsg) == 0) call savefig('wave.pdf')
@endcode

## Writing a figure by hand

Only what differs from the default values is needed. The page @ref json_format describes all the members, with examples:

@code{.json}
{"ax": [{"title": "By hand", "legend_on": true, "series": [
  {"x": [0, 1, 2], "y": [3, 1, 2], "label": "a"},
  {"x": [0, 1, 2], "y": [2, null, 3], "label": "b", "color": "#ff7f0e", "marker": 1}
]}]}
@endcode

- `style` gives the colors, as in `"style": {"fig_face": "#f0f0f0", "grid_color": "#ffffff"}`. They have the form `#rrggbb`. See @ref fplot_style::style_t "style_t" for the members.
- `null` as the value of a member leaves its default value.
- The numbers of axes, series, points, texts and contours are those of the arrays. The number of ticks is not: `xtick_pos` goes with `n_xticks`.
- `null` in an array of numbers is a missing sample.
- The arrays of a series need an element for each point: `x` and `y` have the same size.
- An array of fixed size may be given with fewer elements than it has.
- An error gives the line and the column:

@code{.sh}
$ fplot wave.json -o wave.png
fplot: error: wave.json: line 1, column 17: axes_t has no component "titel"
@endcode

## Reusing a style

A @ref fplot_style::style_t "style_t" is written and read like a figure, with the @ref group_serializer "serializer":

@code{.f90}
use fplotlib
use fplot_style
use fplot_serializer, only: to_json, from_json
type(style_t), target :: style

call style_use('ggplot')
style = get_style()
print *, to_json(style)     ! => { "cycle": ["#e24a33", ...], "axes_face": "#e5e5e5", ... }

call from_json('{"axes_face": "#fafafa", "grid": true}', style, errmsg)
call set_style(style)       ! before the first plot
call plot(x, y)
@endcode

fplotlib copies the colors of the series, the line width, the grid and the font sizes in the figure while it is made. In the JSON of a figure, these members of `style` are for the plots that a program adds after `load_json`.

## Changing the version of fplotlib

1. Change `rev` in `fpm.toml` and run `fpm build`, which fetches the sources.
2. Put the executable of [metafor](https://github.com/davidpfister/metafor.f) on the `PATH`, in the version given by its `rev` in `fpm.toml`.
3. Run `fpm @generate`, then `fpm test`.
