!> Draws a figure as any fplotlib program does, and saves it as JSON:
!>
!>    fpm run --example save_figure --profile release
!>    fpm run --profile release -- examples/wave.json wave.pdf
program save_figure
    use fplotlib
    use fplot_json, only: save_json
    implicit none
    real(dp) :: x(61)
    integer :: i

    x = [(0.1_dp * i, i=0, 60)]
    call plot(x, sin(x), label='$\sin x$')
    call plot(x, cos(x), '--', label='$\cos x$')
    call title('Two waves')
    call xlabel('x')
    call grid(.true.)
    call legend()
    call save_json('examples/wave.json')
end program
