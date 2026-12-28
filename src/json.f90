!> @file
!! @defgroup group_json Figures
!! Saves the current figure of fplotlib as JSON, and loads it back.
!!
!! The JSON is `figure_t` of `fplotlib_state`, the type in which
!! [fplotlib](https://github.com/fortran-lang/fplotlib) parks a figure, written by the
!! @link fplot_serializer fplot_serializer @endlink module, with the @link fplot_style style
!! @endlink in use. There is no other model: the names and the values in the file are those of
!! fplotlib.
!!
!! @section json_examples Examples
!!
!! 1. Saving a figure:
!! @code{.f90}
!! use fplotlib
!! use fplot_json, only: save_json
!!
!! call plot(x, y, label='data')
!! call legend()
!! call save_json('fig.json')
!! ...
!! @endcode
!!
!! 2. Drawing it from another program:
!! @code{.f90}
!! use fplotlib
!! use fplot_json, only: load_json
!! character(:), allocatable :: errmsg
!!
!! call load_json('fig.json', errmsg)
!! if (len(errmsg) == 0) call savefig('fig.pdf')
!! ...
!! @endcode
!!
!! @section json_remarks Remarks
!! - fplotlib has one style for all the figures: `load_json` replaces the current one, with the
!!   default style if the file has none.
module fplot_json
    use fplotlib, only: dp, figure, gcf
    use fplotlib_state, only: axes_t, series_t, figs, fig_initialized, SERIES_FILL, SERIES_PIE, SERIES_QUIVER, &
            SERIES_ARROWHEAD, SERIES_LINE3D, SERIES_SCATTER3D, SERIES_SURFACE, SERIES_TRISURF, SERIES_BAR3D, SERIES_STREAM
    use fplot_serializer, only: to_json, from_json
    use fplot_style, only: styled_figure_t, get_style, set_style

    implicit none; private

    public :: save_json, &
              load_json

contains

    !> Saves the current figure of fplotlib, and the current style.
    !!
    !! Components that have their default value are left out.
    !!
    !! @param[in] filepath  File to write, replaced if it exists
    !! @param[out] errmsg   Optional; empty, or the reason why the file was not written. Without
    !!                      it, such an error stops the program.
    !!
    !! @ingroup group_json
    subroutine save_json(filepath, errmsg)
        character(*), intent(in)                          :: filepath
        character(:), allocatable, intent(out), optional  :: errmsg
        !private
        type(styled_figure_t), target :: fig
        character(256) :: message
        integer :: i, stat, unit

        call figure(num=gcf())  ! fplotlib parks the current figure in figs
        fig%figure_t = figs(gcf())
        fig%style = get_style()
        fig%ax = fig%ax(:fig%n_ax)
        do i = 1, fig%n_ax
            call trim_axes(fig%ax(i))
        end do
        message = ''
        open(newunit=unit, file=filepath, access='stream', status='replace', action='write', iostat=stat, iomsg=message)
        if (stat == 0) then
            write(unit, iostat=stat, iomsg=message) to_json(fig)
            close(unit)
        end if
        if (present(errmsg)) then
            errmsg = ''
            if (stat /= 0) errmsg = trim(message)
        else if (stat /= 0) then
            error stop 'save_json: cannot write the file'
        end if
    end subroutine

    !> Loads a figure and its style, which become the current ones of fplotlib.
    !!
    !! What the file does not give has its default value. The numbers of axes, series, points,
    !! texts and contours may be left out: they are those of the arrays.
    !!
    !! @param[in] filepath  JSON file
    !! @param[out] errmsg   Empty, or the reason why the figure was not loaded
    !!
    !! @ingroup group_json
    subroutine load_json(filepath, errmsg)
        character(*), intent(in)                :: filepath
        character(:), allocatable, intent(out)  :: errmsg
        !private
        type(styled_figure_t), target :: fig
        character(:), allocatable :: text
        integer :: i, num, stat, unit, length

        open(newunit=unit, file=filepath, access='stream', status='old', action='read', iostat=stat)
        if (stat /= 0) then
            errmsg = 'cannot open the file'
            return
        end if
        inquire(unit=unit, size=length)
        allocate(character(length) :: text)
        read(unit) text
        close(unit)

        call figure()  ! a new figure, for the values that are not in the file
        num = gcf()
        call figure(num=num)
        fig%figure_t = figs(num)
        call from_json(text, fig, errmsg)
        if (len(errmsg) > 0) return
        if (.not. allocated(fig%ax)) allocate(fig%ax(0))
        fig%n_ax = size(fig%ax)
        fig%cur_i = min(max(fig%cur_i, 1), fig%n_ax)
        do i = 1, fig%n_ax
            call count_axes(fig%ax(i))
            call check_axes(fig%ax(i), i, errmsg)
            if (len(errmsg) > 0) return
        end do
        figs(num) = fig%figure_t
        call set_style(fig%style)

        fig_initialized = .false.  ! so that fplotlib does not park the new figure over it
        call figure(num=num)
    end subroutine

    !> Removes the spare elements of the arrays, and clears those of the arrays of fixed size.
    subroutine trim_axes(ax)
        type(axes_t), intent(inout) :: ax

        if (allocated(ax%series)) ax%series = ax%series(:ax%n_series)
        if (allocated(ax%texts)) ax%texts = ax%texts(:ax%n_texts)
        if (allocated(ax%textboxes)) ax%textboxes = ax%textboxes(:ax%n_textboxes)
        if (allocated(ax%contours)) ax%contours = ax%contours(:ax%n_contours)
        ax%xtick_pos(ax%n_xticks + 1:) = 0
        ax%ytick_pos(ax%n_yticks + 1:) = 0
        ax%xminor_pos(ax%n_xminor + 1:) = 0
        ax%yminor_pos(ax%n_yminor + 1:) = 0
        ax%xtick_lab(merge(ax%n_xticks, 0, ax%xtick_labeled) + 1:) = ''
        ax%ytick_lab(merge(ax%n_yticks, 0, ax%ytick_labeled) + 1:) = ''
    end subroutine

    !> Sets the numbers of elements from the size of the arrays.
    subroutine count_axes(ax)
        type(axes_t), intent(inout) :: ax
        !private
        integer :: i

        if (allocated(ax%texts)) ax%n_texts = size(ax%texts)
        if (allocated(ax%textboxes)) ax%n_textboxes = size(ax%textboxes)
        if (allocated(ax%contours)) ax%n_contours = size(ax%contours)
        if (.not. allocated(ax%series)) return
        ax%n_series = size(ax%series)
        do i = 1, ax%n_series
            if (ax%series(i)%kind == SERIES_SURFACE) cycle  ! its points are those of zg
            if (ax%series(i)%n == 0 .and. allocated(ax%series(i)%x)) ax%series(i)%n = size(ax%series(i)%x)
        end do
    end subroutine

    !> Checks that the arrays of the series have an element for each point: fplotlib reads them
    !! without looking at their size.
    subroutine check_axes(ax, num, errmsg)
        type(axes_t), intent(in)                    :: ax
        integer, intent(in)                         :: num
        character(:), allocatable, intent(inout)    :: errmsg
        !private
        character(64) :: position
        integer :: i

        if (.not. allocated(ax%series)) return
        do i = 1, size(ax%series)
            call check_series(ax%series(i), errmsg)
            if (len(errmsg) == 0) cycle
            write(position, '("series ",I0," of axes ",I0,": ")') i, num
            errmsg = trim(position)//' '//errmsg
            return
        end do
    end subroutine

    subroutine check_series(s, errmsg)
        type(series_t), intent(in)                  :: s
        character(:), allocatable, intent(inout)    :: errmsg
        !private
        integer :: n

        if (s%kind == SERIES_SURFACE) then
            if (.not. allocated(s%zg)) then
                errmsg = '"zg" is missing'
                return
            end if
            call check_size('x', length(s%x), size(s%zg, 2), .true., errmsg)
            call check_size('y', length(s%y), size(s%zg, 1), .true., errmsg)
            return
        end if

        n = s%n
        call check_size('x', length(s%x), n, .true., errmsg)
        call check_size('y', length(s%y), n, .true., errmsg)
        call check_size('y2', length(s%y2), n, s%kind == SERIES_FILL, errmsg)
        call check_size('eylo', length(s%eylo), n, .false., errmsg)
        call check_size('eyhi', length(s%eyhi), n, .false., errmsg)
        call check_size('exlo', length(s%exlo), n, .false., errmsg)
        call check_size('exhi', length(s%exhi), n, .false., errmsg)
        call check_size('bwidth', length(s%bwidth), n, .false., errmsg)
        call check_size('pexp', length(s%pexp), n, .false., errmsg)
        call check_size('qu', length(s%qu), n, any(s%kind == [SERIES_QUIVER, SERIES_ARROWHEAD]), errmsg)
        call check_size('qv', length(s%qv), n, any(s%kind == [SERIES_QUIVER, SERIES_ARROWHEAD]), errmsg)
        call check_size('z', length(s%z), n, &
                any(s%kind == [SERIES_LINE3D, SERIES_SCATTER3D, SERIES_TRISURF, SERIES_BAR3D]), errmsg)
        call check_size('z2', length(s%z2), n, s%kind == SERIES_BAR3D, errmsg)
        ! A streamline has a width and a color for each segment, not for each point
        if (s%kind == SERIES_STREAM) n = n - 1
        call check_size('psize', length(s%psize), n, .false., errmsg)
        if (allocated(s%pcolor)) then
            call check_size('pcolor', size(s%pcolor), n, .true., errmsg)
        else
            call check_size('pcolor', -1, n, s%kind == SERIES_PIE, errmsg)
        end if
    end subroutine

    !> The size of an array, or -1 if it is not allocated.
    integer function length(array) result(res)
        real(dp), allocatable, intent(in) :: array(:)

        res = -1
        if (allocated(array)) res = size(array)
    end function

    !> Sets `errmsg`, unless there is an error already, if an array is shorter than `expected`.
    subroutine check_size(name, actual, expected, required, errmsg)
        character(*), intent(in)                    :: name
        integer, intent(in)                         :: actual, expected
        logical, intent(in)                         :: required
        character(:), allocatable, intent(inout)    :: errmsg
        !private
        character(64) :: sizes

        if (len(errmsg) > 0 .or. max(actual, 0) >= expected) return
        if (actual < 0) then
            if (required) errmsg = '"'//name//'" is missing'
            return
        end if
        write(sizes, '(I0," elements instead of ",I0)') actual, expected
        errmsg = '"'//name//'" has '//trim(sizes)
    end subroutine

end module
