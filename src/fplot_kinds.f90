!> The kinds of series: which components of series_spec_t each one needs and
!> takes. A component set for a kind that does not take it is an error rather
!> than silently ignored.
module fplot_kinds
    use metafor, only: field_info, value_t, fields, get, META_OK
    use fplotlib_colors, only: color_from_name
    use fplot_model, only: series_spec_t, string_t
    implicit none
    private
    public :: kind_t, kinds, find_kind, check_series, check_colors, is_mapped, has_word

    !> needs and takes are component names separated by blanks.
    type :: kind_t
        character(16) :: name = ''
        character(24) :: needs = ''
        character(240) :: takes = ''
        character(64) :: about = ''
    end type

    character(*), parameter :: MAP = ' cmap vmin vmax colorbar colorbar_label'

    type(kind_t), parameter :: kinds(*) = [ &
        kind_t('plot', 'y', 'x categories fmt label color lw linestyle marker markersize alpha', &
               'line through points'), &
        kind_t('scatter', 'x y', 'label color marker size sizes alpha cvals edgecolor lw' // MAP, &
               'markers, sized and colored by value if asked'), &
        kind_t('bar', 'y', 'x categories label color colors edgecolor lw hatch width alpha bottom yerr ecolor capsize', &
               'vertical bars'), &
        kind_t('barh', 'y', 'x categories label color colors edgecolor lw hatch width alpha left', &
               'horizontal bars (y: their lengths, x: their positions)'), &
        kind_t('hist', 'x', 'label color alpha bins bin_edges density cumulative histtype orientation', &
               'histogram of x'), &
        kind_t('step', 'x y', 'label color lw linestyle alpha where', 'staircase line'), &
        kind_t('stem', 'x y', 'label color alpha', 'a stalk to each point'), &
        kind_t('fill_between', 'x y', 'y2 label color alpha hatch edgecolor', 'band between y and y2 (default 0)'), &
        kind_t('errorbar', 'x y', 'yerr xerr fmt label color marker ecolor lw capsize alpha', 'points with error bars'), &
        kind_t('stackplot', 'x rows', 'labels colors alpha', 'layers on top of each other, one per row'), &
        kind_t('pie', 'y', 'labels colors cmap explode startangle autopct edgecolor lw', 'pie chart of y'), &
        kind_t('boxplot', 'rows', 'labels color width vert notch showmeans', 'box plots, one per row'), &
        kind_t('violinplot', 'rows', 'labels color width vert showmeans showmedians', 'violin plots, one per row'), &
        kind_t('imshow', 'grid', 'norm extent origin aspect interpolation' // MAP, 'image of a matrix'), &
        kind_t('pcolormesh', 'x y grid', 'norm' // MAP, 'colored cells over x and y'), &
        kind_t('contour', 'grid', 'levels level_labels extent color lw cmap colorbar colorbar_label', 'level lines'), &
        kind_t('contourf', 'grid', 'levels extent cmap colorbar colorbar_label', 'filled level bands'), &
        kind_t('hist2d', 'x y', 'bins' // MAP, 'points counted in square bins'), &
        kind_t('hexbin', 'x y', 'bins cmap colorbar colorbar_label', 'points counted in hexagons'), &
        kind_t('quiver', 'x y u v', 'color scale width', 'arrows on the grid x, y'), &
        kind_t('streamplot', 'x y u v', 'color lw spacing', 'streamlines on the grid x, y (spacing: density)'), &
        kind_t('axhline', 'value', 'label color lw linestyle', 'horizontal line across the panel'), &
        kind_t('axvline', 'value', 'label color lw linestyle', 'vertical line across the panel'), &
        kind_t('polar', 'x y', 'label color lw linestyle marker alpha', 'polar line (x: angle in radians, y: radius)'), &
        kind_t('plot3d', 'x y z', 'fmt label color lw linestyle marker alpha', 'line in space'), &
        kind_t('scatter3d', 'x y z', 'label color marker size alpha', 'markers in space'), &
        kind_t('surface', 'x y grid', 'color cmap alpha', 'surface over x and y')]

contains

    !> The index of a kind, 0 when there is none of that name.
    pure integer function find_kind(name) result(k)
        character(*), intent(in) :: name

        do k = size(kinds), 1, -1
            if (kinds(k)%name == name) return
        end do
    end function

    pure logical function has_word(list, word)
        character(*), intent(in) :: list, word

        has_word = index(' ' // list // ' ', ' ' // word // ' ') > 0
    end function

    !> msg is '' when s sets what its kind needs and nothing it does not take.
    subroutine check_series(s, msg)
        type(series_spec_t), intent(in), target :: s
        character(:), allocatable, intent(out)  :: msg
        !private
        type(field_info), allocatable :: f(:)
        type(value_t) :: v
        integer :: i, k, st

        msg = ''
        if (.not. allocated(s%kind)) then
            msg = 'kind is missing'
            return
        end if
        k = find_kind(s%kind)
        if (k == 0) then
            msg = 'unknown kind "' // s%kind // '" (run "fplot kinds" for the list)'
            return
        end if
        f = fields(s)
        do i = 1, size(f)
            if (f(i)%name == 'kind') cycle
            v = get(s, i, st)
            if (st == META_OK) then
                if (has_word(kinds(k)%needs, f(i)%name)) cycle
                if (has_word(kinds(k)%takes, f(i)%name)) cycle
                msg = f(i)%name // ' does not apply to kind "' // s%kind // '"'
                return
            else if (has_word(kinds(k)%needs, f(i)%name)) then
                msg = 'kind "' // s%kind // '" needs ' // f(i)%name
                return
            end if
        end do
    end subroutine

    !> Whether s is drawn with a color map, and so can have a colorbar.
    pure logical function is_mapped(s)
        type(series_spec_t), intent(in) :: s

        select case (s%kind)
        case ('imshow', 'pcolormesh', 'contourf', 'hist2d', 'hexbin'); is_mapped = .true.
        case ('contour'); is_mapped = .not. allocated(s%color)
        case ('scatter'); is_mapped = allocated(s%cvals)
        case default; is_mapped = .false.
        end select
    end function

    !> msg names the first color of obj that is not one, '' when all are:
    !! fplotlib would draw it in a default color without a word. The colors
    !! are the fields of obj whose name ends in color or colors.
    subroutine check_colors(obj, msg)
        class(*), intent(in), target           :: obj
        character(:), allocatable, intent(out) :: msg
        !private
        type(field_info), allocatable :: f(:)
        type(value_t) :: v
        integer :: i, k, st

        msg = ''
        f = fields(obj)
        do i = 1, size(f)
            if (index(f(i)%name // ' ', 'color ') + index(f(i)%name // ' ', 'colors ') == 0) cycle
            v = get(obj, i, st)
            if (st /= META_OK) cycle
            if (v%rank == 0) then
                select type (c => v%scalar)
                type is (character(*))
                    if (.not. is_color(c)) msg = f(i)%name // ': unknown color "' // c // '"'
                end select
            else if (v%rank == 1) then
                select type (c => v%r1)
                type is (string_t)
                    do k = 1, size(c)
                        if (.not. is_color(c(k)%s)) msg = f(i)%name // ': unknown color "' // c(k)%s // '"'
                    end do
                end select
            end if
            if (len(msg) > 0) return
        end do
    end subroutine

    !> The spellings fplotlib knows: a name, a letter of bgrcmykw, C0, C1, ...,
    !! #rgb, #rrggbb, #rrggbbaa, a gray from 0 to 1, or none.
    logical function is_color(c)
        character(*), intent(in) :: c
        !private
        real :: gray
        integer :: ios

        is_color = .false.
        if (len(c) == 0) return
        if (c(1:1) == '#') then
            is_color = any(len(c) == [4, 7, 9]) .and. verify(c(2:), '0123456789abcdefABCDEF') == 0
        else if (len(c) > 1 .and. c(1:1) == 'C' .and. verify(c(2:), '0123456789') == 0) then
            is_color = .true.
        else if (len(c) == 1 .and. index('bgrcmykw', c(1:1)) > 0) then
            is_color = .true.
        else if (verify(c, '0123456789.') == 0) then
            read (c, *, iostat=ios) gray
            if (ios == 0) is_color = gray >= 0 .and. gray <= 1
        else
            is_color = c == 'none' .or. len_trim(color_from_name(c)) > 0
        end if
    end function

end module
