!> fplot: draws figures described in JSON with fplotlib.
!>
!> The program is written with the macros of app.inc (davidpfister/fortiche):
!> console, main and endmain. The reading and writing of JSON and the calls of
!> the drawing procedures go through the reflection of metafor.
#include <app.inc>
console(fplot)
    main(args)
        character(:), allocatable :: command

        if (size(args) == 0) then
            call print_usage()
            call app%shutdown(1)
        end if
        command = args(1)%chars
        select case (command)
        case ('render')
            call app%shutdown(run_render(args(2:)))
        case ('check')
            call app%shutdown(run_check(args(2:)))
        case ('dump')
            call app%shutdown(run_dump(args(2:)))
        case ('new')
            call app%shutdown(run_new(args(2:)))
        case ('kinds')
            call app%shutdown(run_kinds())
        case ('fields')
            call app%shutdown(run_fields(args(2:)))
        case ('help', '-h', '--help')
            call print_usage()
            call app%shutdown(0)
        case ('version', '--version')
            print '(a)', 'fplot 0.1.0'
            call app%shutdown(0)
        case default
            call complain('unknown command "' // command // '" (run "fplot help")')
            call app%shutdown(1)
        end select
    endmain

    ! ---- commands: each returns the exit status ---------------------------------

    !> fplot render FILE [-o OUT] [--set PATH=VALUE]... [--quiet]
    integer function run_render(args) result(code)
        use fplot_model, only: figure_spec_t
        use fplot_renderer, only: draw_figure, save_figure
        use fplot_commands, only: output_name, is_format
        type(argument), intent(in) :: args(:)
        !private
        type(figure_spec_t), target :: fig
        character(:), allocatable :: file, output, msg
        logical :: quiet, unused

        code = 1
        if (.not. read_options('render', args, file, output, quiet, unused, fig)) return
        output = output_name(output, file, fig)
        if (len(output) == 0) then
            call complain('no output file: use -o, or "output" in the figure')
            return
        end if
        if (.not. is_format(output)) then
            call complain(output // ': expected a name ending in .svg, .png, .pdf or .eps')
            return
        end if
        call draw_figure(fig, msg)
        if (len(msg) > 0) then
            call complain(shown(file) // ': ' // msg)
            return
        end if
        call save_figure(fig, output, msg)
        if (len(msg) > 0) then
            call complain(msg)
            code = 2
            return
        end if
        if (.not. quiet) print '(a)', output
        code = 0
    end function

    !> fplot check FILE [--set PATH=VALUE]...
    integer function run_check(args) result(code)
        use fplot_model, only: figure_spec_t
        use fplot_renderer, only: draw_figure
        type(argument), intent(in) :: args(:)
        !private
        type(figure_spec_t), target :: fig
        character(:), allocatable :: file, output, msg
        logical :: quiet, unused

        code = 1
        if (.not. read_options('check', args, file, output, quiet, unused, fig)) return
        ! Drawing builds the figure in memory: it checks sizes and writes nothing.
        call draw_figure(fig, msg)
        if (len(msg) > 0) then
            call complain(shown(file) // ': ' // msg)
            return
        end if
        if (.not. quiet) print '(a)', shown(file) // ': ok'
        code = 0
    end function

    !> fplot dump FILE [--all] [--set PATH=VALUE]...
    integer function run_dump(args) result(code)
        use fplot_model, only: figure_spec_t
        use json_serializer, only: to_json
        type(argument), intent(in) :: args(:)
        !private
        type(figure_spec_t), target :: fig
        character(:), allocatable :: file, output
        logical :: quiet, everything

        code = 1
        if (.not. read_options('dump', args, file, output, quiet, everything, fig)) return
        write (*, '(a)', advance='no') to_json(fig, nulls=everything)
        code = 0
    end function

    !> fplot new [KIND]
    integer function run_new(args) result(code)
        use fplot_model, only: figure_spec_t
        use fplot_kinds, only: find_kind
        use fplot_samples, only: sample_figure
        use json_serializer, only: to_json
        type(argument), intent(in) :: args(:)
        !private
        type(figure_spec_t), target :: fig
        character(:), allocatable :: kind

        code = 1
        kind = 'plot'
        if (size(args) > 0) kind = args(1)%chars
        if (size(args) > 1 .or. find_kind(kind) == 0) then
            call complain('new: expected one kind of series (run "fplot kinds")')
            return
        end if
        fig = sample_figure(kind)
        write (*, '(a)', advance='no') to_json(fig)
        code = 0
    end function

    integer function run_kinds() result(code)
        use fplot_commands, only: print_kinds

        call print_kinds()
        code = 0
    end function

    !> fplot fields figure|axes|text|KIND
    integer function run_fields(args) result(code)
        use fplot_commands, only: print_fields
        type(argument), intent(in) :: args(:)
        !private
        character(:), allocatable :: msg

        code = 1
        if (size(args) /= 1) then
            call complain('fields: expected figure, axes, text or a kind of series')
            return
        end if
        call print_fields(args(1)%chars, msg)
        if (len(msg) > 0) then
            call complain('fields: ' // msg)
            return
        end if
        code = 0
    end function

    ! ---- the command line -----------------------------------------------------------

    !> Reads the arguments of a command that takes a figure, loads it and
    !! applies --set, in order. .false. when something is wrong, once said.
    logical function read_options(command, args, file, output, quiet, everything, fig) result(ok)
        use fplot_model, only: figure_spec_t
        use fplot_commands, only: load_figure
        use json_serializer, only: set_path, SERIAL_OK
        character(*), intent(in)                 :: command
        type(argument), intent(in)               :: args(:)
        character(:), allocatable, intent(out)   :: file, output
        logical, intent(out)                     :: quiet, everything
        type(figure_spec_t), intent(out), target :: fig
        !private
        character(:), allocatable :: arg, msg
        integer :: i, p, stat, sets(size(args)), nsets

        ok = .false.
        file = ''
        output = ''
        quiet = .false.
        everything = .false.
        nsets = 0
        i = 1
        do while (i <= size(args))
            arg = args(i)%chars
            select case (arg)
            case ('-o', '--output', '--set')
                if (i == size(args)) then
                    call complain(arg // ' needs a value')
                    return
                end if
                i = i + 1
                if (arg == '--set') then
                    nsets = nsets + 1
                    sets(nsets) = i
                else if (command == 'render') then
                    output = args(i)%chars
                else
                    call complain(command // ': unknown option ' // arg)
                    return
                end if
            case ('-q', '--quiet')
                quiet = .true.
            case default
                if (arg == '--all' .and. command == 'dump') then
                    everything = .true.
                else if (index(arg, '-') == 1 .and. len(arg) > 1) then
                    call complain(command // ': unknown option ' // arg)
                    return
                else if (len(file) > 0) then
                    call complain(command // ': one figure at a time, got also "' // arg // '"')
                    return
                else
                    file = arg
                end if
            end select
            i = i + 1
        end do
        if (len(file) == 0) then
            call complain(command // ': which figure? Give a JSON file, or - for standard input')
            return
        end if

        call load_figure(file, fig, msg)
        if (len(msg) > 0) then
            call complain(shown(file) // ': ' // msg)
            return
        end if
        do i = 1, nsets
            arg = args(sets(i))%chars
            p = index(arg, '=')
            if (p < 2) then
                call complain('--set ' // arg // ': expected PATH=VALUE')
                return
            end if
            call set_path(fig, arg(:p - 1), arg(p + 1:), stat, msg)
            if (stat /= SERIAL_OK) then
                call complain('--set ' // msg)
                return
            end if
        end do
        ok = .true.
    end function

    function shown(file) result(name)
        character(*), intent(in)  :: file
        character(:), allocatable :: name

        name = file
        if (file == '-') name = 'standard input'
    end function

    subroutine complain(message)
        use, intrinsic :: iso_fortran_env, only: error_unit
        character(*), intent(in) :: message

        write (error_unit, '(a)') 'fplot: ' // message
    end subroutine

    subroutine print_usage()
        print '(a)', &
            'fplot: draws figures described in JSON, with fplotlib', &
            '', &
            '  fplot render FILE [-o OUT] [--set PATH=VALUE]... [--quiet]', &
            '                        draw FILE; OUT ends in .svg, .png, .pdf or .eps', &
            '  fplot check FILE      check a figure, write nothing', &
            '  fplot dump FILE [--all]', &
            '                        print the figure as read; --all shows unset fields as null', &
            '  fplot new [KIND]      print a figure to start from', &
            '  fplot kinds           list the kinds of series', &
            '  fplot fields WHAT     list the fields of figure, axes, text or a kind', &
            '', &
            'FILE is - for standard input. Without -o, the figure''s "output" is used, then', &
            'FILE with .svg. render, check and dump take --set, repeated at will:', &
            '', &
            '  fplot render wave.json -o wave.pdf --set axes.1.series.2.color=tab:red', &
            '', &
            'Exit status: 0 done, 1 wrong arguments or figure, 2 output not written.'
    end subroutine
end
