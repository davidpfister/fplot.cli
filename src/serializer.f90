!> @file
!! @defgroup group_serializer Serializer
!! JSON serialization of any derived type reflected by metafor.
!!
!! This module writes an object as JSON text and fills an object from such a text.
!! It knows nothing about the types: the components are listed, read and written by
!! name through the runtime API of [metafor](https://github.com/davidpfister/metafor.f).
!!
!! There is no intermediate representation. The writer appends each component to the
!! text, and the reader stores each value in its component as soon as it is read.
!!
!! Features include:
!! - Scalars and arrays (up to rank 3, as arrays of rows) of type `integer`, `real(real64)`,
!!   `logical` and `character`
!! - Components of a reflected derived type, and arrays of them, at any depth
!! - Components that have their default value are not written
!! - Errors located by line and column
!!
!! @section serializer_mapping Mapping
!!
!! <center>
!!
!! | Fortran | JSON |
!! |:--|:--|
!! | derived type | object, whose members are the components |
!! | array | array, or array of rows from rank 2 on |
!! | `character` | string, without trailing blanks if its length is fixed |
!! | `NaN` in a `real` | `null` |
!! | unallocated, or equal to its default value | no member |
!!
!! </center>
!!
!! @section serializer_examples Examples
!!
!! 1. Writing an object:
!! @code{.f90}
!! type(axes_t) :: ax
!!
!! ax%title = 'My title'
!! print *, to_json(ax)               ! => { "title": "My title" }
!! ...
!! @endcode
!!
!! 2. Reading it back:
!! @code{.f90}
!! type(axes_t) :: ax
!! character(:), allocatable :: errmsg
!!
!! call from_json('{"title": "My title"}', ax, errmsg)
!! if (len(errmsg) > 0) print *, errmsg
!! ...
!! @endcode
!!
!! @section serializer_remarks Remarks
!! - Pointer, polymorphic and procedure components are skipped.
!! - The elements of a `character` array must have a fixed length.
module fplot_serializer
    use, intrinsic :: iso_fortran_env, only: int64, real64
    use, intrinsic :: ieee_arithmetic, only: ieee_value, ieee_quiet_nan, ieee_is_finite
    use metafor, only: field_info, value_t, fields, get, set, create, type_name, is_registered, META_OK, &
            FIELD_ALLOCATABLE, FIELD_POINTER, FIELD_POLYMORPHIC, FIELD_PROCEDURE

    implicit none; private

    public :: to_json, &
              from_json

    !! @cond
    integer, parameter      :: SKIPPED = FIELD_POINTER + FIELD_POLYMORPHIC + FIELD_PROCEDURE
    character(*), parameter :: LF = new_line('a')
    character(*), parameter :: BLANKS = ' '//achar(9)//achar(10)//achar(13)

    !> Text that grows by doubling, so that appending does not copy it each time.
    type :: writer
        character(:), allocatable   :: text
        integer                     :: length = 0
    contains
        procedure :: append => writer_append
    end type

    !> Text being read: `at` is the next character, `errmsg` the first error.
    type :: reader
        character(:), allocatable   :: text
        character(:), allocatable   :: errmsg
        integer                     :: at = 1
    contains
        procedure :: next => reader_next
        procedure :: accept => reader_accept
        procedure :: expect => reader_expect
        procedure :: fail => reader_fail
        procedure :: failed => reader_failed
    end type
    !! @endcond

contains

    !> Returns the JSON text of an object.
    !!
    !! The members follow the order of the components and are indented by two spaces.
    !!
    !! @param[in] obj  Object of a reflected type
    !! @return res     Its JSON text, or `null` if the type is not reflected
    !!
    !! @ingroup group_serializer
    function to_json(obj) result(res)
        class(*), intent(in), target    :: obj
        character(:), allocatable       :: res
        !private
        type(writer) :: out

        call write_item(out, obj, 0, .false.)
        res = out%text(:out%length)//LF
    end function

    !> Sets the components of an object from a JSON text.
    !!
    !! The components that the text does not name are left as they are, and so is one
    !! whose value is `null`. An array of fixed size may be given with fewer elements
    !! than it has: the others are set to zero, blank or `.false.`.
    !!
    !! @param[in] text     JSON object
    !! @param[inout] obj   Object of a reflected type
    !! @param[out] errmsg  Empty, or the first error with its line and column. The
    !!                     components read before the error are set.
    !!
    !! @ingroup group_serializer
    subroutine from_json(text, obj, errmsg)
        character(*), intent(in)                :: text
        class(*), intent(inout), target         :: obj
        character(:), allocatable, intent(out)  :: errmsg
        !private
        type(reader) :: in

        in%text = text
        in%errmsg = ''
        call read_object(in, obj)
        if (.not. in%failed() .and. in%next() /= '') call in%fail('unexpected text after the object')
        errmsg = in%errmsg
    end subroutine

    ! Writing

    !> Writes an object, one member per line, without those that have their default value.
    recursive subroutine write_object(out, obj, indent)
        type(writer), intent(inout)     :: out
        class(*), intent(in), target    :: obj
        integer, intent(in)             :: indent
        !private
        type(field_info), allocatable   :: f(:)
        class(*), allocatable, target   :: default
        integer :: i, before, stat

        f = fields(obj)
        call create(type_name(obj), default, stat=stat)
        call out%append('{')
        before = out%length
        do i = 1, size(f)
            call write_member(out, obj, f(i), default, indent + 2, out%length > before)
        end do
        if (out%length > before) call out%append(LF//repeat(' ', indent))
        call out%append('}')
    end subroutine

    !> Writes a component, unless it is undefined or written the same as its default value.
    recursive subroutine write_member(out, obj, f, default, indent, comma)
        type(writer), intent(inout)     :: out
        class(*), intent(in), target    :: obj, default
        type(field_info), intent(in)    :: f
        integer, intent(in)             :: indent
        logical, intent(in)             :: comma
        !private
        type(value_t) :: value
        type(writer) :: text, other
        logical :: fixed
        character(2) :: empty

        value = get(obj, f%name)
        if (iand(f%flags, SKIPPED) /= 0 .or. .not. value%defined) return
        fixed = iand(f%flags, FIELD_ALLOCATABLE) == 0
        call write_value(text, obj, f, indent, fixed)
        if (index(f%declaration(index(f%declaration, '::') + 2:), '=') > 0) then
            call write_value(other, default, f, indent, fixed)
        else
            ! No default value: only an empty array, or an object without a member, is left out
            empty = '[]'
            if (fixed .and. value%rank == 0) empty = '{}'
            call other%append(empty)
        end if
        if (text%text(:text%length) == other%text(:other%length)) return

        if (comma) call out%append(',')
        call out%append(LF//repeat(' ', indent)//quote(f%name)//': '//text%text(:text%length))
    end subroutine

    recursive subroutine write_value(out, obj, f, indent, fixed)
        type(writer), intent(inout)     :: out
        class(*), intent(in), target    :: obj
        type(field_info), intent(in)    :: f
        integer, intent(in)             :: indent
        logical, intent(in)             :: fixed
        !private
        type(value_t) :: value
        integer, allocatable :: first(:), last(:)

        value = get(obj, f%name)
        if (value%rank == 0) then
            call write_item(out, value%scalar, indent, fixed)
            return
        end if
        call get_bounds(value, first, last)
        if (fixed .and. value%rank == 1) then
            do while (last(1) >= first(1))
                if (.not. is_blank(value%at(last(1)))) exit
                last(1) = last(1) - 1
            end do
        end if
        call write_array(out, value, first, last, [integer ::], indent)
    end subroutine

    !> Writes the elements whose first subscripts are `at`: items on one line, objects and rows on their own.
    recursive subroutine write_array(out, value, first, last, at, indent)
        type(writer), intent(inout) :: out
        type(value_t), intent(in)   :: value
        integer, intent(in)         :: first(:), last(:), at(:)
        integer, intent(in)         :: indent
        !private
        class(*), pointer :: item
        integer :: i, level
        logical :: inline

        level = size(at) + 1
        inline = .false.
        call out%append('[')
        do i = first(level), last(level)
            if (i > first(level)) call out%append(',')
            if (level < value%rank) then
                call out%append(LF//repeat(' ', indent + 2))
                call write_array(out, value, first, last, [at, i], indent + 2)
            else
                item => value%at([at, i])
                inline = .not. is_registered(item)
                if (.not. inline) call out%append(LF//repeat(' ', indent + 2))
                if (inline .and. i > first(level)) call out%append(' ')
                call write_item(out, item, indent + 2, .true.)
            end if
        end do
        if (.not. inline .and. last(level) >= first(level)) call out%append(LF//repeat(' ', indent))
        call out%append(']')
    end subroutine

    recursive subroutine write_item(out, item, indent, fixed)
        type(writer), intent(inout)     :: out
        class(*), intent(in), target    :: item
        integer, intent(in)             :: indent
        logical, intent(in)             :: fixed

        select type (item)
        type is (integer)
            call out%append(integer_text(int(item, int64)))
        type is (real(real64))
            call out%append(real_text(item))
        type is (logical)
            call out%append(trim(merge('true ', 'false', item)))
        type is (character(*))
            if (fixed) then
                call out%append(quote(trim(item)))
            else
                call out%append(quote(item))
            end if
        class default
            if (is_registered(item)) then
                call write_object(out, item, indent)
            else
                call out%append('null')
            end if
        end select
    end subroutine

    !> Whether an item is zero or blank. Such items are not written at the end of an array of fixed size.
    logical function is_blank(item) result(res)
        class(*), intent(in) :: item

        res = .false.
        select type (item)
        type is (integer)
            res = item == 0
        type is (real(real64))
            res = item == 0
        type is (character(*))
            res = item == ''
        end select
    end function

    function integer_text(x) result(res)
        integer(int64), intent(in)  :: x
        character(:), allocatable   :: res
        !private
        character(20) :: buffer

        write(buffer, '(I0)') x
        res = trim(buffer)
    end function

    !> The shortest text that reads back as x; `null` if x is not finite.
    function real_text(x) result(res)
        real(real64), intent(in)    :: x
        character(:), allocatable   :: res
        !private
        character(32) :: buffer
        character(8) :: format
        real(real64) :: y
        integer :: digits

        if (.not. ieee_is_finite(x)) then
            res = 'null'
        else if (abs(x) < 1e15_real64 .and. x == anint(x)) then
            res = integer_text(int(x, int64))//'.0'
        else
            do digits = 1, 17
                write(format, '("(G0.",I0,")")') digits
                write(buffer, format) x
                read(buffer, *) y
                if (y == x) exit
            end do
            res = trim(buffer)
            ! JSON needs a digit before the point
            if (index(res, '.') == 1) res = '0'//res
            if (index(res, '-.') == 1) res = '-0'//res(2:)
        end if
    end function

    function quote(text) result(res)
        character(*), intent(in)    :: text
        character(:), allocatable   :: res
        !private
        character(6) :: buffer
        integer :: i

        res = '"'
        do i = 1, len(text)
            select case (iachar(text(i:i)))
            case (34, 92)
                res = res//achar(92)//text(i:i)
            case (0:31)
                write(buffer, '(A,"u",Z4.4)') achar(92), iachar(text(i:i))
                res = res//buffer
            case default
                res = res//text(i:i)
            end select
        end do
        res = res//'"'
    end function

    ! Reading

    recursive subroutine read_object(in, obj)
        type(reader), intent(inout)     :: in
        class(*), intent(inout), target :: obj
        !private
        type(field_info), allocatable   :: f(:)
        character(:), allocatable       :: name
        integer :: i

        if (.not. is_registered(obj)) call in%fail('type not reflected')
        call in%expect('{')
        if (in%failed()) return
        if (in%accept('}')) return
        f = fields(obj)
        do
            call read_string(in, name)
            if (in%failed()) return
            do i = 1, size(f)
                if (f(i)%name == name) exit
            end do
            if (i > size(f)) call in%fail(type_name(obj)//' has no component "'//name//'"')
            call in%expect(':')
            if (in%failed()) return
            call read_member(in, obj, f(i))
            if (in%accept(',')) cycle
            call in%expect('}')
            return
        end do
    end subroutine

    !> Reads a component in place, once it is allocated.
    recursive subroutine read_member(in, obj, f)
        type(reader), intent(inout)     :: in
        class(*), intent(inout), target :: obj
        type(field_info), intent(in)    :: f
        !private
        type(value_t)                   :: value
        character(:), allocatable       :: text
        integer, allocatable            :: first(:), last(:)
        integer :: stat

        if (in%accept('null')) return
        stat = META_OK
        value = get(obj, f%name)
        if (f%rank == 0 .and. f%type_name == 'character') then
            call read_string(in, text)
            if (iand(f%flags, FIELD_ALLOCATABLE) == 0) then
                select type (old => value%scalar)
                type is (character(*))
                    if (len(text) > len(old)) call in%fail('more than '//integer_text(len(old, int64))//' characters')
                end select
            end if
            if (.not. in%failed()) call set(obj, f%name, text, stat)
        else
            if (iand(f%flags, FIELD_ALLOCATABLE) /= 0 .and. (f%rank > 0 .or. .not. value%defined)) &
                call allocate_member(obj, f, get_shape(in, f%rank), stat)
            value = get(obj, f%name)
            if (.not. value%defined) then
                call in%fail('cannot set '//f%name)
            else if (f%rank == 0) then
                call read_item(in, value%scalar)
            else
                call get_bounds(value, first, last)
                call read_array(in, value, first, last, [integer ::])
            end if
        end if
        if (stat /= META_OK) call in%fail('cannot set '//f%name)
    end subroutine

    !> Reads the elements whose first subscripts are `at`, as @ref write_array writes them.
    recursive subroutine read_array(in, value, first, last, at)
        type(reader), intent(inout) :: in
        type(value_t), intent(in)   :: value
        integer, intent(in)         :: first(:), last(:), at(:)
        !private
        class(*), pointer :: item
        integer :: i, level

        level = size(at) + 1
        i = first(level) - 1
        call in%expect('[')
        if (.not. in%accept(']')) then
            do while (.not. in%failed())
                i = i + 1
                if (i > last(level)) then
                    call in%fail('more than '//integer_text(int(last(level) - first(level) + 1, int64))//' elements')
                else if (level < value%rank) then
                    call read_array(in, value, first, last, [at, i])
                else
                    item => value%at([at, i])
                    call read_item(in, item)
                end if
                if (.not. in%accept(',')) exit
            end do
            call in%expect(']')
        end if
        if (i < last(level) .and. value%rank > 1) call in%fail('rows of different lengths')
        if (in%failed()) return
        do i = i + 1, last(level)
            item => value%at([at, i])
            call clear_item(item)
        end do
    end subroutine

    recursive subroutine read_item(in, item)
        type(reader), intent(inout)     :: in
        class(*), intent(inout), target :: item
        !private
        character(:), allocatable :: text
        integer :: stat

        stat = 0
        select type (item)
        type is (integer)
            call read_number(in, text)
            read(text, *, iostat=stat) item
            if (stat /= 0 .or. scan(text, '.eE') > 0) call in%fail('expected an integer')
        type is (real(real64))
            if (in%accept('null')) then
                item = ieee_value(item, ieee_quiet_nan)
                return
            end if
            call read_number(in, text)
            read(text, *, iostat=stat) item
            if (stat /= 0) call in%fail('expected a number')
        type is (logical)
            item = in%accept('true')
            if (.not. item) then
                if (.not. in%accept('false')) call in%fail('expected true or false')
            end if
        type is (character(*))
            call read_string(in, text)
            if (len(text) > len(item)) call in%fail('more than '//integer_text(len(item, int64))//' characters')
            item = text
        class default
            call read_object(in, item)
        end select
    end subroutine

    subroutine clear_item(item)
        class(*), intent(inout) :: item

        select type (item)
        type is (integer)
            item = 0
        type is (real(real64))
            item = 0
        type is (logical)
            item = .false.
        type is (character(*))
            item = ''
        end select
    end subroutine

    !> The characters of a number, up to the next one that cannot be part of it.
    subroutine read_number(in, text)
        type(reader), intent(inout)             :: in
        character(:), allocatable, intent(out)  :: text
        !private
        integer :: i, length

        text = ''
        if (verify(in%next(), '-0123456789') /= 0) return
        length = verify(in%text(in%at:), '+-.0123456789eE') - 1
        if (length < 0) length = len(in%text) - in%at + 1
        ! Fortran reads 1-2 as 1e-2: after the first character, a sign has to follow an exponent letter
        do i = in%at + 1, in%at + length - 1
            if (scan(in%text(i:i), '+-') > 0 .and. scan(in%text(i - 1:i - 1), 'eE') == 0) return
        end do
        text = in%text(in%at:in%at + length - 1)
        in%at = in%at + length
    end subroutine

    subroutine read_string(in, text)
        type(reader), intent(inout)             :: in
        character(:), allocatable, intent(out)  :: text
        !private
        character :: c
        integer :: code, low, i, stat

        text = ''
        if (in%next() /= '"') then
            call in%fail('expected a string')
            return
        end if
        i = in%at + 1
        do while (i <= len(in%text))
            c = in%text(i:i)
            if (c == '"') then
                in%at = i + 1
                return
            end if
            if (c == achar(92) .and. i < len(in%text)) then
                i = i + 1
                c = in%text(i:i)
                select case (c)
                case ('b')
                    c = achar(8)
                case ('t')
                    c = achar(9)
                case ('n')
                    c = achar(10)
                case ('f')
                    c = achar(12)
                case ('r')
                    c = achar(13)
                case ('u')
                    read(in%text(i + 1:min(i + 4, len(in%text))), '(Z4)', iostat=stat) code
                    if (stat /= 0) exit
                    i = i + 5
                    ! Beyond U+FFFF, a character is written as two codes
                    if (code >= 55296 .and. code < 56320 .and. i + 5 <= len(in%text)) then
                        if (in%text(i:i + 1) == achar(92)//'u') then
                            read(in%text(i + 2:i + 5), '(Z4)', iostat=stat) low
                            if (stat /= 0) exit
                            if (low >= 56320 .and. low < 57344) then
                                code = 65536 + 1024*(code - 55296) + low - 56320
                                i = i + 6
                            end if
                        end if
                    end if
                    text = text//utf8(code)
                    cycle
                end select
            end if
            text = text//c
            i = i + 1
        end do
        call in%fail('string without an end')
    end subroutine

    function utf8(code) result(res)
        integer, intent(in)         :: code
        character(:), allocatable   :: res

        if (code < 128) then
            res = achar(code)
        else if (code < 2048) then
            res = char(192 + code/64)//char(128 + mod(code, 64))
        else if (code < 65536) then
            res = char(224 + code/4096)//char(128 + mod(code/64, 64))//char(128 + mod(code, 64))
        else
            res = char(240 + code/262144)//char(128 + mod(code/4096, 64))//char(128 + mod(code/64, 64))// &
                    char(128 + mod(code, 64))
        end if
    end function

    ! Shapes

    subroutine get_bounds(value, first, last)
        type(value_t), intent(in)           :: value
        integer, allocatable, intent(out)   :: first(:), last(:)

        select case (value%rank)
        case (1)
            first = lbound(value%r1)
            last = ubound(value%r1)
        case (2)
            first = lbound(value%r2)
            last = ubound(value%r2)
        case (3)
            first = lbound(value%r3)
            last = ubound(value%r3)
        case default
            allocate(first(value%rank), source=1)
            allocate(last(value%rank), source=0)
        end select
    end subroutine

    !> The shape of the array that starts at the next character, from the first element of each level.
    !! The reader looks ahead and does not move.
    function get_shape(in, rank) result(res)
        type(reader), intent(inout) :: in
        integer, intent(in)         :: rank
        integer                     :: res(rank)
        !private
        integer :: i, start

        res = 0
        start = in%at
        do i = 1, rank
            if (.not. in%accept('[')) exit
            res(i) = count_elements(in)
        end do
        in%at = start
    end function

    !> The number of elements up to the bracket that closes the array being read.
    integer function count_elements(in) result(res)
        type(reader), intent(inout) :: in
        !private
        integer :: i, depth
        logical :: quoted

        res = 0
        if (in%next() == ']') return
        res = 1
        depth = 0
        quoted = .false.
        i = in%at
        do while (i <= len(in%text))
            select case (in%text(i:i))
            case ('"')
                quoted = .not. quoted
            case (achar(92))
                i = i + 1
            case ('[', '{')
                if (.not. quoted) depth = depth + 1
            case (']', '}')
                if (.not. quoted) depth = depth - 1
                if (depth < 0) return
            case (',')
                if (.not. quoted .and. depth == 0) res = res + 1
            end select
            i = i + 1
        end do
    end function

    !> Allocates a component, whose elements are still to be read.
    subroutine allocate_member(obj, f, dims, stat)
        class(*), intent(inout), target :: obj
        type(field_info), intent(in)    :: f
        integer, intent(in)             :: dims(:)
        integer, intent(out)            :: stat
        !private
        class(*), allocatable :: item, a1(:), a2(:, :), a3(:, :, :)
        character, allocatable :: c1(:), c2(:, :)

        select case (f%type_name)
        case ('integer')
            allocate(item, source=0)
        case ('real')
            allocate(item, source=0.0_real64)
        case ('logical')
            allocate(item, source=.false.)
        case ('character')
            ! Not like the others: gfortran loses the length of polymorphic characters
            select case (f%rank)
            case (1)
                allocate(c1(dims(1)), source=' ')
                call set(obj, f%name, c1, stat)
            case (2)
                allocate(c2(dims(1), dims(2)), source=' ')
                call set(obj, f%name, c2, stat)
            end select
            return
        case default
            call create(f%type_module//'::'//f%type_name, item, stat=stat)
            if (stat /= META_OK) return
        end select
        ! mold for an empty array: gfortran does not set its type from source
        select case (f%rank)
        case (0)
            call set(obj, f%name, item, stat)
        case (1)
            if (dims(1) > 0) then
                allocate(a1(dims(1)), source=item)  ! LFortran does not initialize from mold
            else
                allocate(a1(0), mold=item)
            end if
            call set(obj, f%name, a1, stat)
        case (2)
            allocate(a2(dims(1), dims(2)), mold=item)
            call set(obj, f%name, a2, stat)
        case (3)
            allocate(a3(dims(1), dims(2), dims(3)), mold=item)
            call set(obj, f%name, a3, stat)
        end select
    end subroutine

    ! Bindings of writer and reader

    subroutine writer_append(this, text)
        class(writer), intent(inout)    :: this
        character(*), intent(in)        :: text
        !private
        character(:), allocatable :: tmp

        if (.not. allocated(this%text)) allocate(character(64) :: this%text)
        if (this%length + len(text) > len(this%text)) then
            allocate(character(2*(this%length + len(text))) :: tmp)
            tmp(:this%length) = this%text(:this%length)
            call move_alloc(tmp, this%text)
        end if
        this%text(this%length + 1:this%length + len(text)) = text
        this%length = this%length + len(text)
    end subroutine

    !> The next character that is not blank, on which the reader stops; blank at the end.
    character function reader_next(this) result(res)
        class(reader), intent(inout) :: this

        res = ''
        do while (this%at <= len(this%text))
            res = this%text(this%at:this%at)
            if (index(BLANKS, res) == 0) return
            res = ''
            this%at = this%at + 1
        end do
    end function

    !> Whether the next characters are `token`, which is then read.
    logical function reader_accept(this, token) result(res)
        class(reader), intent(inout)    :: this
        character(*), intent(in)        :: token
        !private
        integer :: last

        res = this%next() == token(1:1)
        last = this%at + len(token) - 1
        if (res) res = last <= len(this%text)
        if (res) res = this%text(this%at:last) == token
        if (res) this%at = last + 1
    end function

    subroutine reader_expect(this, token)
        class(reader), intent(inout)    :: this
        character(*), intent(in)        :: token

        if (.not. this%accept(token)) call this%fail('expected "'//token//'"')
    end subroutine

    !> Records an error at the current position, unless there is one already.
    subroutine reader_fail(this, message)
        class(reader), intent(inout)    :: this
        character(*), intent(in)        :: message
        !private
        character(48) :: position
        integer :: i, line, start

        if (this%failed()) return
        line = 1
        start = 0
        do i = 1, min(this%at - 1, len(this%text))
            if (this%text(i:i) /= LF) cycle
            line = line + 1
            start = i
        end do
        write(position, '("line ",I0,", column ",I0,": ")') line, this%at - start
        this%errmsg = trim(position)//' '//message
    end subroutine

    logical function reader_failed(this) result(res)
        class(reader), intent(in) :: this

        res = len(this%errmsg) > 0
    end function

end module
