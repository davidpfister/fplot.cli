!> A small figure of each kind: what `fplot new KIND` writes as JSON.
module fplot_samples
    use fplot_model, only: figure_spec_t, strings, dp
    implicit none
    private
    public :: sample_figure

    real(dp), parameter :: PI = acos(-1.0_dp)

contains

    !> A figure with one series of the given kind.
    function sample_figure(kind) result(fig)
        character(*), intent(in) :: kind
        type(figure_spec_t)      :: fig
        !private
        integer :: i, j

        fig%output = kind // '.png'
        allocate (fig%axes(1))
        allocate (fig%axes(1)%series(1))
        fig%axes(1)%title = kind
        associate (s => fig%axes(1)%series(1))
            s%kind = kind
            select case (kind)
            case ('plot', 'step', 'stem', 'fill_between', 'scatter', 'errorbar')
                s%x = [0.0_dp, 1.0_dp, 2.0_dp, 3.0_dp, 4.0_dp, 5.0_dp]
                s%y = [1.0_dp, 2.5_dp, 2.0_dp, 4.0_dp, 3.5_dp, 5.0_dp]
                s%label = 'data'
                fig%axes(1)%xlabel = 'x'
                fig%axes(1)%ylabel = 'y'
                fig%axes(1)%legend_loc = 'upper left'
                if (kind == 'plot') s%fmt = 'o-'
                if (kind == 'step') s%where = 'mid'
                if (kind == 'scatter') s%size = 40.0_dp
                if (kind == 'errorbar') then
                    s%yerr = [0.2_dp, 0.3_dp, 0.2_dp, 0.4_dp, 0.3_dp, 0.5_dp]
                    s%fmt = 'o'
                    s%capsize = 3.0_dp
                end if
                if (kind == 'fill_between') then
                    s%y2 = [0.5_dp, 1.0_dp, 1.2_dp, 2.0_dp, 2.5_dp, 3.0_dp]
                    s%alpha = 0.4_dp
                end if
            case ('bar', 'barh')
                s%categories = strings([character(6) :: 'red', 'green', 'blue', 'yellow'])
                s%y = [3.0_dp, 7.0_dp, 5.0_dp, 2.0_dp]
            case ('pie')
                s%labels = strings([character(6) :: 'red', 'green', 'blue', 'yellow'])
                s%y = [15.0_dp, 30.0_dp, 45.0_dp, 10.0_dp]
                s%autopct = '%1.1f%%'
                fig%axes(1)%axis = 'equal'
            case ('hist')
                s%x = [1.2_dp, 1.9_dp, 2.1_dp, 2.4_dp, 2.5_dp, 2.8_dp, 3.0_dp, 3.1_dp, 3.3_dp, 3.9_dp, 4.4_dp]
                s%bins = 5
            case ('stackplot')
                s%x = [0.0_dp, 1.0_dp, 2.0_dp, 3.0_dp]
                s%rows = transpose(reshape([1.0_dp, 2.0_dp, 3.0_dp, 2.0_dp, 2.0_dp, 1.0_dp, 2.0_dp, 4.0_dp], [4, 2]))
                s%labels = strings([character(6) :: 'first', 'second'])
                fig%axes(1)%legend_loc = 'upper left'
            case ('boxplot', 'violinplot')
                s%rows = transpose(reshape([1.0_dp, 2.0_dp, 2.5_dp, 3.0_dp, 3.2_dp, 4.0_dp, 6.5_dp, &
                                            2.0_dp, 3.0_dp, 3.5_dp, 4.0_dp, 4.1_dp, 5.0_dp, 6.0_dp], [7, 2]))
                s%labels = strings([character(1) :: 'A', 'B'])
            case ('imshow', 'contour', 'contourf')
                s%grid = saddle(6, 8)
                s%cmap = 'viridis'
                s%colorbar = .true.
                if (kind /= 'imshow') s%extent = [-1.0_dp, 1.0_dp, -1.0_dp, 1.0_dp]
            case ('pcolormesh', 'surface')
                s%x = [(real(j, dp), j=0, 7)]
                s%y = [(real(i, dp), i=0, 5)]
                s%grid = saddle(6, 8)
                s%cmap = 'viridis'
            case ('hist2d', 'hexbin')
                s%x = [(round3(cos(0.7_dp * i) * sqrt(real(i, dp))), i=1, 60)]
                s%y = [(round3(sin(0.9_dp * i) * sqrt(real(i, dp))), i=1, 60)]
                s%bins = 10
                s%colorbar = .true.
            case ('quiver', 'streamplot')
                s%x = [(real(j, dp), j=-3, 3)]
                s%y = [(real(i, dp), i=-3, 3)]
                allocate (s%u(7, 7), s%v(7, 7))
                do j = 1, 7
                    do i = 1, 7
                        s%u(i, j) = -s%y(i)
                        s%v(i, j) = s%x(j)
                    end do
                end do
            case ('axhline', 'axvline')
                s%value = 0.5_dp
                s%linestyle = '--'
            case ('polar')
                s%x = [(round3(2 * PI * i / 48), i=0, 48)]
                s%y = [(round3(1 + cos(3 * 2 * PI * i / 48)), i=0, 48)]
            case ('plot3d', 'scatter3d')
                s%x = [(round3(cos(0.4_dp * i)), i=0, 40)]
                s%y = [(round3(sin(0.4_dp * i)), i=0, 40)]
                s%z = [(real(i, dp), i=0, 40)]
            end select
        end associate
    end function

    function saddle(nrows, ncols) result(a)
        integer, intent(in) :: nrows, ncols
        real(dp)            :: a(nrows, ncols)
        !private
        integer :: i, j

        do j = 1, ncols
            do i = 1, nrows
                a(i, j) = round3((2.0_dp * (j - 1) / (ncols - 1) - 1)**2 - (2.0_dp * (i - 1) / (nrows - 1) - 1)**2)
            end do
        end do
    end function

    elemental real(dp) function round3(x)
        real(dp), intent(in) :: x

        round3 = anint(1000 * x) / 1000
    end function

end module
