!> What the commands of fplot do, apart from reading the command line.
module fplot_commands
    use, intrinsic :: iso_fortran_env, only: input_unit, output_unit, iostat_end, iostat_eor
    use metafor, only: field_info, fields
    use json_serializer, only: from_json, SERIAL_OK
    use serial_reflect, only: json_type, is_skipped
    use fplot_model, only: figure_spec_t, axes_spec_t, series_spec_t, text_spec_t
    use fplot_kinds, only: kinds, find_kind, has_word
    implicit none
    private
    public :: load_figure, read_text, output_name, is_format, print_kinds, print_fields

contains

    !> Reads a figure from a JSON file, or from standard input for '-'.
    subroutine load_figure(file, fig, msg)
        character(*), intent(in)               :: file
        type(figure_spec_t), intent(out), target :: fig
        character(:), allocatable, intent(out) :: msg
        !private
        character(:), allocatable :: text
        integer :: stat

        call read_text(file, text, msg)
        if (len(msg) > 0) return
        call from_json(text, fig, stat, msg)
        if (stat == SERIAL_OK) msg = ''
    end subroutine

    !> The whole text of a file, or of standard input for '-'.
    subroutine read_text(file, text, msg)
        character(*), intent(in)               :: file
        character(:), allocatable, intent(out) :: text, msg
        !private
        character(65536) :: chunk
        character(256) :: iomsg
        character(:), allocatable :: tmp
        integer :: u, n, got, ios

        msg = ''
        n = 0
        allocate (character(len(chunk)) :: text)
        u = input_unit
        if (file /= '-') then
            open (newunit=u, file=file, status='old', action='read', iostat=ios, iomsg=iomsg)
            if (ios /= 0) then
                msg = 'cannot open it: ' // trim(iomsg)
                return
            end if
        end if
        do
            got = 0
            read (u, '(a)', advance='no', size=got, iostat=ios, iomsg=iomsg) chunk
            if (ios /= 0 .and. ios /= iostat_eor .and. ios /= iostat_end) then
                msg = 'cannot read it: ' // trim(iomsg)
                exit
            end if
            if (n + got + 1 > len(text)) then
                allocate (character(2 * (n + got + 1)) :: tmp)
                tmp(:n) = text(:n)
                call move_alloc(tmp, text)
            end if
            text(n + 1:n + got) = chunk(:got)
            n = n + got
            if (ios == iostat_end) exit
            if (ios == iostat_eor) then
                text(n + 1:n + 1) = new_line('a')
                n = n + 1
            end if
        end do
        if (file /= '-') close (u)
        text = text(:n)
    end subroutine

    !> Where the figure goes: the -o option, else the output of the file, else
    !! the name of the file with .svg. '' when none of these gives a name.
    function output_name(option, file, fig) result(name)
        character(*), intent(in)        :: option, file
        type(figure_spec_t), intent(in) :: fig
        character(:), allocatable       :: name
        !private
        integer :: p

        if (len(option) > 0) then
            name = option
        else if (allocated(fig%output)) then
            name = fig%output
        else if (file == '-') then
            name = ''
        else
            p = index(file, '.', back=.true.)
            if (p <= scan(file, '/\', back=.true.) + 1) p = len(file) + 1
            name = file(:p - 1) // '.svg'
        end if
    end function

    !> Whether fplotlib writes files of this extension.
    logical function is_format(file)
        character(*), intent(in) :: file
        !private
        character(:), allocatable :: ext
        integer :: i, c

        ext = file(index(file, '.', back=.true.) + 1:)
        do i = 1, len(ext)
            c = iachar(ext(i:i))
            if (c >= iachar('A') .and. c <= iachar('Z')) ext(i:i) = achar(c + 32)
        end do
        is_format = index(file, '.') > 0 .and. any(ext == ['svg', 'png', 'pdf', 'eps']) .and. len(ext) == 3
    end function

    subroutine print_kinds()
        integer :: i

        do i = 1, size(kinds)
            write (output_unit, '(a,1x,a)') kinds(i)%name, trim(kinds(i)%about)
        end do
    end subroutine

    !> The fields of figure, axes or text, or those a kind of series takes,
    !! with their JSON types: read from the types by reflection.
    subroutine print_fields(what, msg)
        character(*), intent(in)               :: what
        character(:), allocatable, intent(out) :: msg
        !private
        type(figure_spec_t), target :: fig
        type(axes_spec_t), target :: ax
        type(series_spec_t), target :: s
        type(text_spec_t), target :: t
        type(field_info), allocatable :: f(:)
        character(9) :: need
        integer :: i, k

        msg = ''
        k = 0
        select case (what)
        case ('figure'); f = fields(fig)
        case ('axes'); f = fields(ax)
        case ('text'); f = fields(t)
        case default
            k = find_kind(what)
            if (k == 0) then
                msg = 'expected figure, axes, text or a kind of series, got "' // what // '"'
                return
            end if
            f = fields(s)
        end select
        do i = 1, size(f)
            if (is_skipped(f(i))) cycle
            need = ''
            if (k > 0) then
                if (f(i)%name == 'kind' .or. has_word(kinds(k)%needs, f(i)%name)) then
                    need = 'required'
                else if (.not. has_word(kinds(k)%takes, f(i)%name)) then
                    cycle
                end if
            end if
            write (output_unit, '(a,t20,a,a)') f(i)%name, need, json_type(f(i))
        end do
    end subroutine

end module
