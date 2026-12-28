!> @brief Command-line driver of fplot
!! Draws a figure of fplotlib that was saved as JSON (see @ref fplot_json).
!!
!! Supported command-line options:
!! - `-o outfile`  -> specify the output file; its extension gives the format
!! - `-v`          -> print version and exit
!! - `-h`, `-?`    -> display help message and exit
!!
!! <h2  class="groupheader">Examples</h2>
!!
!! 1. Draw a figure:
!!    $ fplot fig.json -o fig.pdf
!!
!! 2. Write the JSON again, without the default values:
!!    $ fplot fig.json -o clean.json
#include <app.inc>
console(main)
    main(args)
        use, intrinsic :: iso_fortran_env, only: stderr => error_unit
        use fplotlib, only: savefig, status_t
        use fplot_json, only: load_json, save_json

        character(:), allocatable :: infile, outfile, errmsg
        type(status_t) :: status
        integer :: i

        i = 1
        do while (i <= size(args))
            select case (args(i)%chars)
            case ('-v', '--version')
                write(*, '(*(A,/))') 'Version:          0.3.0', &
                                     'Description:      Draws fplotlib figures saved as JSON', &
                                     'Copyright (C):    2026 davidpfister', &
                                     'License:          MIT'
                stop 0, quiet = .true.
            case ('-h', '-?', '--help')
                write(*, '(*(A,/))') 'Usage: fplot <figure.json> -o <file>', &
                                     '', &
                                     '-o, --output          Output file path with name and extension', &
                                     '                      (svg, png, pdf, eps, or json).', &
                                     '-h, -?, --help        Display this help.', &
                                     '-v, --version         Display the version of the program.'
                stop 0, quiet = .true.
            case ('-o', '--output')
                if (i == size(args)) then
                    write(stderr, '(A)') 'fplot: error: missing file name after '//args(i)%chars
                    stop 1, quiet = .true.
                end if
                i = i + 1
                outfile = args(i)%chars
            case default
                if (index(args(i)%chars, '-') == 1) then
                    write(stderr, '(A)') 'fplot: error: unknown option '//args(i)%chars
                    stop 1, quiet = .true.
                end if
                if (allocated(infile)) then
                    write(stderr, '(A)') 'fplot: error: input file specified more than once'
                    stop 1, quiet = .true.
                end if
                infile = args(i)%chars
            end select
            i = i + 1
        end do
        if (.not. allocated(infile) .or. .not. allocated(outfile)) then
            write(stderr, '(A)') 'fplot: error: an input file and an output file (-o) are needed; see fplot -h'
            stop 1, quiet = .true.
        end if

        call load_json(infile, errmsg)
        if (len(errmsg) > 0) then
            write(stderr, '(A)') 'fplot: error: '//infile//': '//errmsg
            stop 1, quiet = .true.
        end if
        i = index(outfile, '.', back=.true.)
        if (outfile(max(i, 1):) == '.json') then
            call save_json(outfile, errmsg)
        else
            call savefig(outfile, status=status)
            if (.not. status%ok()) errmsg = trim(status%message)
        end if
        if (len(errmsg) > 0) then
            write(stderr, '(A)') 'fplot: error: '//outfile//': '//errmsg
            stop 1, quiet = .true.
        end if
    endmain
end
