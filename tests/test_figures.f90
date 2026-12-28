!> Data and comparison shared by the tests of figures.
module figure_data
    use fplotlib, only: dp, render_svg, close, style_use
    use fplot_json, only: save_json, load_json

    implicit none; private

    public :: dp, init, svg_after_reload, load_error

    integer, public     :: i, j
    real(dp), public    :: x(40), y(40), g(7), u(7, 7), v(7, 7), z(6, 8), rgb(4, 5, 3), nan

contains

    subroutine init()
        nan = 0
        nan = nan/nan
        x = [(0.25_dp*i, i=0, 39)]
        y = sin(x)*exp(-x/7)
        z = reshape([((sin(0.7_dp*i)*cos(0.5_dp*j), i=1, 6), j=1, 8)], [6, 8])
        g = [(real(i, dp), i=-3, 3)]
        u = spread(-g, 2, 7)
        v = spread(g, 1, 7)
        rgb = reshape([(i/60.0_dp, i=1, 60)], [4, 5, 3])
    end subroutine

    !> Whether the current figure is drawn the same, byte for byte, once saved, closed and loaded.
    logical function svg_after_reload() result(res)
        !private
        character(*), parameter :: filepath = 'test_figures.json'
        character(:), allocatable :: before, errmsg
        integer :: unit

        before = render_svg()
        call save_json(filepath)
        call close(all=.true.)
        call style_use('dark_background')  ! to be replaced by the style of the file
        call load_json(filepath, errmsg)
        res = len(errmsg) == 0
        if (res) res = render_svg() == before
        if (len(errmsg) > 0) print *, errmsg
        call close(all=.true.)
        call style_use('default')
        open(newunit=unit, file=filepath)
        close(unit, status='delete')
    end function

    !> The error of load_json for a figure with one series.
    function load_error(series) result(res)
        character(*), intent(in)  :: series
        character(:), allocatable :: res
        !private
        character(*), parameter :: filepath = 'test_figures.json'
        integer :: unit

        open(newunit=unit, file=filepath, access='stream', status='replace')
        write(unit) '{"ax": [{"series": ['//series//']}]}'
        close(unit)
        call load_json(filepath, res)
        call close(all=.true.)
        open(newunit=unit, file=filepath)
        close(unit, status='delete')
    end function

end module

#include <assertion.inc>
TESTPROGRAM(test_figures)

    TEST('test_plot')
        use fplotlib
        use figure_data

        call init()
        call plot(x, y, 'o--', label='a "label" \ $x^2$', color='tab:red')
        call plot(x, [y(:9), nan, y(11:)], label='gap')
        call fill_between(x, y - 0.1_dp, y + 0.1_dp, alpha=0.3_dp)
        call axhline(0.2_dp, linestyle=':')
        call title('Line')
        call xlabel('x')
        call ylabel('y [°C]')
        call grid(.true.)
        call legend()
        call annotate('here', 1.5_dp, 0.8_dp, 4.0_dp, 0.9_dp, arrowstyle='->')
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_scatter')
        use fplotlib
        use figure_data

        call init()
        call scatter(x, y, sizes=10 + 5*x, cvals=y, cmap='plasma')
        call colorbar(label='y')
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_bar')
        use fplotlib
        use figure_data

        call init()
        call bar([character(6) :: 'one', 'two', 'three'], [1.0_dp, 3.0_dp, 2.0_dp])
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_bar_colors')
        use fplotlib
        use figure_data

        call init()
        call bar([0.0_dp, 1.0_dp], [2.0_dp, 1.0_dp], colors=[character(8) :: 'tab:red', 'C2'], yerr=[0.1_dp, 0.2_dp], hatch='//')
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_hist')
        use fplotlib
        use figure_data

        call init()
        call hist(y, bins=9)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_errorbar')
        use fplotlib
        use figure_data

        call init()
        call errorbar(x, y, yerr=0.1_dp + 0*x, capsize=3.0_dp)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_stem')
        use fplotlib
        use figure_data

        call init()
        call stem(x, y)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_pie')
        use fplotlib
        use figure_data

        call init()
        call pie([1.0_dp, 2.0_dp, 3.0_dp], labels=[character(5) :: 'a', 'bb', 'ccc'], explode=[0.0_dp, 0.1_dp, 0.0_dp], &
                 autopct='%1.1f%%')
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_boxplot')
        use fplotlib
        use figure_data

        call init()
        call boxplot(z)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_violinplot')
        use fplotlib
        use figure_data

        call init()
        call violinplot(z)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_imshow')
        use fplotlib
        use figure_data

        call init()
        call imshow(z, cmap='magma')
        call colorbar()
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_imshow_rgb')
        use fplotlib
        use figure_data

        call init()
        call imshow(rgb)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_contour')
        use fplotlib
        use figure_data

        call init()
        call contourf(z)
        call contour(z, colors='black')
        call clabel()
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_pcolormesh')
        use fplotlib
        use figure_data

        call init()
        call pcolormesh([(real(j, dp), j=1, 8)], [(real(i, dp), i=1, 6)], z)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_hexbin')
        use fplotlib
        use figure_data

        call init()
        call hexbin(x, y, gridsize=8)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_quiver')
        use fplotlib
        use figure_data

        call init()
        call quiver(reshape(u, [49]), reshape(v, [49]), reshape(v, [49]), reshape(u, [49]))
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_streamplot')
        use fplotlib
        use figure_data

        call init()
        call streamplot(g, g, u, v)
        EXPECT_TRUE(svg_after_reload())
        call streamplot(g, g, u, v, lw_field=abs(u) + 1, color_field=v)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_polar')
        use fplotlib
        use figure_data

        call init()
        call polar(x, abs(y))
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_plot3d')
        use fplotlib
        use figure_data

        call init()
        call plot3d(cos(x), sin(x), x)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_surface')
        use fplotlib
        use figure_data

        call init()
        call plot_surface([(real(j, dp), j=1, 8)], [(real(i, dp), i=1, 6)], z)
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_table')
        use fplotlib
        use figure_data

        call init()
        call plot(x, y)
        call table(reshape([character(4) :: '1', '20', '300', '4'], [2, 2]), col_labels=[character(4) :: 'A', 'B'])
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_subplots')
        use fplotlib
        use figure_data

        call init()
        call figure(figsize=[9.0_dp, 6.0_dp], dpi=80.0_dp)
        call subplot(2, 2, 1)
        call plot(x, y)
        call set_yscale('symlog')
        call subplot(2, 2, 2)
        call plot(x, exp(x))
        call set_yscale('log')
        call twinx()
        call plot(x, y, color='C1')
        call subplot(2, 1, 2)
        call step(x, y)
        call xlim(1.0_dp, 5.0_dp)
        call suptitle('Panels')
        call tight_layout()
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    ! The legend of a figure has series without points
    TEST('test_figlegend')
        use fplotlib
        use figure_data

        call init()
        call subplot(1, 2, 1)
        call plot(x, y, label='a')
        call subplot(1, 2, 2)
        call plot(x, 2*y, label='b')
        call figlegend()
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    TEST('test_styles')
        use fplotlib
        use figure_data

        character(15), parameter :: styles(5) = [character(15) :: 'ggplot', 'seaborn', 'fivethirtyeight', &
                                                 'dark_background', 'grayscale']
        integer :: k

        call init()
        do k = 1, size(styles)
            call style_use(styles(k))
            call plot(x, y, label='$x^2$')
            call plot(x, 2*y, label='b')
            call title(styles(k))
            call legend()
            EXPECT_TRUE(svg_after_reload())
        end do
        call rc(linewidth=3.0_dp, fontsize=13.0_dp, grid_color='tab:red', text_color='navy', parse_math=.false.)
        call plot(x, y, label='$x^2$')
        call legend()
        EXPECT_TRUE(svg_after_reload())
    END_TEST

    ! fplotlib reads out of the bounds of arrays that are shorter than the number of points
    TEST('test_sizes')
        use figure_data

        EXPECT_STREQ(load_error('{"x": [0, 1, 2], "y": [1, 3, 2]}'), '')
        EXPECT_STREQ(load_error('{"x": [0, 1, 2], "y": [1, 3]}'), 'series 1 of axes 1: "y" has 2 elements instead of 3')
        EXPECT_STREQ(load_error('{"x": [0, 1, 2]}'), 'series 1 of axes 1: "y" is missing')
        EXPECT_STREQ(load_error('{"n": 4, "x": [0, 1], "y": [1, 3]}'), 'series 1 of axes 1: "x" has 2 elements instead of 4')
        EXPECT_STREQ(load_error('{"kind": 2, "x": [0], "y": [1]}'), 'series 1 of axes 1: "y2" is missing')
    END_TEST

    TEST('test_save_error')
        use fplotlib
        use fplot_json
        use figure_data

        character(:), allocatable :: errmsg

        call init()
        call plot(x, y)
        call save_json('no/such/folder/a.json', errmsg)
        EXPECT_TRUE(len(errmsg) > 0)
        call close(all=.true.)
    END_TEST

END_TESTPROGRAM
