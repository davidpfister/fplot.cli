!> @file
!! @defgroup group_style Styles
!! The style of fplotlib as an object.
!!
!! fplotlib keeps its style, the settings of `style_use` and `rc`, in the variables `rc_*` and
!! `def_*` of `fplotlib_state`. @ref fplot_style::style_t gathers them in one object, which can be
!! kept, changed, and written as JSON by the @link fplot_serializer fplot_serializer @endlink module.
!!
!! @section style_examples Examples
!!
!! 1. Changing a style:
!! @code{.f90}
!! use fplotlib
!! use fplot_style, only: style_t, get_style, set_style
!! type(style_t) :: style
!!
!! call style_use('ggplot')
!! style = get_style()
!! style%axes_face = '#fafafa'
!! call set_style(style)
!! ...
!! @endcode
!!
!! 2. Using a style kept in a file:
!! @code{.f90}
!! call from_json('{"axes_face": "#fafafa", "grid": true}', style, errmsg)
!! call set_style(style)
!! ...
!! @endcode
!!
!! @section style_remarks Remarks
!! - Like `style_use`, `set_style` should come before the first plot. fplotlib copies the colors of
!!   the cycle, the line width, the grid and the font sizes in the figure while it is made.
module fplot_style
    use, intrinsic :: iso_fortran_env, only: real64
    use fplotlib_state, only: figure_t, MAX_CYCLE, rc_n_cycle, rc_cycle, rc_fig_face, rc_axes_face, rc_grid_color, &
            rc_text_color, rc_parse_math, rc_spine_color, rc_grid_lw, rc_spine_lw, rc_legend_face, rc_legend_edge, &
            rc_lw, rc_grid, def_title, def_label, def_tick, def_legend, &
            TITLE_FONT, LABEL_FONT, TICK_FONT, LEGEND_FONT
    use fplotlib_style, only: default_linewidth

    implicit none; private

    public :: get_style, &
              set_style

    !> A style of fplotlib. The default values are those with which fplotlib starts.
    !!
    !! @ingroup group_style
    type, public :: style_t
        character(7)    :: cycle(MAX_CYCLE) = ''    !< Colors of the series; blank: those of fplotlib
        character(7)    :: fig_face = '#ffffff'     !< Background of the figure
        character(7)    :: axes_face = '#ffffff'    !< Background of the axes
        character(7)    :: grid_color = '#b0b0b0'   !< Color of the grid
        character(7)    :: text_color = '#000000'   !< Color of the texts
        character(7)    :: spine_color = '#000000'  !< Color of the frame
        character(7)    :: legend_face = '#ffffff'  !< Background of the legend
        character(7)    :: legend_edge = '#cccccc'  !< Frame of the legend
        real(real64)    :: grid_lw = 0.8_real64     !< Width of the grid lines
        real(real64)    :: spine_lw = 0.8_real64    !< Width of the frame
        real(real64)    :: lw = default_linewidth   !< Width of the lines
        logical         :: grid = .false.           !< Whether there is a grid
        logical         :: parse_math = .true.      !< Whether `$...$` is mathematics
        real(real64)    :: title = TITLE_FONT       !< Font size of the titles
        real(real64)    :: label = LABEL_FONT       !< Font size of the labels
        real(real64)    :: tick = TICK_FONT         !< Font size of the ticks
        real(real64)    :: legend = LEGEND_FONT     !< Font size of the legends
    end type

    !> A figure of fplotlib with its style: what a JSON file holds.
    !!
    !! @ingroup group_style
    type, public, extends(figure_t) :: styled_figure_t
        type(style_t) :: style  !< Style in use when the figure was saved
    end type

contains

    !> Returns the current style of fplotlib.
    !!
    !! @return res  The style
    !!
    !! @ingroup group_style
    function get_style() result(res)
        type(style_t) :: res

        res%cycle(:rc_n_cycle) = rc_cycle(:rc_n_cycle)
        res%fig_face = rc_fig_face
        res%axes_face = rc_axes_face
        res%grid_color = rc_grid_color
        res%text_color = rc_text_color
        res%spine_color = rc_spine_color
        res%legend_face = rc_legend_face
        res%legend_edge = rc_legend_edge
        res%grid_lw = rc_grid_lw
        res%spine_lw = rc_spine_lw
        res%lw = rc_lw
        res%grid = rc_grid
        res%parse_math = rc_parse_math
        res%title = def_title
        res%label = def_label
        res%tick = def_tick
        res%legend = def_legend
    end function

    !> Makes a style the current one, as `style_use` does with the name of a style.
    !!
    !! @param[in] style  The style
    !!
    !! @ingroup group_style
    subroutine set_style(style)
        type(style_t), intent(in) :: style

        rc_n_cycle = count(style%cycle /= '')
        rc_cycle(:rc_n_cycle) = pack(style%cycle, style%cycle /= '')
        rc_fig_face = style%fig_face
        rc_axes_face = style%axes_face
        rc_grid_color = style%grid_color
        rc_text_color = style%text_color
        rc_spine_color = style%spine_color
        rc_legend_face = style%legend_face
        rc_legend_edge = style%legend_edge
        rc_grid_lw = style%grid_lw
        rc_spine_lw = style%spine_lw
        rc_lw = style%lw
        rc_grid = style%grid
        rc_parse_math = style%parse_math
        def_title = style%title
        def_label = style%label
        def_tick = style%tick
        def_legend = style%legend
    end subroutine

end module
