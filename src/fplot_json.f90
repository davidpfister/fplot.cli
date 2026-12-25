!> Saves the current figure of fplotlib as JSON, and loads it back.
!>
!>    call plot(x, y)
!>    call save_json('fig.json')
!>
!> The JSON is figure_t of fplotlib_state, the type fplotlib parks a figure in,
!> written by the reflection metafor generates for it. There is no other model.
module fplot_json
    use fplotlib, only: figure, gcf
    use fplotlib_state, only: figure_t, axes_t, figs, fig_initialized
    use json_serializer, only: to_json, from_json, SERIAL_OK
    implicit none
    private
    public :: save_json, load_json

contains

    subroutine save_json(file)
        character(*), intent(in) :: file
        !private
        type(figure_t), target :: fig
        integer :: i, u

        call figure(num=gcf())              ! parks the current figure in figs
        fig = figs(gcf())
        fig%ax = fig%ax(:fig%n_ax)
        do i = 1, fig%n_ax
            associate (a => fig%ax(i))      ! drop the spare elements
                if (allocated(a%series)) a%series = a%series(:a%n_series)
                if (allocated(a%texts)) a%texts = a%texts(:a%n_texts)
                if (allocated(a%textboxes)) a%textboxes = a%textboxes(:a%n_textboxes)
                if (allocated(a%contours)) a%contours = a%contours(:a%n_contours)
                a%xtick_pos(a%n_xticks + 1:) = 0
                a%ytick_pos(a%n_yticks + 1:) = 0
                a%xminor_pos(a%n_xminor + 1:) = 0
                a%yminor_pos(a%n_yminor + 1:) = 0
                a%xtick_lab(merge(a%n_xticks, 0, a%xtick_labeled) + 1:) = ''
                a%ytick_lab(merge(a%n_yticks, 0, a%ytick_labeled) + 1:) = ''
            end associate
        end do
        open (newunit=u, file=file, access='stream', status='replace', action='write')
        write (u) to_json(fig)
        close (u)
    end subroutine

    !> Makes the figure of a JSON file the current one. msg: '' or an error.
    subroutine load_json(file, msg)
        character(*), intent(in)               :: file
        character(:), allocatable, intent(out) :: msg
        !private
        character(:), allocatable :: text
        integer :: i, k, u, n, stat

        open (newunit=u, file=file, access='stream', status='old', action='read', iostat=stat)
        if (stat /= 0) then
            msg = 'cannot open the file'
            return
        end if
        inquire (unit=u, size=n)
        allocate (character(n) :: text)
        read (u) text
        close (u)

        call figure()                       ! a new figure, for the values not in the file
        k = gcf()
        call figure(num=k)
        call from_json(text, figs(k), stat, msg)
        if (stat /= SERIAL_OK) return
        msg = ''
        if (.not. allocated(figs(k)%ax)) allocate (figs(k)%ax(0))
        figs(k)%n_ax = size(figs(k)%ax)     ! so that the counts may be left out
        figs(k)%cur_i = min(max(figs(k)%cur_i, 1), figs(k)%n_ax)
        do i = 1, figs(k)%n_ax
            call count_elements(figs(k)%ax(i))
        end do
        fig_initialized = .false.           ! do not park the empty figure over it
        call figure(num=k)
    end subroutine

    subroutine count_elements(a)
        type(axes_t), intent(inout) :: a
        !private
        integer :: i

        if (allocated(a%texts)) a%n_texts = size(a%texts)
        if (allocated(a%textboxes)) a%n_textboxes = size(a%textboxes)
        if (allocated(a%contours)) a%n_contours = size(a%contours)
        if (.not. allocated(a%series)) return
        a%n_series = size(a%series)
        do i = 1, a%n_series
            if (a%series(i)%n == 0 .and. allocated(a%series(i)%x)) a%series(i)%n = size(a%series(i)%x)
        end do
    end subroutine

end module
