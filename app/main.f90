!> fplot FIGURE.json OUTPUT: draws a figure of fplotlib saved as JSON.
#include <app.inc>
console(fplot)
    main(args)
        use, intrinsic :: iso_fortran_env, only: error_unit
        use fplotlib, only: savefig
        use fplot_json, only: load_json, save_json
        character(:), allocatable :: msg

        if (size(args) /= 2) then
            write (error_unit, '(a)') 'usage: fplot FIGURE.json OUTPUT.(svg|png|pdf|eps|json)'
            call app%shutdown(1)
        end if
        associate (input => args(1)%chars, output => args(2)%chars)
            call load_json(input, msg)
            if (len(msg) > 0) then
                write (error_unit, '(a)') 'fplot: ' // input // ': ' // msg
                call app%shutdown(1)
            end if
            if (index(output, '.json', back=.true.) == max(len(output) - 4, 1)) then
                call save_json(output)
            else
                call savefig(output)
            end if
        end associate
    endmain
end
