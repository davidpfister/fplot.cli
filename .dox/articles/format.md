# JSON Format {#json_format}

This page describes the JSON file of a figure, for those who write or edit one by hand. Every example is a complete file, which can be drawn with:

@code{.sh}
fplot figure.json -o figure.png
@endcode

The easiest way to start is from a figure that already looks almost right: save it with @ref fplot_json::save_json "save_json", then edit the file. `fplot figure.json -o clean.json` writes a file again, with a regular layout and without most of the default values.

## Structure of a file

A figure contains axes, and axes contain series:

@code{.json}
{
  "w_in": 6.4,
  "h_in": 4.0,
  "ax": [
    {
      "title": "Temperature",
      "xlabel": "time [h]",
      "ylabel": "T [°C]",
      "grid_on": true,
      "legend_on": true,
      "series": [
        {"x": [0, 1, 2, 3], "y": [18.5, 19.2, 21.0, 20.4], "label": "inside"},
        {"x": [0, 1, 2, 3], "y": [12.0, null, 15.5, 14.1], "label": "outside",
         "color": "#ff7f0e", "linestyle": 2, "marker": 1}
      ]
    }
  ]
}
@endcode

| Object | Where | What it is |
|:--|:--|:--|
| [Figure](#format_figure) | the file itself | size, layout, common title |
| [Style](#format_style) | `style` | colors of the background, the texts, the frame and the grid |
| [Axes](#format_axes) | `ax` | one plot: titles, limits, ticks, legend, image, contours |
| [Series](#format_series) | `ax` / `series` | one curve, set of bars, band... |
| [Text](#format_text) | `ax` / `texts` | a text or an annotation, with or without an arrow |
| [Text box](#format_textbox) | `ax` / `textboxes` | a paragraph of Markdown |
| [Contours](#format_contours) | `ax` / `contours` | a set of contour lines or filled contours |
| [Scale](#format_scale) | `ax` / `xsc` and `ysc` | linear or logarithmic axis |

## Rules {#format_rules}

- **Everything is optional.** A member that is left out has its default value, and so has a member whose value is `null`. The order of the members does not matter.
- **Names are those of fplotlib**, in lower case. An unknown name is an error, which helps to find misspellings. JSON has no comments.
- **Counters may be left out**: `n_ax`, `n_series`, `n_texts`, `n_textboxes`, `n_contours` and the `n` of a series are set from the arrays. When points are added to a series that has an `n`, change `n` or remove it. The counters of ticks, `n_xticks` and the like, are *not* set: see [Ticks](#format_ticks).
- **Colors** have the form `"#rrggbb"`. Names such as `"red"` are only understood by `grid_color` in the axes and `colors` in the contours. Elsewhere they give a wrong color or an error of length. An empty string means "the default color".
- **Numbers**: reals may be written `1`, `1.0` or `1e-3`; integers have no decimal point. `null` in an array of reals is a missing sample: the curve is interrupted there.
- **Switches** are `true` or `false`, not `0` or `1`.
- **Strings** use the escapes of JSON: a quote is preceded by a backslash, a backslash is written twice, and `\n` is a new line. The length is limited, and counted in bytes: `é` counts for 2. A string that is too long is an error.
- **Mathematics** go between dollars, with TeX commands whose backslash is doubled: `"$\\alpha_1 = \\sqrt{2}$"`.
- **Arrays with two dimensions** are arrays of rows, all of the same length: `[[1, 2, 3], [4, 5, 6]]` has 2 rows and 3 columns.
- **Arrays of fixed size** may be given with fewer elements than they have. The others are set to zero, blank or `false`. For `spine`, `wratio` and `hratio`, give all the elements that are used.
- **Lengths** such as line widths, font sizes and sizes of markers are in points (1/72 inch), and **angles** are in degrees unless stated otherwise.
- **Axes are numbered from 1**, in the order of `ax`. In a member such as `share_x`, 0 means none.

Errors are reported with their position, or with the number of the series:

@code{.sh}
fplot: error: figure.json: line 4, column 14: axes_t has no component "titel"
fplot: error: figure.json: series 2 of axes 1: "y" has 3 elements instead of 4
@endcode

@warning Only the form of the file and the sizes of the arrays of a series are checked. A code that does not exist, or a number of ticks above 32, is not reported and may stop the program.

## Figure {#format_figure}

| Member | Default | Meaning |
|:--|:--|:--|
| `w_in`, `h_in` | 6.4, 4.8 | width and height, in inches |
| `dpi` | 100 | pixels per inch of a PNG |
| `suptitle` | | title above all the axes, up to 256 characters |
| `suptitle_size` | 12 | its font size |
| `suptitle_w`, `suptitle_sl` | 0, 0 | 1 for bold, 1 for italic |
| `ax` | | array of [axes](#format_axes) |
| `style` | | [style](#format_style) |
| `constrained` | false | fit the layout to the labels, see [Several axes](#format_layout) |
| `grid_m`, `grid_n` | 1, 1 | rows and columns of the grid of axes |
| `wratio`, `hratio` | 1, ... | relative widths of the columns and heights of the rows, up to 32 each |
| `left`, `right`, `bottom`, `top` | 0.125, 0.9, 0.11, 0.88 | margins of the grid, in fractions of the figure from its bottom left corner |
| `wspace`, `hspace` | 0.2, 0.2 | gaps between the axes, in fractions of their size |

These members are only used when a program adds plots after `load_json`. Leave them out:

| Member | Meaning |
|:--|:--|
| `d_title`, `d_label`, `d_tick`, `d_legend` | font sizes given to new axes |
| `cur_i` | number of the current axes |
| `n_ax` | number of axes, set from `ax` |
| `live`, `sparse` | internal to fplotlib |

### Several axes {#format_layout}

The margins and the grid above are **not** applied when a file is drawn, unless `constrained` is `true`. There are two ways to place several axes.

**With a grid.** Set `constrained`, the size of the grid, and the cell of each axes, whose row and column are counted **from 0**, from the top left. The margins and the gaps are then computed from the labels, so `left`, `wspace`... have no effect:

@code{.json}
{
  "constrained": true, "grid_m": 2, "grid_n": 2, "hratio": [2, 1],
  "suptitle": "A grid",
  "ax": [
    {"g_row": 0, "g_col": 0, "title": "a", "series": [{"x": [0, 1, 2], "y": [1, 3, 2]}]},
    {"g_row": 0, "g_col": 1, "title": "b", "series": [{"x": [0, 1, 2], "y": [2, 1, 3]}]},
    {"g_row": 1, "g_col": 0, "g_colspan": 2, "title": "c", "series": [{"x": [0, 1, 2], "y": [3, 2, 1]}]}
  ]
}
@endcode

**By position.** Give each axes its own `left`, `right`, `bottom` and `top`, in fractions of the figure:

@code{.json}
{"ax": [
  {"left": 0.10, "right": 0.48, "series": [{"x": [0, 1, 2], "y": [1, 3, 2]}]},
  {"left": 0.58, "right": 0.96, "series": [{"x": [0, 1, 2], "y": [2, 1, 3]}]}
]}
@endcode

Without one of these, all the axes are drawn on top of each other.

| Member of the axes | Default | Meaning |
|:--|:--|:--|
| `left`, `right`, `bottom`, `top` | 0.125, 0.9, 0.11, 0.88 | position in the figure |
| `g_row`, `g_col` | 0, 0 | cell in the grid; must be smaller than `grid_m` and `grid_n` |
| `g_rowspan`, `g_colspan` | 1, 1 | number of cells; must not go beyond the grid |
| `fixed_pos` | false | keep `left`, `right`... even if `constrained` is set |
| `inset_of` | 0 | number of the axes in which this one is an inset; needs `constrained` |
| `inset_rect` | [0, 0, 1, 1] | left, bottom, width and height of the inset, in fractions of these axes |
| `share_x`, `share_y` | 0, 0 | number of the axes on which this one is superimposed, with the same x or y axis |
| `link_x`, `link_y` | 0, 0 | number of a group of axes that have the same limits, given to each of them: that of the first |
| `sec_of` | 0 | secondary axis: number of the axes whose limits it converts |
| `sec_is_x` | true | whether the converted axis is x |
| `sec_scale`, `sec_offset` | 1, 0 | the conversion, `sec_scale*v + sec_offset` |

**A second y axis** is a second axes over the first one. It borrows the x axis, writes its own ticks on the right, and has no background:

@code{.json}
{"ax": [
  {"ylabel": "speed", "series": [{"x": [0, 1, 2], "y": [1, 3, 2]}]},
  {"ylabel": "power", "share_x": 1, "y_right": true, "xaxis_off": true, "patch_off": true,
   "series": [{"x": [0, 1, 2], "y": [1000, 10, 100], "color": "#ff7f0e"}], "ysc": {"kind": 1}}
]}
@endcode

## Style {#format_style}

The members of `style`, which hold for the whole figure:

| Member | Default | Meaning |
|:--|:--|:--|
| `fig_face` | `#ffffff` | background of the figure |
| `axes_face` | `#ffffff` | background of the axes |
| `text_color` | `#000000` | titles, labels and ticks |
| `spine_color`, `spine_lw` | `#000000`, 0.8 | color and width of the frame |
| `grid_color`, `grid_lw` | `#b0b0b0`, 0.8 | color and width of the grid |
| `legend_face`, `legend_edge` | `#ffffff`, `#cccccc` | background and frame of the legend |
| `parse_math` | true | whether text between dollars is mathematics |
| `cycle`, `lw`, `grid`, `title`, `label`, `tick`, `legend` | | only for the plots that a program adds after `load_json` |

The last line is a frequent surprise: `cycle` does not change the colors of the series of the file, nor `title` the size of the titles. Set `color` in each series, and `title_size` in the axes. In the same way, every series is blue (`#1f77b4`) unless it has a `color`.

@code{.json}
{
  "style": {"fig_face": "#222222", "axes_face": "#333333", "text_color": "#eeeeee",
            "spine_color": "#888888", "grid_color": "#555555"},
  "ax": [{"title": "Dark", "grid_on": true,
          "series": [{"x": [0, 1, 2], "y": [1, 3, 2], "color": "#8dd3c7"}]}]
}
@endcode

## Axes {#format_axes}

### Titles and labels

| Member | Default | Meaning |
|:--|:--|:--|
| `title`, `xlabel`, `ylabel`, `zlabel` | | up to 256 characters |
| `title_size`, `xlabel_size`, `ylabel_size` | 12, 11, 11 | font sizes |
| `title_w`, `xlabel_w`, `ylabel_w` | 0 | 1 for bold |
| `title_sl`, `xlabel_sl`, `ylabel_sl` | 0 | 1 for italic |
| `title_loc` | `center` | `left`, `center` or `right` |
| `title_pad`, `xlabel_pad`, `ylabel_pad` | 6, 4, 4 | distances to the axes |

### Limits and scales {#format_scale}

The limits are those of the data, plus a margin, unless they are set:

| Member | Default | Meaning |
|:--|:--|:--|
| `xlim_set`, `ylim_set`, `zlim_set` | false | whether the limits below are used |
| `xmin_user`, `xmax_user` | 0, 1 | limits in x |
| `ymin_user`, `ymax_user` | 0, 1 | limits in y |
| `zmin_user`, `zmax_user` | 0, 1 | limits in z |
| `xmargin`, `ymargin` | 0.05, 0.05 | margins, in fractions of the range |
| `x_inv`, `y_inv` | false | reverse the axis |
| `xsc`, `ysc` | | scales, as below |
| `aspect` | 0 | length of a unit in y over that in x; 0 fills the axes, 1 gives round circles |
| `aspect_datalim` | false | obtain `aspect` by extending the limits, and not by shrinking the axes |
| `xroom_set`, `xroom`, `yroom_set`, `yroom` | false, [0, 0] | range that the automatic limits have to include |
| `room_sticks` | false | no margin beyond that range |
| `tight_lim` | false | use `cont_ext` as limits, even without contours |

A scale is an object:

| Member | Default | Meaning |
|:--|:--|:--|
| `kind` | 0 | 0 linear, 1 logarithmic, 2 symmetric logarithmic |
| `linthresh` | 2 | for `kind` 2, the scale is linear between -`linthresh` and `linthresh` |
| `linscale` | 1 | for `kind` 2, width of that linear part, in decades |

@code{.json}
{"ax": [{
  "xlim_set": true, "xmin_user": 0, "xmax_user": 4,
  "ysc": {"kind": 1},
  "series": [{"x": [0, 1, 2, 3, 4], "y": [1, 10, 100, 1000, 10000]}]
}]}
@endcode

### Ticks {#format_ticks}

The ticks are placed automatically. To place them by hand, give their positions **and their number**:

@code{.json}
{"ax": [{
  "n_xticks": 3, "xtick_pos": [0, 1, 2],
  "xtick_labeled": true, "xtick_lab": ["low", "medium", "high"],
  "series": [{"x": [0, 1, 2], "y": [1, 3, 2]}]
}]}
@endcode

Each member exists for x and for y:

| Member | Default | Meaning |
|:--|:--|:--|
| `n_xticks`, `n_yticks` | 0 | number of ticks placed by hand, 32 at most; 0 for automatic ticks |
| `xtick_pos`, `ytick_pos` | | their positions |
| `xtick_labeled`, `ytick_labeled` | false | whether the labels below replace the numbers |
| `xtick_lab`, `ytick_lab` | | labels, up to 24 characters each |
| `n_xminor`, `n_yminor` | 0 | number of minor ticks placed by hand, 32 at most |
| `xminor_pos`, `yminor_pos` | | their positions |
| `minor_ticks` | false | automatic minor ticks, on both axes |
| `xtick_base`, `ytick_base` | 0 | step between the automatic ticks; 0 for automatic |
| `xtick_nbins`, `ytick_nbins` | 0 | largest number of intervals; 0 for automatic |
| `xtick_maxn`, `ytick_maxn` | false | allow other steps between the ticks, those of `MaxNLocator` in Matplotlib |
| `xtick_prune`, `ytick_prune` | | remove the automatic tick at an end: `lower`, `upper` or `both` |
| `xtick_size`, `ytick_size` | 10 | font size of the labels |
| `xtick_rot`, `ytick_rot` | 0 | rotation of the labels |
| `xtick_color`, `ytick_color` | | color of the ticks |
| `xtick_len`, `ytick_len` | 3.5 | length of the ticks |
| `xtick_dir`, `ytick_dir` | 1 | 1 outward, -1 inward, 0 both |
| `xtick_pad`, `ytick_pad` | 3.5 | distance from the ticks to the labels |
| `xticklabels_off`, `yticklabels_off` | false | hide the labels, keep the ticks |
| `xaxis_off`, `yaxis_off` | false | hide the ticks and the labels |
| `x_top`, `y_right` | false | put the ticks and the label on the other side |

Format of the numbers:

| Member | Default | Meaning |
|:--|:--|:--|
| `xfmt_style`, `yfmt_style` | 0 | 0 automatic, 1 percentage, 2 commas between thousands, 3 fixed number of decimals |
| `xfmt_dec`, `yfmt_dec` | -1 | number of decimals; -1 for automatic |
| `xfmt_whole`, `yfmt_whole` | 100 | value that is 100 % |
| `x_use_offset`, `y_use_offset` | true | allow an offset to be written once, at the end of the axis |
| `x_scilo`, `x_scihi`, `y_scilo`, `y_scihi` | -5, 6 | a power of ten is written once at the end of the axis beyond these exponents |
| `x_date`, `y_date` | false | the values are days since 1970-01-01, and the labels are dates |

### Grid, frame and background

| Member | Default | Meaning |
|:--|:--|:--|
| `grid_on` | false | draw the grid |
| `grid_axis` | `both` | `x`, `y` or `both` |
| `grid_which` | `major` | `major`, `minor` or `both` |
| `grid_color`, `grid_lw`, `grid_alpha` | , -1, -1 | color, width and opacity; those of the style if blank or negative |
| `grid_ls` | -1 | [line style](#format_codes) |
| `axisbelow` | false | draw the grid below everything |
| `facecolor` | | background; that of the style if blank |
| `face_alpha` | 1 | its opacity |
| `spine` | [true, true, true, true] | sides of the frame: left, right, bottom, top |
| `frame_off` | false | hide the frame, the ticks and the labels |
| `patch_off` | false | no background |

### Legend

The legend lists the series that have a `label`, except those whose label starts with `_`.

| Member | Default | Meaning |
|:--|:--|:--|
| `legend_on` | false | draw the legend |
| `legend_loc` | `best` | `best`, `upper left`, `upper center`, `upper right`, `center left`, `center`, `center right`, `lower left`, `lower center` or `lower right` |
| `legend_title` | | title, up to 64 characters |
| `legend_size` | 10 | font size |
| `legend_ncol` | 1 | number of columns |
| `legend_frame` | true | draw its frame |
| `legend_has_bbox` | false | whether `legend_bbox` is used |
| `legend_bbox` | [0, 0] | point, in fractions of the axes, on which the corner `legend_loc` of the legend is placed |

`"legend_loc": "upper left", "legend_has_bbox": true, "legend_bbox": [1.02, 1]` puts the legend outside of the axes, on the right. Reduce `right` to make room for it.

### Images {#format_images}

An axes has one image at most. The range of the colors is not computed: set `img_vmin` and `img_vmax`.

@code{.json}
{"ax": [{
  "has_img": true,
  "img": [[1, 2, 3], [4, 5, 6]],
  "img_ext": [-0.5, 2.5, -0.5, 1.5],
  "aspect": 1,
  "img_cmap": 3, "img_vmin": 1, "img_vmax": 6,
  "has_cmap_src": true, "cbar_on": true, "cbar_label": "value", "right": 0.745
}]}
@endcode

| Member | Default | Meaning |
|:--|:--|:--|
| `has_img` | false | draw the image |
| `img` | | the values, by rows |
| `img_ext` | [0, 1, 0, 1] | left, right, bottom and top of the image, in data coordinates. With -0.5, columns - 0.5, -0.5, rows - 0.5, the pixels are centered on the integers |
| `img_origin_upper` | true | first row at the top; `false` for the bottom |
| `img_bilinear` | false | interpolate between the pixels |
| `img_cmap` | 0 | [color map](#format_cmap) |
| `img_vmin`, `img_vmax` | 0, 1 | values at both ends of the color map |
| `img_norm` | 0 | 0 linear, 1 logarithmic, 2 centered on `img_vcenter`, 3 power `img_gamma`, 4 symmetric logarithmic with `img_linthresh` |
| `img_vcenter`, `img_gamma`, `img_linthresh` | 0, 1, 1 | parameters of `img_norm` |
| `img_bounds` | | limits of the classes of values: one color for each class |
| `cmap_list` | | colors of a map of one's own, instead of `img_cmap` |
| `cmap_bad`, `cmap_under`, `cmap_over` | | colors of the missing values, and of those below and above the range |
| `has_rgb`, `img_rgb` | false | image given by its colors, from 0 to 1: rows of columns of 3 or 4 components. `has_img` is needed as well, and `img` with as many rows and columns, whose values are ignored |
| `has_mesh`, `mesh_x`, `mesh_y` | false | cells of various sizes: positions of the edges, one more than there are columns and rows |

With `has_mesh`, set `has_img` as well, `img_origin_upper` to `false`, and `img_ext` to the first and last edges.

### Color bar

The color bar shows `img_cmap` from `img_vmin` to `img_vmax`, for an image, contours or a scatter plot.

| Member | Default | Meaning |
|:--|:--|:--|
| `cbar_on` | false | draw the color bar |
| `has_cmap_src` | false | whether the axes have a color map, which `colorbar` checks when a program calls it |
| `cbar_label` | | up to 32 characters |
| `cbar_horiz` | false | below the axes, and not on the right |
| `cbar_frac`, `cbar_pad` | 0.15, 0.05 | part of the axes given to the bar, and to the gap |
| `cbar_shrink` | 1 | length, in fractions of that of the axes |
| `cbar_aspect` | 20 | length over width |

The axes have to leave the room: with the default values, set `right` to `left` + 0.8 (`right` - `left`), which is 0.745 for a single axes. For a horizontal bar, set `cbar_pad` to 0.15, to leave room for the ticks of the axes, and `bottom` to `top` - 0.7 (`top` - `bottom`), which is 0.341. With `constrained`, the room is made automatically.

### Contours {#format_contours}

`has_cont` has to be `true`, and `cont_ext` gives the limits of the axes. Each element of `contours` is a set of lines or of filled bands, drawn in order:

@code{.json}
{"ax": [{
  "has_cont": true, "cont_ext": [0, 2, 0, 2],
  "contours": [
    {"filled": true, "extent": [0, 2, 0, 2], "levels": [0, 1, 2, 3, 4],
     "z": [[0, 1, 2], [1, 2, 3], [2, 3, 4]]},
    {"extent": [0, 2, 0, 2], "levels": [1, 2, 3], "colors": "black", "linewidths": 0.8,
     "z": [[0, 1, 2], [1, 2, 3], [2, 3, 4]]}
  ]
}]}
@endcode

| Member of `contours` | Default | Meaning |
|:--|:--|:--|
| `z` | | the values, by rows; the first row is at the bottom |
| `levels` | | values of the contours, in increasing order |
| `extent` | [0, 1, 0, 1] | positions of the first and last columns, then of the first and last rows |
| `filled` | false | fill between the levels |
| `cmap` | 0 | [color map](#format_cmap) |
| `colors` | | one color for all the lines, instead of the map |
| `linestyle` | 1 | [line style](#format_codes) |
| `linewidths` | 1.5 | width of the lines |

| Member of the axes | Default | Meaning |
|:--|:--|:--|
| `has_cont` | false | draw the contours |
| `cont_ext` | [0, 1, 0, 1] | limits of the axes: left, right, bottom, top |
| `cont_labels` | false | write the values on the lines |
| `clab_size` | 10 | font size of these values |
| `cz`, `clev`, `cont_cmap`, `cont_colors`, `cont_filled`, `cont_linestyle`, `cont_linewidths` | | copy of the last set, which fplotlib writes; not needed with `contours` |

### Polar axes

With `"polar": true`, `x` is the angle, **in radians**, and `y` the radius:

@code{.json}
{"ax": [{"polar": true, "grid_on": true,
  "series": [{"x": [0, 0.785, 1.571, 2.356, 3.142], "y": [1, 2, 1.5, 2.5, 1]}]}]}
@endcode

| Member | Default | Meaning |
|:--|:--|:--|
| `polar` | false | polar axes |
| `theta_offset` | 0 | position of the angle zero, in radians from the right |
| `theta_dir` | 1 | 1 anticlockwise, -1 clockwise |
| `thetalim_set`, `thetamin`, `thetamax` | false, 0, 6.283185307179586 | draw a sector only, in radians |
| `n_thetaticks`, `thetatick_pos` | 0 | number (32 at most) and positions, in radians, of the spokes; every 45 degrees by default |
| `rorigin_set`, `rorigin_val` | false, 0 | radius at the center |

### 3D axes

With `"is3d": true`, the axes hold the [series](#format_kinds) of `kind` 18, 19, 20, 22 and 23:

@code{.json}
{"ax": [{"is3d": true, "grid_on": true, "zlabel": "z",
  "series": [{"kind": 20, "x": [0, 1, 2], "y": [0, 1], "zg": [[1, 2, 1], [2, 4, 2]], "scmap": 0}]}]}
@endcode

| Member | Default | Meaning |
|:--|:--|:--|
| `is3d` | false | 3D axes |
| `elev`, `azim` | 30, -60 | elevation and azimuth of the camera |

### Table

| Member | Default | Meaning |
|:--|:--|:--|
| `has_table` | false | draw a table |
| `tbl_cells` | | the texts, by rows, up to 32 characters each |
| `tbl_col`, `tbl_row` | | titles of the columns and of the rows |
| `tbl_w` | | widths of the columns, in fractions of the axes; one for each column |
| `tbl_size` | 10 | font size |
| `tbl_loc` | `bottom` | `bottom`, `center` or `top` |

### Other members

`color_cycle` is the number of colors already taken from the cycle, and `hstack` the top of the stacked histograms. They only matter if a program adds plots after `load_json`.

## Series {#format_series}

### Kinds {#format_kinds}

The member `kind` tells what is drawn, and which arrays are needed. All of them need `x` and `y`, with one element for each point.

| `kind` | Drawing | Arrays and members |
|:--|:--|:--|
| 0 | line, markers or scatter plot | `x`, `y` |
| 1 | vertical bars | `x` positions, `y` heights, `width`; `y2` start of the bars |
| 2 | filled band | `x`, and the two edges `y` and `y2` |
| 3 | line with error bars; `"linestyle": 0` for the points only | `eylo`, `eyhi`, `exlo`, `exhi`: lengths of the bars; `width`: half-length of the caps |
| 4 | horizontal line across the axes | one point: `y` is used, `x` has to be there |
| 5 | vertical line across the axes | one point: `x` is used, `y` has to be there |
| 6 | horizontal bars | `x` positions **on the y axis**, `y` lengths, `width`; `y2` start of the bars |
| 7 | stems | `x`, `y` |
| 8 | pie | `x` and `y`, both the shares; `pcolor` one color each; see [below](#format_pie) |
| 9 | box plot of one sample | `y` the values, **in increasing order**, `x` the same; `pos`, `width` |
| 10 | violin plot of one sample | the same |
| 11 | horizontal segments | `y`, from `x` to `y2` |
| 12 | vertical segments | `x`, from `y` to `y2` |
| 13 | horizontal band across the axes | two points: `y` limits of the band, `x` its ends in fractions of the axes |
| 14 | vertical band across the axes | two points: `x` limits of the band, `y` its ends in fractions of the axes |
| 15 | arrows | from `x`, `y`, along `qu`, `qv` |
| 16 | polygon | vertices `x`, `y`; at least 3 |
| 17 | arrow heads of streamlines | tips `x`, `y`, directions `qu`, `qv` |
| 18 | 3D line | `z` |
| 19 | 3D scatter plot | `z` |
| 20 | 3D surface | `zg` heights: a row for each `y`, a column for each `x` |
| 21 | endless line | two points of the line |
| 22 | 3D surface on triangles | `z`, and `tri` |
| 23 | 3D bars | base `z`, top `z2`, sizes `d3x` and `d3y` |
| 24 | streamline | one color `pcolor` and one width `psize` for each **segment**, one less than there are points |

A step plot, a histogram and a scatter plot have no kind of their own: a step plot is a line with the corners written as points, a histogram is made of bars (`kind` 1), and a scatter plot is a line without its line (`"linestyle": 0, "marker": 1`).

@code{.json}
{"ax": [{
  "n_xticks": 3, "xtick_pos": [0, 1, 2], "xtick_labeled": true, "xtick_lab": ["one", "two", "three"],
  "legend_on": true,
  "series": [
    {"kind": 1, "x": [0, 1, 2], "y": [1, 3, 2], "width": 0.6, "label": "first"},
    {"kind": 1, "x": [0, 1, 2], "y": [2, 1, 1], "y2": [1, 3, 2], "width": 0.6, "label": "second",
     "color": "#ff7f0e", "hatch": "//"},
    {"kind": 4, "x": [2.5], "y": [2.5], "color": "#d62728", "linestyle": 2, "label": "limit"}
  ]
}]}
@endcode

### Common members

| Member | Default | Meaning |
|:--|:--|:--|
| `kind` | 0 | see above |
| `n` | | number of points; that of `x` if left out |
| `x`, `y`, `y2`, `z` | | coordinates |
| `label` | | text in the legend, up to 128 characters |
| `color` | `#1f77b4` | color of the line, or of the surface |
| `alpha` | 1 | opacity |
| `linewidth` | 1.5 | width of the line |
| `linestyle` | 1 | [line style](#format_codes) |
| `n_dash`, `dashes` | 0 | dashes of one's own: how many lengths, 8 at most, then the lengths drawn and skipped in turn |
| `marker` | 0 | [marker](#format_codes) |
| `markersize` | 6 | its size |
| `mfc`, `mec`, `mew` | , , -1 | color of its face, color and width of its edge; those of the line if blank or negative |
| `markevery` | 1 | draw one marker out of so many |
| `psize`, `pcolor` | | size and color of each marker; `pcolor` also gives the color of each bar |
| `zorder` | -1 | the highest is drawn on top. If negative: 1 for the filled surfaces, 2 for the lines. The grid is at 1.5 |
| `clip_on` | true | whether segments (`kind` 11, 12) are cut at the edges of the axes |
| `xform` | 0 | for these segments, [system of coordinates](#format_codes) |

@note `psize` is the diameter of the marker, in points. The argument `s` of `scatter` is its square, as in Matplotlib: `s = 25` is written as 5.

A scatter plot with colors. The colors are computed beforehand: `img_cmap`, `img_vmin` and `img_vmax` are only used by the color bar.

@code{.json}
{"ax": [{
  "series": [{"x": [0, 1, 2], "y": [1, 3, 2], "linestyle": 0, "marker": 1,
              "psize": [5, 10, 15], "pcolor": ["#0d0887", "#f0f921", "#cc4778"]}],
  "cbar_on": true, "has_cmap_src": true, "img_cmap": 1, "img_vmin": 1, "img_vmax": 3, "right": 0.745
}]}
@endcode

### Bars and surfaces

| Member | Default | Meaning |
|:--|:--|:--|
| `width` | 0.8 | width of the bars, of the box or of the violin, in units of the axis; for `kind` 3, half-length of the caps, in points |
| `bwidth` | | width of each bar, instead of `width` |
| `edgecolor`, `edgewidth` | `#ffffff`, 0.5 | color and width of the edge |
| `hatch` | | characters `/`, `x`, `-`, `+`, a vertical bar or a backslash (written twice), repeated for closer lines; 8 at most |
| `hcolor` | | color of the hatching, of the filling of a box, or of the edges of a pie |
| `horiz` | false | for `kind` 2, `x` and `y` are exchanged |
| `patch_fill` | true | for `kind` 16, fill the polygon |
| `patch_scales` | false | for `kind` 16, whether the limits of the axes follow the polygon |
| `patch_seal` | false | for `kind` 16, hide the seam between adjacent polygons |
| `pverb` | | for `kind` 16, path: 1 move, 2 line, 3 cubic curve (which takes 3 points), 4 close (which takes none) |
| `bar_labels` | false | write the values on the bars |
| `bar_fmt` | | their format, in Fortran and with its parentheses, as in `(f0.1)` |
| `bar_custom_labels` | | texts instead of the values, up to 32 characters each |
| `bar_label_size`, `bar_label_rot`, `bar_label_color`, `bar_pad` | 10, 0, , 3 | size, rotation, color and distance of these labels |
| `bar_label_has_box`, `bar_label_box_fc`, `bar_label_box_ec`, `bar_label_box_pad` | false, `#ffffff`, , 0.3 | box behind these labels: face, edge and padding |

### Error bars

| Member | Default | Meaning |
|:--|:--|:--|
| `eylo`, `eyhi` | | lengths below and above each point |
| `exlo`, `exhi` | | lengths on the left and on the right |
| `ecolor` | | color. For `kind` 3, that of the series if blank. For bars, give one |
| `elw` | 1.5 | width of the lines |
| `ecap` | 0 | for bars, half-length of the caps |

### Pies {#format_pie}

A pie needs axes without a frame, with the same scale in x and y. Its labels are ordinary [texts](#format_text), around a circle of radius 1:

@code{.json}
{"ax": [{
  "frame_off": true, "aspect": 1,
  "xlim_set": true, "xmin_user": -1.25, "xmax_user": 1.25,
  "ylim_set": true, "ymin_user": -1.25, "ymax_user": 1.25,
  "series": [{"kind": 8, "x": [1, 1, 2], "y": [1, 1, 2], "pexp": [0.1, 0, 0],
              "pcolor": ["#1f77b4", "#ff7f0e", "#2ca02c"]}],
  "texts": [{"x": 0.9, "y": 0.9, "s": "a quarter"},
            {"x": 0, "y": -1.15, "s": "half", "ha": "center"}]
}]}
@endcode

| Member | Default | Meaning |
|:--|:--|:--|
| `pexp` | | distance by which each wedge is moved from the center |
| `pie_start` | 0 | angle of the first wedge, in **radians** from the right |
| `pie_radius` | 1 | radius |
| `pie_ccw` | true | anticlockwise |

### Boxes and violins

| Member | Default | Meaning |
|:--|:--|:--|
| `pos` | 1 | position on the axis |
| `box_vert` | true | vertical |
| `whis` | 1.5 | length of the whiskers, in interquartile ranges |
| `box_notch` | false | notch at the median; for a violin, show the median |
| `box_mean` | false | show the mean |
| `box_fill` | false | fill the box with `hcolor`; for a violin, **hide** the extreme values |

### Arrows

| Member | Default | Meaning |
|:--|:--|:--|
| `qu`, `qv` | | components of the vectors |
| `qscale`, `qwidth` | -1 | scale (the arrows are shorter when it is larger) and width of the arrows; automatic if negative |
| `arrow_size` | 1 | for `kind` 17, size of the heads |
| `qk_on` | false | draw a key: an arrow with its label |
| `qk_u`, `qk_angle` | 1, 0 | length and angle of its arrow |
| `qk_label`, `qk_size` | , 10 | text, up to 256 characters, and font size |
| `qk_x`, `qk_y`, `qk_coord` | 0, 0, `axes` | position, in `axes`, `figure`, `data` or `inches` |
| `qk_pos`, `qk_sep` | `N`, 0.1 | side of the label, `N`, `S`, `E` or `W`, and its distance, in inches |
| `qk_color`, `qk_lcolor` | | colors of the arrow and of the label |

### 3D series

| Member | Default | Meaning |
|:--|:--|:--|
| `zg` | | heights of a surface |
| `scmap` | -1 | [color map](#format_cmap) of a surface, along z; -1 for one color |
| `wire` | false | draw a wireframe |
| `tri` | | 3 rows: the numbers, from 1, of the points at the corners of each triangle |
| `z2` | | tops of the bars |
| `d3x`, `d3y` | 1, 1 | sizes of the bars in x and y |
| `nolim` | false | ignore the series in the limits |

## Texts {#format_text}

@code{.json}
{"ax": [{
  "series": [{"x": [0, 1, 2], "y": [1, 3, 2]}],
  "texts": [
    {"s": "maximum", "x": 1.4, "y": 2.8, "has_arrow": true, "arrow_head": true, "xtail": 1, "ytail": 3},
    {"s": "$\\alpha = 2$", "x": 0.05, "y": 0.9, "in_axes": true, "has_box": true, "box_ec": "#888888"}
  ]
}]}
@endcode

| Member | Default | Meaning |
|:--|:--|:--|
| `s` | | the text, up to 256 characters |
| `x`, `y` | 0, 0 | its position, in data coordinates |
| `in_axes` | false | the position is in fractions of the axes |
| `in_fig` | false | the position is in fractions of the figure |
| `xform` | 0 | [system of coordinates](#format_codes) |
| `ha` | `left` | `left`, `center` or `right`: the side of the text which is at `x` |
| `va` | | `top`, `center`, `baseline` or `bottom` |
| `fontsize` | 10 | font size |
| `color` | `#000000` | color |
| `rot` | 0 | rotation |
| `weight`, `slant` | 0, 0 | 1 for bold, 1 for italic |
| `family` | 0 | 0 sans serif, 1 monospaced |
| `clip_on` | false | hide what is outside of the axes |
| `has_box` | false | draw a box behind the text |
| `box_fc`, `box_ec`, `box_alpha` | `#ffffff`, , 1 | its face, its edge and its opacity |
| `box_pad` | 0.3 | its padding, in fractions of the font size |
| `box_style` | `square` | `square` or `round` |
| `has_arrow` | false | draw a line from the text to a point |
| `xtail`, `ytail` | 0, 0 | that point: despite the name, this is where the arrow **points** |
| `arrow_head` | false | add a head at that point |
| `arrow_color`, `arrow_lw` | `#000000`, 1 | color and width |
| `arrow_shrink` | 2 | gap at both ends |
| `arc_rad` | 0 | curvature |

### Text boxes {#format_textbox}

A paragraph of Markdown, cut into lines:

@code{.json}
{"ax": [{
  "series": [{"x": [0, 1, 2], "y": [1, 3, 2]}],
  "textboxes": [{"text": "A **bold** remark about\nthe *maximum*.", "x": 0.05, "y": 0.95, "width": 120,
                 "facecolor": "#ffffee", "edgecolor": "#888888"}]
}]}
@endcode

| Member | Default | Meaning |
|:--|:--|:--|
| `text` | | the Markdown text, of any length |
| `x`, `y` | 0, 0 | position |
| `coords` | `axes` | fractions of the `axes` or of the `figure`, or `data` |
| `width` | 0 | width, in points; 0 for the width of the axes |
| `fontsize` | 10 | font size |
| `ha`, `va` | `left`, `top` | the point of the box which is at `x`, `y`: `left`, `center`, `right`, and `top`, `center`, `bottom` |
| `align` | `justify` | alignment of the lines |
| `color`, `facecolor`, `edgecolor` | | colors of the text, of the background and of the frame |
| `lw`, `radius`, `pad` | 0.8, 0, -1 | width of the frame, radius of its corners, padding (automatic if negative) |
| `alpha` | 1 | opacity |
| `zorder` | 5 | order among the text boxes |

## Codes {#format_codes}

| Line style | |
|:--|:--|
| 0 | none |
| 1 | solid |
| 2 | dashed |
| 3 | dotted |
| 4 | dash-dotted |

| Marker | | Marker | |
|:--|:--|:--|:--|
| 0 | none | 6 | triangle down |
| 1 | circle | 7 | triangle left |
| 2 | x | 8 | triangle right |
| 3 | point | 9 | star |
| 4 | square | 10 | plus |
| 5 | triangle up | 11 | diamond |

| `xform` | Coordinates |
|:--|:--|
| 0 | `x` and `y` in data coordinates |
| 1 | `x` and `y` in fractions of the axes |
| 2 | `x` in data coordinates, `y` in fractions of the axes |
| 3 | `x` in fractions of the axes, `y` in data coordinates |

### Color maps {#format_cmap}

Add 1000 to reverse a map: 0 is `viridis` and 1000 is `viridis_r`.

| Code | Map | Code | Map | Code | Map | Code | Map |
|:--|:--|:--|:--|:--|:--|:--|:--|
| 0 | `viridis` | 25 | `winter` | 50 | `batlowW` | 75 | `broc` |
| 1 | `plasma` | 26 | `coolwarm` | 51 | `batlowK` | 76 | `cork` |
| 2 | `inferno` | 27 | `bwr` | 52 | `oslo` | 77 | `vanimo` |
| 3 | `magma` | 28 | `seismic` | 53 | `lajolla` | 78 | `managua` |
| 4 | `cividis` | 29 | `RdBu` | 54 | `bilbao` | 79 | `bukavu` |
| 5 | `gray` | 30 | `RdYlBu` | 55 | `devon` | 80 | `romaO` |
| 6 | `Blues` | 31 | `RdYlGn` | 56 | `turku` | 81 | `brocO` |
| 7 | `Greens` | 32 | `Spectral` | 57 | `tokyo` | 82 | `corkO` |
| 8 | `Oranges` | 33 | `PiYG` | 58 | `lapaz` | 83 | `vikO` |
| 9 | `Reds` | 34 | `PRGn` | 59 | `davos` | 84 | `bamO` |
| 10 | `Purples` | 35 | `BrBG` | 60 | `acton` | 500 | `tab10` |
| 11 | `Greys` | 36 | `PuOr` | 61 | `nuuk` | 501 | `tab20` |
| 12 | `YlGnBu` | 37 | `jet` | 62 | `hawaii` | 502 | `Set1` |
| 13 | `YlOrRd` | 38 | `rainbow` | 63 | `imola` | 503 | `Pastel1` |
| 14 | `GnBu` | 39 | `turbo` | 64 | `buda` | 504 | `Pastel2` |
| 15 | `BuPu` | 40 | `hsv` | 65 | `bamako` | 505 | `Paired` |
| 16 | `hot` | 41 | `twilight` | 66 | `grayC` | 506 | `Accent` |
| 17 | `afmhot` | 42 | `cubehelix` | 67 | `oleron` | 507 | `Dark2` |
| 18 | `copper` | 43 | `terrain` | 68 | `fes` | 508 | `Set2` |
| 19 | `bone` | 44 | `ocean` | 69 | `vik` | 509 | `Set3` |
| 20 | `pink` | 45 | `gist_earth` | 70 | `roma` | 510 | `tab20b` |
| 21 | `cool` | 46 | `nipy_spectral` | 71 | `berlin` | 511 | `tab20c` |
| 22 | `spring` | 47 | `CMRmap` | 72 | `lisbon` |  |  |
| 23 | `summer` | 48 | `gnuplot` | 73 | `tofino` |  |  |
| 24 | `autumn` | 49 | `batlow` | 74 | `bam` |  |  |

## Changes between versions

The format is that of the types of fplotlib, in the version pinned in `fpm.toml`: `series_t`, `axes_t` and the others, in `fplotlib_state.f90`. Another version may add, rename or remove members (see @ref introduction).
