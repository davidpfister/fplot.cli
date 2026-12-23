!> The figure description: what a JSON file holds.
!>
!> metafor reads this module and writes the reflection code of src/generated;
!> the JSON reader, the JSON writer, --set and the field checks all work from
!> that. A component added here is therefore a JSON member at once: regenerate
!> (fpm @build), then use it in fplot_renderer.
!>
!> Nearly every component is allocatable. Left out of the JSON it stays
!> unallocated, and an unallocated actual argument is an absent optional
!> argument, so fplotlib applies its own default.
module fplot_model
    use, intrinsic :: iso_fortran_env, only: dp => real64
    implicit none
    private
    public :: figure_spec_t, axes_spec_t, series_spec_t, text_spec_t, string_t, strings, dp

    !> An element of a list of strings; in JSON, a plain string. (gfortran, up
    !> to 14 at least, loses the length of a character array behind the CLASS(*)
    !> pointers metafor gives, so the lists are arrays of this type.)
    type :: string_t
        character(:), allocatable :: s
    end type

    !> One data series. Which components apply depends on kind: see
    !> fplot_kinds, or `fplot fields KIND`.
    type :: series_spec_t
        character(:), allocatable :: kind
        ! data
        real(dp), allocatable :: x(:)
        real(dp), allocatable :: y(:)
        real(dp), allocatable :: y2(:)
        real(dp), allocatable :: z(:)
        type(string_t), allocatable :: categories(:)
        real(dp), allocatable :: grid(:, :)
        real(dp), allocatable :: rows(:, :)
        real(dp), allocatable :: u(:, :)
        real(dp), allocatable :: v(:, :)
        real(dp), allocatable :: value
        real(dp), allocatable :: xerr(:)
        real(dp), allocatable :: yerr(:)
        ! look
        character(:), allocatable :: label
        type(string_t), allocatable :: labels(:)
        character(:), allocatable :: fmt
        character(:), allocatable :: color
        type(string_t), allocatable :: colors(:)
        character(:), allocatable :: edgecolor
        character(:), allocatable :: ecolor
        character(:), allocatable :: marker
        character(:), allocatable :: linestyle
        character(:), allocatable :: hatch
        real(dp), allocatable :: lw
        real(dp), allocatable :: alpha
        real(dp), allocatable :: markersize
        real(dp), allocatable :: size
        real(dp), allocatable :: sizes(:)
        real(dp), allocatable :: width
        real(dp), allocatable :: capsize
        ! color maps
        real(dp), allocatable :: cvals(:)
        character(:), allocatable :: cmap
        character(:), allocatable :: norm
        real(dp), allocatable :: vmin
        real(dp), allocatable :: vmax
        logical, allocatable :: colorbar
        character(:), allocatable :: colorbar_label
        real(dp), allocatable :: levels(:)
        logical, allocatable :: level_labels
        real(dp), allocatable :: extent(:)
        character(:), allocatable :: origin
        character(:), allocatable :: aspect
        character(:), allocatable :: interpolation
        ! by kind
        real(dp), allocatable :: bottom(:)
        real(dp), allocatable :: left(:)
        integer, allocatable :: bins
        real(dp), allocatable :: bin_edges(:)
        logical, allocatable :: density
        logical, allocatable :: cumulative
        character(:), allocatable :: histtype
        character(:), allocatable :: orientation
        character(:), allocatable :: where
        real(dp), allocatable :: explode(:)
        real(dp), allocatable :: startangle
        character(:), allocatable :: autopct
        logical, allocatable :: vert
        logical, allocatable :: notch
        logical, allocatable :: showmeans
        logical, allocatable :: showmedians
        real(dp), allocatable :: spacing
        real(dp), allocatable :: scale
    end type

    !> A text in data coordinates; with xtext and ytext, the text stands there
    !> and points at (x, y), with a leader when arrowstyle is given.
    type :: text_spec_t
        character(:), allocatable :: text
        real(dp) :: x = 0
        real(dp) :: y = 0
        real(dp), allocatable :: xtext
        real(dp), allocatable :: ytext
        character(:), allocatable :: arrowstyle
        character(:), allocatable :: color
        real(dp), allocatable :: fontsize
        character(:), allocatable :: ha
        character(:), allocatable :: va
        real(dp), allocatable :: rotation
    end type

    !> One panel. Panels fill the figure row by row unless panel says where;
    !> twinx draws over the previous one, with a y axis on the right.
    type :: axes_spec_t
        integer, allocatable :: panel
        logical, allocatable :: twinx
        character(:), allocatable :: title
        character(:), allocatable :: xlabel
        character(:), allocatable :: ylabel
        character(:), allocatable :: zlabel
        character(:), allocatable :: xscale
        character(:), allocatable :: yscale
        real(dp), allocatable :: xlim(:)
        real(dp), allocatable :: ylim(:)
        real(dp), allocatable :: xticks(:)
        type(string_t), allocatable :: xticklabels(:)
        real(dp), allocatable :: yticks(:)
        type(string_t), allocatable :: yticklabels(:)
        character(:), allocatable :: axis
        logical, allocatable :: grid
        logical, allocatable :: legend
        character(:), allocatable :: legend_loc
        type(series_spec_t), allocatable :: series(:)
        type(text_spec_t), allocatable :: texts(:)
    end type

    !> The whole figure. layout: "none", "tight" or "constrained"; without
    !> it, tight when the figure has more than one panel.
    type :: figure_spec_t
        character(:), allocatable :: output
        character(:), allocatable :: style
        real(dp), allocatable :: figsize(:)
        real(dp), allocatable :: dpi
        character(:), allocatable :: facecolor
        logical, allocatable :: transparent
        character(:), allocatable :: suptitle
        integer, allocatable :: nrows
        integer, allocatable :: ncols
        character(:), allocatable :: layout
        type(axes_spec_t), allocatable :: axes(:)
    end type

contains

    !> A list of strings from a character array, without trailing blanks.
    function strings(list) result(res)
        character(*), intent(in)    :: list(:)
        type(string_t), allocatable :: res(:)
        !private
        integer :: i

        allocate (res(size(list)))
        do i = 1, size(list)
            res(i)%s = trim(list(i))
        end do
    end function

end module
