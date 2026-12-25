!> Draws figures with fplotlib, saves each as JSON, loads it into a new
!> figure, and compares the two SVG drawings byte for byte.
program test_fplot
    use fplotlib
    use fplot_json
    implicit none
    real(dp) :: x(40), y(40), z(6, 8), u(7, 7), v(7, 7), g(7), rgb(4, 5, 3)
    integer :: i, j, failed
    real(dp) :: nan

    failed = 0
    nan = 0
    nan = nan / nan
    x = [(0.25_dp * i, i=0, 39)]
    y = sin(x) * exp(-x / 7)
    z = reshape([((sin(0.7_dp * i) * cos(0.5_dp * j), i=1, 6), j=1, 8)], [6, 8])
    g = [(real(i, dp), i=-3, 3)]
    u = spread(-g, 2, 7)
    v = spread(g, 1, 7)
    rgb = reshape([(i / 60.0_dp, i=1, 60)], [4, 5, 3])

    call plot(x, y, 'o--', label='a "label" \ $x^2$', color='tab:red')
    call plot(x, [y(:9), nan, y(11:)], label='gap')
    call fill_between(x, y - 0.1_dp, y + 0.1_dp, alpha=0.3_dp)
    call axhline(0.2_dp, linestyle=':')
    call title('Line'); call xlabel('x'); call ylabel('y [°C]'); call grid(.true.); call legend()
    call annotate('here', 1.5_dp, 0.8_dp, 4.0_dp, 0.9_dp, arrowstyle='->')
    call same_drawing('plot')

    call scatter(x, y, sizes=10 + 5 * x, cvals=y, cmap='plasma'); call colorbar(label='y')
    call same_drawing('scatter')

    call bar([character(6) :: 'one', 'two', 'three'], [1.0_dp, 3.0_dp, 2.0_dp])
    call same_drawing('bar')
    call bar([0.0_dp, 1.0_dp], [2.0_dp, 1.0_dp], colors=[character(8) :: 'tab:red', 'C2'], yerr=[0.1_dp, 0.2_dp], hatch='//')
    call same_drawing('bar colors')
    call hist(y, bins=9); call same_drawing('hist')
    call errorbar(x, y, yerr=0.1_dp + 0 * x, capsize=3.0_dp); call same_drawing('errorbar')
    call stem(x, y); call same_drawing('stem')
    call pie([1.0_dp, 2.0_dp, 3.0_dp], labels=[character(5) :: 'a', 'bb', 'ccc'], explode=[0.0_dp, 0.1_dp, 0.0_dp], &
             autopct='%1.1f%%'); call same_drawing('pie')
    call boxplot(z); call same_drawing('boxplot')
    call violinplot(z); call same_drawing('violinplot')
    call imshow(z, cmap='magma'); call colorbar(); call same_drawing('imshow')
    call imshow(rgb); call same_drawing('imshow rgb')
    call contourf(z); call contour(z, colors='black'); call clabel(); call same_drawing('contour')
    call pcolormesh([(real(j, dp), j=1, 8)], [(real(i, dp), i=1, 6)], z); call same_drawing('pcolormesh')
    call hexbin(x, y, gridsize=8); call same_drawing('hexbin')
    call quiver(reshape(u, [49]), reshape(v, [49]), reshape(v, [49]), reshape(u, [49])); call same_drawing('quiver')
    call streamplot(g, g, u, v); call same_drawing('streamplot')
    call polar(x, abs(y)); call same_drawing('polar')
    call plot3d(cos(x), sin(x), x); call same_drawing('plot3d')
    call plot_surface([(real(j, dp), j=1, 8)], [(real(i, dp), i=1, 6)], z); call same_drawing('surface')
    call plot(x, y)
    call table(reshape([character(4) :: '1', '20', '300', '4'], [2, 2]), col_labels=[character(4) :: 'A', 'B'])
    call same_drawing('table')

    call figure(figsize=[9.0_dp, 6.0_dp], dpi=80.0_dp)
    call subplot(2, 2, 1); call plot(x, y); call set_yscale('symlog')
    call subplot(2, 2, 2); call plot(x, exp(x)); call set_yscale('log'); call twinx(); call plot(x, y, color='C1')
    call subplot(2, 1, 2); call step(x, y); call xlim(1.0_dp, 5.0_dp)
    call suptitle('Panels'); call tight_layout()
    call same_drawing('subplots')

    if (failed > 0) error stop 1
    print '(a)', 'all figures drawn the same from JSON'

contains

    subroutine same_drawing(name)
        character(*), intent(in) :: name
        !private
        character(:), allocatable :: before, msg
        character(*), parameter :: file = 'build/test_fplot.json'

        before = render_svg()
        call save_json(file)
        call close(all=.true.)
        call load_json(file, msg)
        if (len(msg) == 0) then
            if (render_svg() /= before) msg = 'another drawing'
        end if
        if (len(msg) > 0) then
            failed = failed + 1
            print '(a)', '[FAILED] ' // name // ': ' // msg
        end if
        call close(all=.true.)
    end subroutine

end program
