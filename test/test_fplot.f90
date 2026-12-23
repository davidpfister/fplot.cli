!> Every kind of series drawn from its sample and back through JSON, then the
!> errors a figure can have.
program test_fplot
    use metafor, only: binding_info, bindings
    use json_serializer, only: to_json, from_json, set_path
    use fplot_model, only: figure_spec_t
    use fplot_kinds, only: kinds
    use fplot_renderer, only: renderer_t, draw_figure
    use fplot_samples, only: sample_figure
    implicit none

    type(renderer_t), target :: r
    type(figure_spec_t), target :: fig
    type(binding_info), allocatable :: b(:)
    character(:), allocatable :: msg
    integer :: failed, i, j, stat
    logical :: found

    failed = 0

    ! ---- every kind -------------------------------------------------------------
    b = bindings(r)
    call check('a binding per kind', size(b) == size(kinds), 'their numbers differ')
    do i = 1, size(kinds)
        found = .false.
        do j = 1, size(b)
            if (b(j)%name == 'draw_' // trim(kinds(i)%name) .and. b(j)%callable) found = .true.
        end do
        call check('draw_' // trim(kinds(i)%name) // ' is a binding', found, 'missing')
        call round_trip(trim(kinds(i)%name))
    end do

    ! ---- values -------------------------------------------------------------------
    call read_figure('{"dpi": 1.5e2, "axes": [{"title": "\u03b1 \"q\"", "series": [{"kind": "plot",' // &
                     ' "y": [0.1, null, -2.5e-7, 1e300, 12345.678]}]}]}')
    call check('values read', stat == 0, msg)
    call check('exponent', fig%dpi == 150, 'wrong value')
    call check('unicode escape', fig%axes(1)%title == char(206) // char(177) // ' "q"', fig%axes(1)%title)
    call check('null is a missing sample', fig%axes(1)%series(1)%y(2) /= fig%axes(1)%series(1)%y(2), 'not NaN')
    call check('numbers written', index(to_json(fig), '[0.1, null, -2.5e-7, 1e300, 12345.678]') > 0, to_json(fig))
    call check('unset stays unset', .not. allocated(fig%axes(1)%xlabel), 'xlabel allocated')

    ! ---- --set ---------------------------------------------------------------------
    fig = sample_figure('bar')
    call set_path(fig, 'axes.1.title', 'a = b | #c', stat, msg)
    call check('set a string', stat == 0 .and. fig%axes(1)%title == 'a = b | #c', msg)
    call set_path(fig, 'axes.1.series.1.y', '[1, 2, 3, 4]', stat, msg)
    call check('set an array', stat == 0 .and. all(fig%axes(1)%series(1)%y == [1, 2, 3, 4]), msg)
    call set_path(fig, 'axes.1.series.1.categories.2', 'lime', stat, msg)
    call check('set a string of a list', stat == 0 .and. fig%axes(1)%series(1)%categories(2)%s == 'lime', msg)
    call set_path(fig, 'axes.2.title', 'x', stat, msg)
    call refused('no such panel', 'axes: no element "2"')
    call set_path(fig, 'axes.1.series.1.alpha', 'half', stat, msg)
    call refused('not a number', 'axes.1.series.1.alpha')

    ! ---- errors ----------------------------------------------------------------------
    call read_figure('{"axes": [{"series": [{"kind": "plot", "colour": "red"}]}]}')
    call refused('unknown field', 'axes.1.series.1.colour: unknown field, did you mean "color"?')
    call read_figure('{"axes": [{"series": [{"kind": "plot", "y": [1, "2"]}]}]}')
    call refused('string in numbers', 'axes.1.series.1.y.2: expected a number, got "2"')
    call read_figure('{"axes": [{"series": [{"kind": "imshow", "grid": [[1, 2], [3]]}]}]}')
    call refused('ragged grid', 'axes.1.series.1.grid.2: expected 2 numbers')
    call read_figure('{"axes": [{"title": 5}]}')
    call refused('number for a string', 'axes.1.title: expected a string, got 5')
    call read_figure('{"nrows": 1.5}')
    call refused('real for an integer', 'nrows: expected an integer')
    call read_figure('{"axes": [' // new_line('a') // '  {"title" "x"}]}')
    call refused('syntax', 'expected ":" at line 2, column 12')
    call read_figure('{"dpi": 01}')
    call refused('number syntax', 'bad number')
    call draws('{}', 'no axes')
    call draws('{"axes": [{"series": [{"kind": "plto", "y": [1]}]}]}', 'unknown kind')
    call draws('{"axes": [{"series": [{"kind": "plot"}]}]}', 'needs y')
    call draws('{"axes": [{"series": [{"kind": "bar", "y": [1], "bins": 3}]}]}', 'bins does not apply')
    call draws('{"axes": [{"series": [{"kind": "plot", "x": [1, 2], "y": [1]}]}]}', 'x has 2 values, y has 1')
    call draws('{"axes": [{"series": [{"kind": "axhline", "value": 1, "color": "redd"}]}]}', &
               'axes.1.series.1: color: unknown color "redd"')
    call draws('{"axes": [{"series": [{"kind": "pie", "y": [1, 2], "colors": ["C1", "#12"]}]}]}', 'unknown color "#12"')
    call draws('{"axes": [{"series": [{"kind": "imshow", "grid": [[1, 2], [3, 4]], "colorbar": true},' // &
               ' {"kind": "contour", "grid": [[1, 2], [3, 4]]}]}]}', 'axes.1.series.2: a colorbar')
    call read_figure('{"axes": [{"series": [{"kind": "contourf", "grid": [[1, 2], [3, 4]], "colorbar": true},' // &
                     ' {"kind": "contour", "grid": [[1, 2], [3, 4]], "color": "0.2"}]}]}')
    call draw_figure(fig, msg)
    call check('one-color lines over contourf', len(msg) == 0, msg)
    call draws('{"axes": [{"twinx": true}]}', 'twinx')
    call draws('{"ncols": 1, "nrows": 1, "axes": [{}, {}]}', 'axes.2: panel 2 is outside the 1 x 1 grid')

    if (failed > 0) then
        print '(i0,a)', failed, ' checks failed'
        error stop 1
    end if
    print '(a)', 'all checks passed'

contains

    !> sample -> JSON -> figure -> the same JSON, and the figure can be drawn.
    subroutine round_trip(kind)
        character(*), intent(in) :: kind
        !private
        character(:), allocatable :: text

        fig = sample_figure(kind)
        text = to_json(fig)
        call read_figure(text)
        call check(kind // ' read back', stat == 0, msg)
        call check(kind // ' round trip', to_json(fig) == text, 'texts differ')
        call draw_figure(fig, msg)
        call check(kind // ' drawn', len(msg) == 0, msg)
    end subroutine

    subroutine read_figure(text)
        character(*), intent(in) :: text
        !private
        type(figure_spec_t) :: empty

        fig = empty
        call from_json(text, fig, stat, msg)
    end subroutine

    subroutine check(what, cond, why)
        character(*), intent(in) :: what, why
        logical, intent(in)      :: cond

        if (cond) return
        print '(a)', '[FAILED] ' // what // ': ' // why
        failed = failed + 1
    end subroutine

    !> The last call must have failed with a message holding text.
    subroutine refused(what, text)
        character(*), intent(in) :: what, text

        call check(what, stat /= 0 .and. index(msg, text) > 0, 'got "' // msg // '"')
    end subroutine

    !> A figure that reads but must not draw.
    subroutine draws(json, text)
        character(*), intent(in) :: json, text

        call read_figure(json)
        call check('reads ' // json, stat == 0, msg)
        call draw_figure(fig, msg)
        call check(json, index(msg, text) > 0, 'got "' // msg // '"')
    end subroutine

end program
