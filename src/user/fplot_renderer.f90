!> Draws a figure_spec_t with fplotlib.
!>
!> Each kind of series has a binding draw_<kind> of renderer_t, and draw_figure
!> calls it by name with metafor's invoke. To add a kind: write its draw_
!> binding here, list it in fplot_kinds, and regenerate (fpm @build).
module fplot_renderer
    use metafor, only: invoke, META_OK
    use fplotlib, only: status_t, plot, scatter, bar, barh, hist, step, stem, fill_between, errorbar, &
            stackplot, pie, boxplot, violinplot, imshow, pcolormesh, contour, contourf, clabel, hist2d, &
            hexbin, quiver, streamplot, axhline, axvline, polar, plot3d, scatter3d, plot_surface, &
            colorbar, figure, subplot, twinx, style_use, suptitle, title, xlabel, ylabel, zlabel, &
            set_xscale, set_yscale, xlim, ylim, xticks, yticks, axis, grid, legend, text, annotate, &
            tight_layout, constrained_layout, savefig, clf
    use fplotlib_state, only: panels => ax, current => cur_i
    use fplot_model, only: figure_spec_t, axes_spec_t, series_spec_t, text_spec_t, string_t, dp
    use fplot_kinds, only: check_series, check_colors, is_mapped
    implicit none
    private
    public :: renderer_t, check_figure, draw_figure, save_figure

    !> error: why the last draw_ call could not draw; '' when it did.
    type :: renderer_t
        character(:), allocatable :: error
    contains
        procedure :: draw_plot
        procedure :: draw_scatter
        procedure :: draw_bar
        procedure :: draw_barh
        procedure :: draw_hist
        procedure :: draw_step
        procedure :: draw_stem
        procedure :: draw_fill_between
        procedure :: draw_errorbar
        procedure :: draw_stackplot
        procedure :: draw_pie
        procedure :: draw_boxplot
        procedure :: draw_violinplot
        procedure :: draw_imshow
        procedure :: draw_pcolormesh
        procedure :: draw_contour
        procedure :: draw_contourf
        procedure :: draw_hist2d
        procedure :: draw_hexbin
        procedure :: draw_quiver
        procedure :: draw_streamplot
        procedure :: draw_axhline
        procedure :: draw_axvline
        procedure :: draw_polar
        procedure :: draw_plot3d
        procedure :: draw_scatter3d
        procedure :: draw_surface
    end type

contains

    ! ---- the figure -----------------------------------------------------------

    !> Checks what can be known before drawing. msg: '' or the first problem.
    subroutine check_figure(fig, msg)
        type(figure_spec_t), intent(in), target :: fig
        character(:), allocatable, intent(out)  :: msg
        !private
        integer :: i, k, rows, cols, cell
        logical :: bar_wanted

        call check_colors(fig, msg)
        if (len(msg) > 0) return
        if (.not. allocated(fig%axes)) then
            msg = 'the figure has no axes'
        else if (size(fig%axes) == 0) then
            msg = 'the figure has no axes'
        end if
        if (len(msg) > 0) return
        if (bad_size(fig%figsize, 2)) msg = 'figsize: expected [width, height] in inches'
        if (allocated(fig%layout)) then
            if (.not. any(fig%layout == [character(11) :: 'none', 'tight', 'constrained'])) &
                msg = 'layout: expected "none", "tight" or "constrained", got "' // fig%layout // '"'
        end if
        if (allocated(fig%dpi)) then
            if (.not. fig%dpi > 0) msg = 'dpi: must be positive'
        end if
        call grid_shape(fig, rows, cols)
        if (rows < 1 .or. cols < 1) msg = 'nrows and ncols: must be positive'
        if (len(msg) > 0) return

        cell = 0
        do i = 1, size(fig%axes)
            associate (a => fig%axes(i))
                if (on(a%twinx)) then
                    if (i == 1) msg = 'twinx: no panel before this one to draw over'
                    if (allocated(a%panel)) msg = 'panel: a twinx panel stands on the previous one'
                else
                    cell = cell + 1
                    if (allocated(a%panel)) cell = a%panel
                    if (cell < 1 .or. cell > rows * cols) msg = 'panel ' // itoa(cell) // ' is outside the ' // &
                        itoa(rows) // ' x ' // itoa(cols) // ' grid (see nrows and ncols)'
                end if
                if (bad_size(a%xlim, 2)) msg = 'xlim: expected [min, max]'
                if (bad_size(a%ylim, 2)) msg = 'ylim: expected [min, max]'
                if (allocated(a%xticklabels)) then
                    if (.not. allocated(a%xticks)) then
                        msg = 'xticklabels: needs xticks'
                    else if (size(a%xticks) /= size(a%xticklabels)) then
                        msg = 'xticklabels: as many as xticks are needed'
                    end if
                end if
                if (allocated(a%yticklabels)) then
                    if (.not. allocated(a%yticks)) then
                        msg = 'yticklabels: needs yticks'
                    else if (size(a%yticks) /= size(a%yticklabels)) then
                        msg = 'yticklabels: as many as yticks are needed'
                    end if
                end if
                if (len(msg) == 0) call check_colors(a, msg)
                if (len(msg) > 0) then
                    msg = 'axes.' // itoa(i) // ': ' // msg
                    return
                end if
                if (allocated(a%series)) then
                    bar_wanted = .false.
                    do k = 1, size(a%series)
                        call check_series(a%series(k), msg)
                        if (len(msg) == 0) call check_colors(a%series(k), msg)
                        if (len(msg) == 0 .and. is_mapped(a%series(k))) then
                            if (bar_wanted) msg = 'a colorbar shows the last color map of its panel: ask for it here'
                            bar_wanted = wants_colorbar(a%series(k))
                        end if
                        if (len(msg) > 0) then
                            msg = where_is(i, k) // msg
                            return
                        end if
                    end do
                end if
                if (allocated(a%texts)) then
                    do k = 1, size(a%texts)
                        call check_colors(a%texts(k), msg)
                        if (.not. allocated(a%texts(k)%text)) msg = 'text is missing'
                        if (len(msg) == 0) cycle
                        msg = 'axes.' // itoa(i) // '.texts.' // itoa(k) // ': ' // msg
                        return
                    end do
                end if
            end associate
        end do
    end subroutine

    !> Draws fig as the current figure of fplotlib. msg: '' or what is wrong.
    subroutine draw_figure(fig, msg)
        type(figure_spec_t), intent(in), target :: fig
        character(:), allocatable, intent(out)  :: msg
        !private
        type(renderer_t), target :: r
        integer :: i, k, rows, cols, cell, st
        character(:), allocatable :: layout

        call check_figure(fig, msg)
        if (len(msg) > 0) return
        call clf()
        if (allocated(fig%style)) call style_use(fig%style)
        call figure(figsize=fig%figsize, dpi=fig%dpi)
        call grid_shape(fig, rows, cols)
        cell = 0
        do i = 1, size(fig%axes)
            associate (a => fig%axes(i))
                if (on(a%twinx)) then
                    call twinx()
                else
                    cell = cell + 1
                    if (allocated(a%panel)) cell = a%panel
                    call subplot(rows, cols, cell)
                end if
                if (allocated(a%series)) then
                    do k = 1, size(a%series)
                        r%error = ''
                        call invoke(r, 'draw_' // a%series(k)%kind, a%series(k), stat=st)
                        if (st /= META_OK) r%error = 'no draw_' // a%series(k)%kind // &
                            ' in renderer_t: is src/generated up to date?'
                        if (len(r%error) > 0) then
                            msg = where_is(i, k) // r%error
                            return
                        end if
                    end do
                end if
                call decorate(a)
            end associate
        end do
        if (allocated(fig%suptitle)) call suptitle(fig%suptitle)
        layout = 'none'
        if (rows * cols > 1) layout = 'tight'
        if (allocated(fig%layout)) layout = fig%layout
        if (layout == 'tight') call tight_layout()
        if (layout == 'constrained') call constrained_layout(.true.)
    end subroutine

    !> Writes the current figure; the extension of file picks the format.
    subroutine save_figure(fig, file, msg)
        type(figure_spec_t), intent(in)        :: fig
        character(*), intent(in)               :: file
        character(:), allocatable, intent(out) :: msg
        !private
        type(status_t) :: st

        msg = ''
        call savefig(file, transparent=fig%transparent, facecolor=fig%facecolor, status=st)
        if (.not. st%ok()) msg = trim(st%message)
    end subroutine

    !> The titles, scales, limits, ticks and texts of a panel.
    subroutine decorate(a)
        type(axes_spec_t), intent(in) :: a
        !private
        character(:), allocatable :: xnames(:), ynames(:)
        integer :: k

        call pad(a%xticklabels, xnames)
        call pad(a%yticklabels, ynames)
        if (allocated(a%title)) call title(a%title)
        if (allocated(a%xlabel)) call xlabel(a%xlabel)
        if (allocated(a%ylabel)) call ylabel(a%ylabel)
        if (allocated(a%zlabel)) call zlabel(a%zlabel)
        if (allocated(a%xscale)) call set_xscale(a%xscale)
        if (allocated(a%yscale)) call set_yscale(a%yscale)
        if (allocated(a%axis)) call axis(a%axis)
        if (allocated(a%xlim)) call xlim(a%xlim(1), a%xlim(2))
        if (allocated(a%ylim)) call ylim(a%ylim(1), a%ylim(2))
        if (allocated(a%xticks)) call xticks(a%xticks, xnames)
        if (allocated(a%yticks)) call yticks(a%yticks, ynames)
        if (allocated(a%grid)) call grid(a%grid)
        if (allocated(a%texts)) then
            do k = 1, size(a%texts)
                associate (t => a%texts(k))
                    if (allocated(t%xtext) .or. allocated(t%ytext) .or. allocated(t%arrowstyle)) then
                        call annotate(t%text, t%x, t%y, t%xtext, t%ytext, color=t%color, fontsize=t%fontsize, &
                                      ha=t%ha, va=t%va, rotation=t%rotation, arrowstyle=t%arrowstyle)
                    else
                        call text(t%x, t%y, t%text, color=t%color, fontsize=t%fontsize, ha=t%ha, va=t%va, &
                                  rotation=t%rotation)
                    end if
                end associate
            end do
        end if
        if (on(a%legend)) then
            call legend(loc=a%legend_loc)
        else if (allocated(a%legend_loc) .and. .not. allocated(a%legend)) then
            call legend(loc=a%legend_loc)
        end if
    end subroutine

    !> The rows and columns of panels: as given, or one column of them.
    subroutine grid_shape(fig, rows, cols)
        type(figure_spec_t), intent(in) :: fig
        integer, intent(out)            :: rows, cols
        !private
        integer :: i, n

        n = 0
        do i = 1, size(fig%axes)
            if (.not. on(fig%axes(i)%twinx)) n = n + 1
        end do
        n = max(n, 1)
        cols = 1
        if (allocated(fig%ncols)) cols = fig%ncols
        if (allocated(fig%nrows)) then
            rows = fig%nrows
            if (.not. allocated(fig%ncols)) cols = (n + max(rows, 1) - 1) / max(rows, 1)
        else
            rows = (n + max(cols, 1) - 1) / max(cols, 1)
        end if
    end subroutine

    ! ---- one binding per kind of series ----------------------------------------

    subroutine draw_plot(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s
        !private
        character(:), allocatable :: categories(:)

        if (allocated(s%categories)) then
            if (allocated(s%x)) self%error = 'give x or categories, not both'
            if (size(s%categories) /= size(s%y)) self%error = lengths('categories', size(s%categories), 'y', size(s%y))
            if (len(self%error) > 0) return
            call pad(s%categories, categories)
            call plot(categories, s%y, fmt=s%fmt, label=s%label, lw=s%lw, color=s%color, marker=s%marker, &
                      linestyle=s%linestyle, alpha=s%alpha)
            return
        end if
        call same(self, size(s%y), s%x, 'x', 'y')
        if (len(self%error) > 0) return
        call plot(positions(s), s%y, fmt=s%fmt, label=s%label, lw=s%lw, color=s%color, marker=s%marker, &
                  linestyle=s%linestyle, alpha=s%alpha, markersize=s%markersize)
    end subroutine

    subroutine draw_scatter(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call same(self, size(s%x), s%y, 'y', 'x')
        call same(self, size(s%x), s%sizes, 'sizes', 'x')
        call same(self, size(s%x), s%cvals, 'cvals', 'x')
        if (len(self%error) > 0) return
        call scatter(s%x, s%y, s=s%size, c=s%color, marker=s%marker, label=s%label, alpha=s%alpha, &
                     sizes=s%sizes, cvals=s%cvals, cmap=s%cmap, vmin=s%vmin, vmax=s%vmax, &
                     edgecolors=s%edgecolor, linewidths=s%lw)
        call maybe_colorbar(s)
    end subroutine

    subroutine draw_bar(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s
        !private
        character(:), allocatable :: categories(:), colors(:)

        call same(self, size(s%y), s%x, 'x', 'y')
        call same(self, size(s%y), s%yerr, 'yerr', 'y')
        call same(self, size(s%y), s%bottom, 'bottom', 'y')
        if (allocated(s%categories)) then
            if (size(s%categories) /= size(s%y)) self%error = lengths('categories', size(s%categories), 'y', size(s%y))
        end if
        if (len(self%error) > 0) return
        call pad(s%categories, categories)
        call pad(s%colors, colors)
        call bar(positions(s), s%y, width=s%width, color=s%color, label=s%label, alpha=s%alpha, &
                 bottom=s%bottom, colors=colors, edgecolor=s%edgecolor, linewidth=s%lw, hatch=s%hatch, &
                 yerr=s%yerr, tick_label=categories, ecolor=s%ecolor, capsize=s%capsize)
    end subroutine

    subroutine draw_barh(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s
        !private
        character(:), allocatable :: categories(:), colors(:)

        call same(self, size(s%y), s%x, 'x', 'y')
        call same(self, size(s%y), s%left, 'left', 'y')
        if (allocated(s%categories)) then
            if (size(s%categories) /= size(s%y)) self%error = lengths('categories', size(s%categories), 'y', size(s%y))
        end if
        if (len(self%error) > 0) return
        call pad(s%categories, categories)
        call pad(s%colors, colors)
        call barh(positions(s), s%y, height=s%width, color=s%color, label=s%label, alpha=s%alpha, &
                  left=s%left, colors=colors, edgecolor=s%edgecolor, linewidth=s%lw, hatch=s%hatch)
        if (allocated(s%categories)) call yticks(positions(s), categories)
    end subroutine

    subroutine draw_hist(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        if (allocated(s%bins) .and. allocated(s%bin_edges)) self%error = 'give bins or bin_edges, not both'
        if (len(self%error) > 0) return
        call hist(s%x, bins=s%bins, color=s%color, label=s%label, alpha=s%alpha, bin_edges=s%bin_edges, &
                  density=s%density, cumulative=s%cumulative, histtype=s%histtype, orientation=s%orientation)
    end subroutine

    subroutine draw_step(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call same(self, size(s%x), s%y, 'y', 'x')
        if (len(self%error) > 0) return
        call step(s%x, s%y, where=s%where, label=s%label, color=s%color, lw=s%lw, linestyle=s%linestyle, &
                  alpha=s%alpha)
    end subroutine

    subroutine draw_stem(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call same(self, size(s%x), s%y, 'y', 'x')
        if (len(self%error) > 0) return
        call stem(s%x, s%y, color=s%color, label=s%label, alpha=s%alpha)
    end subroutine

    subroutine draw_fill_between(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call same(self, size(s%x), s%y, 'y', 'x')
        call same(self, size(s%x), s%y2, 'y2', 'x')
        if (len(self%error) > 0) return
        call fill_between(s%x, s%y, s%y2, color=s%color, label=s%label, alpha=s%alpha, hatch=s%hatch, &
                          edgecolor=s%edgecolor)
    end subroutine

    subroutine draw_errorbar(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call same(self, size(s%x), s%y, 'y', 'x')
        call same(self, size(s%x), s%yerr, 'yerr', 'x')
        call same(self, size(s%x), s%xerr, 'xerr', 'x')
        if (len(self%error) > 0) return
        call errorbar(s%x, s%y, yerr=s%yerr, fmt=s%fmt, color=s%color, label=s%label, capsize=s%capsize, &
                      marker=s%marker, xerr=s%xerr, ecolor=s%ecolor, lw=s%lw, alpha=s%alpha)
    end subroutine

    subroutine draw_stackplot(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s
        !private
        character(:), allocatable :: labels(:), colors(:)

        if (size(s%rows, 2) /= size(s%x)) self%error = lengths('each of rows', size(s%rows, 2), 'x', size(s%x))
        call one_per_row(self, s)
        if (len(self%error) > 0) return
        call pad(s%labels, labels)
        call pad(s%colors, colors)
        call stackplot(s%x, s%rows, labels=labels, colors=colors, alpha=s%alpha)
    end subroutine

    subroutine draw_pie(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s
        !private
        character(:), allocatable :: labels(:), colors(:)

        call same(self, size(s%y), s%explode, 'explode', 'y')
        if (allocated(s%labels)) then
            if (size(s%labels) /= size(s%y)) self%error = lengths('labels', size(s%labels), 'y', size(s%y))
        end if
        if (len(self%error) > 0) return
        call pad(s%labels, labels)
        call pad(s%colors, colors)
        call pie(s%y, labels=labels, cmap=s%cmap, explode=s%explode, startangle=s%startangle, &
                 autopct=s%autopct, colors=colors, edgecolor=s%edgecolor, linewidth=s%lw)
    end subroutine

    subroutine draw_boxplot(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s
        !private
        character(:), allocatable :: labels(:)

        call one_per_row(self, s)
        if (len(self%error) > 0) return
        call pad(s%labels, labels)
        call boxplot(s%rows, labels=labels, width=s%width, color=s%color, vert=s%vert, notch=s%notch, &
                     showmeans=s%showmeans)
    end subroutine

    subroutine draw_violinplot(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s
        !private
        character(:), allocatable :: labels(:)

        call one_per_row(self, s)
        if (len(self%error) > 0) return
        call pad(s%labels, labels)
        call violinplot(s%rows, labels=labels, width=s%width, color=s%color, vert=s%vert, &
                        showmeans=s%showmeans, showmedians=s%showmedians)
    end subroutine

    subroutine draw_imshow(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call good_extent(self, s)
        if (len(self%error) > 0) return
        call imshow(s%grid, cmap=s%cmap, vmin=s%vmin, vmax=s%vmax, extent=s%extent, origin=s%origin, &
                    aspect=s%aspect, norm=s%norm, interpolation=s%interpolation)
        call maybe_colorbar(s)
    end subroutine

    subroutine draw_pcolormesh(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        ! x and y hold the centers of the cells or, one longer, their edges.
        if (size(s%x) < size(s%grid, 2) .or. size(s%x) > size(s%grid, 2) + 1) &
            self%error = lengths('x', size(s%x), 'the columns of grid', size(s%grid, 2))
        if (size(s%y) < size(s%grid, 1) .or. size(s%y) > size(s%grid, 1) + 1) &
            self%error = lengths('y', size(s%y), 'the rows of grid', size(s%grid, 1))
        if (len(self%error) > 0) return
        call pcolormesh(s%x, s%y, s%grid, cmap=s%cmap, vmin=s%vmin, vmax=s%vmax, norm=s%norm)
        call maybe_colorbar(s)
    end subroutine

    subroutine draw_contour(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s
        !private
        integer :: map
        real(dp) :: lo, hi
        logical :: mapped

        call good_extent(self, s)
        if (len(self%error) > 0) return
        ! fplotlib takes the last contour for the source of the colorbar. Lines
        ! of one color have no color map: leave the source as it was, so that
        ! they can be drawn over contourf or an image.
        mapped = panels(current)%has_cmap_src
        map = panels(current)%img_cmap
        lo = panels(current)%img_vmin
        hi = panels(current)%img_vmax
        call contour(s%grid, levels=s%levels, cmap=s%cmap, extent=s%extent, colors=s%color, linewidths=s%lw)
        if (allocated(s%color) .and. mapped) then
            panels(current)%img_cmap = map
            panels(current)%img_vmin = lo
            panels(current)%img_vmax = hi
        end if
        if (on(s%level_labels)) call clabel()
        call maybe_colorbar(s)
    end subroutine

    subroutine draw_contourf(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call good_extent(self, s)
        if (len(self%error) > 0) return
        call contourf(s%grid, levels=s%levels, cmap=s%cmap, extent=s%extent)
        call maybe_colorbar(s)
    end subroutine

    subroutine draw_hist2d(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s
        !private
        integer, allocatable :: bins(:)

        call same(self, size(s%x), s%y, 'y', 'x')
        if (len(self%error) > 0) return
        if (allocated(s%bins)) bins = [s%bins, s%bins]
        call hist2d(s%x, s%y, bins=bins, cmap=s%cmap, vmin=s%vmin, vmax=s%vmax)
        call maybe_colorbar(s)
    end subroutine

    subroutine draw_hexbin(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call same(self, size(s%x), s%y, 'y', 'x')
        if (len(self%error) > 0) return
        call hexbin(s%x, s%y, gridsize=s%bins, cmap=s%cmap)
        call maybe_colorbar(s)
    end subroutine

    subroutine draw_quiver(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s
        !private
        integer :: i, nx, ny

        call good_field(self, s)
        if (len(self%error) > 0) return
        nx = size(s%x)
        ny = size(s%y)
        ! quiver takes one entry per arrow: spell the grid out, row by row.
        call quiver([(s%x, i=1, ny)], [(spread(s%y(i), 1, nx), i=1, ny)], &
                    [(s%u(i, :), i=1, ny)], [(s%v(i, :), i=1, ny)], color=s%color, scale=s%scale, width=s%width)
    end subroutine

    subroutine draw_streamplot(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call good_field(self, s)
        if (len(self%error) > 0) return
        call streamplot(s%x, s%y, s%u, s%v, density=s%spacing, color=s%color, lw=s%lw)
    end subroutine

    subroutine draw_axhline(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        self%error = ''
        call axhline(s%value, color=s%color, linestyle=s%linestyle, lw=s%lw, label=s%label)
    end subroutine

    subroutine draw_axvline(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        self%error = ''
        call axvline(s%value, color=s%color, linestyle=s%linestyle, lw=s%lw, label=s%label)
    end subroutine

    subroutine draw_polar(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call same(self, size(s%x), s%y, 'y', 'x')
        if (len(self%error) > 0) return
        call polar(s%x, s%y, color=s%color, label=s%label, lw=s%lw, linestyle=s%linestyle, marker=s%marker, &
                   alpha=s%alpha)
    end subroutine

    subroutine draw_plot3d(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call same(self, size(s%x), s%y, 'y', 'x')
        call same(self, size(s%x), s%z, 'z', 'x')
        if (len(self%error) > 0) return
        call plot3d(s%x, s%y, s%z, fmt=s%fmt, label=s%label, lw=s%lw, color=s%color, marker=s%marker, &
                    linestyle=s%linestyle, alpha=s%alpha)
    end subroutine

    subroutine draw_scatter3d(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        call same(self, size(s%x), s%y, 'y', 'x')
        call same(self, size(s%x), s%z, 'z', 'x')
        if (len(self%error) > 0) return
        call scatter3d(s%x, s%y, s%z, s=s%size, c=s%color, marker=s%marker, label=s%label, alpha=s%alpha)
    end subroutine

    subroutine draw_surface(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        if (size(s%x) /= size(s%grid, 2)) self%error = lengths('x', size(s%x), 'the columns of grid', size(s%grid, 2))
        if (size(s%y) /= size(s%grid, 1)) self%error = lengths('y', size(s%y), 'the rows of grid', size(s%grid, 1))
        if (len(self%error) > 0) return
        call plot_surface(s%x, s%y, s%grid, color=s%color, alpha=s%alpha, cmap=s%cmap)
    end subroutine

    ! ---- helpers ----------------------------------------------------------------

    !> x, or 0, 1, 2, ... when it is not given.
    function positions(s) result(x)
        type(series_spec_t), intent(in) :: s
        real(dp), allocatable           :: x(:)
        !private
        integer :: i

        if (allocated(s%x)) then
            x = s%x
        else
            x = [(real(i - 1, dp), i=1, size(s%y))]
        end if
    end function

    !> A list of strings as the character array fplotlib takes; unallocated,
    !> and so an absent argument, when the list is.
    subroutine pad(list, res)
        type(string_t), intent(in), optional   :: list(:)
        character(:), allocatable, intent(out) :: res(:)
        !private
        integer :: i, w

        if (.not. present(list)) return
        w = 1
        do i = 1, size(list)
            if (allocated(list(i)%s)) w = max(w, len(list(i)%s))
        end do
        allocate (character(w) :: res(size(list)))
        do i = 1, size(list)
            res(i) = ''
            if (allocated(list(i)%s)) res(i) = list(i)%s
        end do
    end subroutine

    subroutine maybe_colorbar(s)
        type(series_spec_t), intent(in) :: s

        if (wants_colorbar(s)) call colorbar(label=s%colorbar_label)
    end subroutine

    !> colorbar as given; without it, a colorbar_label asks for one.
    logical function wants_colorbar(s)
        type(series_spec_t), intent(in) :: s

        wants_colorbar = allocated(s%colorbar_label)
        if (allocated(s%colorbar)) wants_colorbar = s%colorbar
    end function

    !> Sets the error when values, if given, are not n.
    subroutine same(self, n, values, name, other)
        class(renderer_t), intent(inout) :: self
        integer, intent(in)              :: n
        real(dp), intent(in), optional   :: values(:)
        character(*), intent(in)         :: name, other

        if (.not. present(values)) return
        if (size(values) /= n) self%error = lengths(name, size(values), other, n)
    end subroutine

    subroutine one_per_row(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        if (.not. allocated(s%labels)) return
        if (size(s%labels) /= size(s%rows, 1)) self%error = lengths('labels', size(s%labels), 'rows', size(s%rows, 1))
    end subroutine

    subroutine good_extent(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        if (bad_size(s%extent, 4)) self%error = 'extent: expected [xmin, xmax, ymin, ymax]'
    end subroutine

    !> u and v have a row per y and a column per x.
    subroutine good_field(self, s)
        class(renderer_t), intent(inout) :: self
        type(series_spec_t), intent(in)  :: s

        if (any(shape(s%u) /= [size(s%y), size(s%x)])) &
            self%error = 'u: expected ' // itoa(size(s%y)) // ' rows (size of y) of ' // itoa(size(s%x)) // ' (size of x)'
        if (any(shape(s%v) /= [size(s%y), size(s%x)])) &
            self%error = 'v: expected ' // itoa(size(s%y)) // ' rows (size of y) of ' // itoa(size(s%x)) // ' (size of x)'
    end subroutine

    pure logical function bad_size(values, n)
        real(dp), intent(in), optional :: values(:)
        integer, intent(in)            :: n

        bad_size = .false.
        if (present(values)) bad_size = size(values) /= n
    end function

    pure logical function on(flag)
        logical, intent(in), optional :: flag

        on = .false.
        if (present(flag)) on = flag
    end function

    pure function lengths(a, na, b, nb) result(msg)
        character(*), intent(in)  :: a, b
        integer, intent(in)       :: na, nb
        character(:), allocatable :: msg

        msg = a // ' has ' // itoa(na) // ' values, ' // b // ' has ' // itoa(nb)
    end function

    pure function where_is(i, k) result(s)
        integer, intent(in)       :: i, k
        character(:), allocatable :: s

        s = 'axes.' // itoa(i) // '.series.' // itoa(k) // ': '
    end function

    pure function itoa(i) result(s)
        integer, intent(in)       :: i
        character(:), allocatable :: s
        !private
        character(12) :: buf

        write (buf, '(i0)') i
        s = trim(buf)
    end function

end module
