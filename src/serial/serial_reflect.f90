!> Maps a reflected object to a document tree and back, with the metafor
!> runtime API only: fields() lists the components, get() reads one, set()
!> writes one. Nothing here knows the user's types.
!>
!> Supported components: integer (any kind), real (real32, real64), logical
!> and character scalars and rank-1 arrays, numeric and character arrays of
!> rank 2, real arrays of rank 3, and components of a reflected derived type
!> (scalars and rank-1 arrays, recursively). Pointer, polymorphic and
!> procedure components are skipped. Reading leaves a component the document
!> does not mention as it is; an unallocated derived-type component is made
!> with create() (and an allocatable array of them resized), then filled from
!> the document.
!>
!> From examples/serialization of metafor.f, MIT License, Copyright (c) 2025
!> davidpfister. Added here:
!>  - rank 2 and 3, as arrays of rows
!>  - components that have their default value are not written
!>  - an array of fixed size is written without its trailing zeros or blanks,
!>    and may be given shorter than it is
!>  - NaN is written as null, and read back
!>  - a member that is not a component is an error
module serial_reflect
    use, intrinsic :: iso_fortran_env, only: int8, int16, int32, int64, real32, real64
    use, intrinsic :: ieee_arithmetic, only: ieee_value, ieee_quiet_nan, ieee_is_finite
    use metafor, only: field_info, value_t, fields, get, set, create, is_registered, type_name, &
            META_OK, META_NOT_DEFINED, META_TYPE_MISMATCH, &
            FIELD_ALLOCATABLE, FIELD_POINTER, FIELD_POLYMORPHIC, FIELD_PROCEDURE, FIELD_SETTABLE
    use serial_doc
    implicit none
    private
    public :: to_doc, from_doc, SERIAL_OK, SERIAL_SYNTAX, SERIAL_MISMATCH, SERIAL_UNSUPPORTED

    integer, parameter :: SERIAL_OK = 0         !< Success.
    integer, parameter :: SERIAL_SYNTAX = 1     !< The text is not well-formed JSON or XML.
    integer, parameter :: SERIAL_MISMATCH = 2   !< A value does not fit its component.
    integer, parameter :: SERIAL_UNSUPPORTED = 3 !< The object or a component cannot be read.

    integer, parameter :: SKIPPED = FIELD_POINTER + FIELD_POLYMORPHIC + FIELD_PROCEDURE

contains

    !> Adds obj to doc as an object node named name, under parent (0: root).
    recursive integer function to_doc(doc, obj, name, parent) result(id)
        type(doc_t), intent(inout)   :: doc
        class(*), intent(in), target :: obj
        character(*), intent(in)     :: name
        integer, intent(in)          :: parent
        !private
        type(field_info), allocatable :: f(:)
        class(*), allocatable, target :: proto
        type(value_t) :: v, d
        type(doc_t) :: defaults
        integer :: i, st, created, c, last

        f = fields(obj)
        call create(type_name(obj), proto, stat=created)
        id = doc%add(D_OBJECT, name, '', parent)
        do i = 1, size(f)
            if (iand(f(i)%flags, SKIPPED) /= 0) cycle
            v = get(obj, i, st)
            if (st /= META_OK) cycle
            last = doc%n(id)%last
            c = member_node(doc, v, f(i), id)
            if (created /= META_OK) cycle
            if (index(f(i)%declaration(index(f(i)%declaration, '::') + 2:), '=') == 0) then
                ! No default value: only an empty array is left out.
                if (doc%n(c)%kind == D_ARRAY .and. doc%n(c)%nkids == 0) call doc%drop_last(id, last)
            else
                d = get(proto, i, st)
                if (same(doc, c, defaults, member_node(defaults, d, f(i), 0))) call doc%drop_last(id, last)
            end if
        end do
    end function

    !> Adds the value v of component f to doc.
    recursive integer function member_node(doc, v, f, parent) result(id)
        type(doc_t), intent(inout)   :: doc
        type(value_t), intent(in)    :: v
        type(field_info), intent(in) :: f
        integer, intent(in)          :: parent
        !private
        integer :: i, j, k, row, c, last
        logical :: fixed

        ! A fixed-length character is written without its trailing blanks.
        fixed = iand(f%flags, FIELD_ALLOCATABLE) == 0
        if (v%rank == 0) then
            id = value_node(doc, v%scalar, f%name, parent, fixed)
            return
        end if
        id = doc%add(D_ARRAY, f%name, '', parent)
        select case (v%rank)
        case (1)
            last = ubound(v%r1, 1)
            if (fixed) then
                do while (last >= lbound(v%r1, 1))
                    if (.not. is_blank(v%at(last))) exit
                    last = last - 1
                end do
            end if
            do i = lbound(v%r1, 1), last
                c = value_node(doc, v%at(i), 'item', id, .true.)
            end do
        case (2)
            do i = lbound(v%r2, 1), ubound(v%r2, 1)
                row = doc%add(D_ARRAY, 'item', '', id)
                do j = lbound(v%r2, 2), ubound(v%r2, 2)
                    c = value_node(doc, v%at([i, j]), 'item', row, .true.)
                end do
            end do
        case (3)
            do i = lbound(v%r3, 1), ubound(v%r3, 1)
                row = doc%add(D_ARRAY, 'item', '', id)
                do j = lbound(v%r3, 2), ubound(v%r3, 2)
                    last = doc%add(D_ARRAY, 'item', '', row)
                    do k = lbound(v%r3, 3), ubound(v%r3, 3)
                        c = value_node(doc, v%at([i, j, k]), 'item', last, .true.)
                    end do
                end do
            end do
        end select
    end function

    !> Whether x is zero or blank: such elements at the end of an array of
    !> fixed size are not written.
    logical function is_blank(x)
        class(*), intent(in) :: x

        is_blank = .false.
        select type (x)
        type is (character(*)); is_blank = x == ''
        type is (real(real64)); is_blank = x == 0
        type is (integer); is_blank = x == 0
        end select
    end function

    !> Whether node i of doc a and node j of doc b hold the same value.
    recursive logical function same(a, i, b, j) result(eq)
        type(doc_t), intent(in) :: a, b
        integer, intent(in)     :: i, j
        !private
        integer :: p, q

        eq = a%n(i)%kind == b%n(j)%kind .and. a%n(i)%nkids == b%n(j)%nkids
        if (eq) eq = a%n(i)%text == b%n(j)%text
        p = a%n(i)%first
        q = b%n(j)%first
        do while (eq .and. p /= 0)
            eq = a%n(p)%name == b%n(q)%name
            if (eq) eq = same(a, p, b, q)
            p = a%n(p)%next
            q = b%n(q)%next
        end do
    end function

    !> Adds the scalar x to doc; a reflected derived type becomes an object.
    recursive integer function value_node(doc, x, name, parent, fixed) result(id)
        type(doc_t), intent(inout)   :: doc
        class(*), intent(in), target :: x
        character(*), intent(in)     :: name
        integer, intent(in)          :: parent
        logical, intent(in)          :: fixed

        select type (x)
        type is (integer(int8))
            id = doc%add(D_NUMBER, name, int_text(int(x, int64)), parent)
        type is (integer(int16))
            id = doc%add(D_NUMBER, name, int_text(int(x, int64)), parent)
        type is (integer(int32))
            id = doc%add(D_NUMBER, name, int_text(int(x, int64)), parent)
        type is (integer(int64))
            id = doc%add(D_NUMBER, name, int_text(x), parent)
        type is (real(real32))
            id = doc%add(D_NUMBER, name, real_text(real(x, real64), .true.), parent)
        type is (real(real64))
            if (ieee_is_finite(x)) then
                id = doc%add(D_NUMBER, name, real_text(x, .false.), parent)
            else
                id = doc%add(D_NULL, name, '', parent)
            end if
        type is (logical)
            id = doc%add(D_BOOL, name, merge('true ', 'false', x), parent)
            doc%n(id)%text = trim(doc%n(id)%text)
        type is (character(*))
            if (fixed) then
                id = doc%add(D_STRING, name, trim(x), parent)
            else
                id = doc%add(D_STRING, name, x, parent)
            end if
        class default
            if (is_registered(x)) then
                id = to_doc(doc, x, name, parent)
            else
                id = doc%add(D_NULL, name, '', parent)
            end if
        end select
    end function

    !> Sets the components of obj from the object node id of doc.
    recursive subroutine from_doc(doc, id, obj, stat, msg)
        type(doc_t), intent(in)                  :: doc
        integer, intent(in)                      :: id
        class(*), intent(inout), target          :: obj
        integer, intent(out)                     :: stat
        character(:), allocatable, intent(inout) :: msg
        !private
        type(field_info), allocatable :: f(:)
        integer :: i, k

        stat = SERIAL_OK
        if (.not. is_registered(obj)) then
            stat = SERIAL_UNSUPPORTED
            msg = 'type not reflected'
            return
        end if
        f = fields(obj)
        k = doc%n(id)%first
        do while (k /= 0)
            if (.not. any([(f(i)%name == doc%n(k)%name, i=1, size(f))])) then
                stat = SERIAL_MISMATCH
                msg = type_name(obj) // ' has no component ' // doc%n(k)%name
                return
            end if
            k = doc%n(k)%next
        end do
        do i = 1, size(f)
            if (iand(f(i)%flags, SKIPPED) /= 0) cycle
            if (iand(f(i)%flags, FIELD_SETTABLE) == 0) cycle
            k = doc%kid_named(id, f(i)%name)
            if (k == 0) cycle
            if (doc%n(k)%kind == D_NULL) cycle
            select case (f(i)%rank)
            case (0)
                call read_scalar(doc, k, obj, f(i), stat, msg)
            case (1:3)
                call read_array(doc, k, obj, f(i), stat, msg)
            end select
            if (stat /= SERIAL_OK) then
                msg = type_name(obj) // '%' // f(i)%name // ': ' // msg
                return
            end if
        end do
    end subroutine

    !> Sets the scalar component f of obj from node k.
    recursive subroutine read_scalar(doc, k, obj, f, stat, msg)
        type(doc_t), intent(in)                  :: doc
        integer, intent(in)                      :: k
        class(*), intent(inout), target          :: obj
        type(field_info), intent(in)             :: f
        integer, intent(out)                     :: stat
        character(:), allocatable, intent(inout) :: msg
        !private
        class(*), allocatable :: tmp
        type(value_t) :: v
        integer(int64) :: iv
        real(real64) :: rv
        integer :: ios, st

        stat = SERIAL_OK
        st = META_OK
        associate(text => doc%n(k)%text)
            select case (f%type_name)
            case ('integer')
                read(text, *, iostat=ios) iv
                if (ios /= 0) then
                    call fail('not an integer: "' // text // '"')
                    return
                end if
                ! The kind is unknown here: set() refuses a value of another kind.
                call set(obj, f%name, int(iv, int32), st)
                if (st == META_TYPE_MISMATCH) call set(obj, f%name, iv, st)
                if (st == META_TYPE_MISMATCH) call set(obj, f%name, int(iv, int16), st)
                if (st == META_TYPE_MISMATCH) call set(obj, f%name, int(iv, int8), st)
            case ('real', 'double precision')
                read(text, *, iostat=ios) rv
                if (ios /= 0) then
                    call fail('not a number: "' // text // '"')
                    return
                end if
                call set(obj, f%name, rv, st)
                if (st == META_TYPE_MISMATCH) call set(obj, f%name, real(rv, real32), st)
            case ('logical')
                call set(obj, f%name, is_true(text), st)
            case ('character')
                call set(obj, f%name, text, st)
            case default
                ! A derived type: read into a copy of the current value, or
                ! into a new object when the component is not allocated, then
                ! set it.
                v = get(obj, f%name, st)
                if (st == META_OK) then
                    allocate(tmp, source=v%scalar)
                else
                    call create(qualified(f), tmp, stat=st)
                    if (st /= META_OK) then
                        call fail('cannot create a ' // f%type_name, SERIAL_UNSUPPORTED)
                        return
                    end if
                end if
                call from_doc(doc, k, tmp, stat, msg)
                if (stat /= SERIAL_OK) return
                call set(obj, f%name, tmp, st)
            end select
        end associate
        if (st /= META_OK) call fail('value of another type, kind or shape')
    contains
        subroutine fail(text, code)
            character(*), intent(in)      :: text
            integer, intent(in), optional :: code

            stat = SERIAL_MISMATCH
            if (present(code)) stat = code
            msg = text
        end subroutine
    end subroutine

    !> Sets the array component f of obj from the children of node k.
    recursive subroutine read_array(doc, k, obj, f, stat, msg)
        type(doc_t), intent(in)                  :: doc
        integer, intent(in)                      :: k
        class(*), intent(inout), target          :: obj
        type(field_info), intent(in)             :: f
        integer, intent(out)                     :: stat
        character(:), allocatable, intent(inout) :: msg
        !private
        class(*), allocatable :: tmp(:), proto
        type(value_t) :: v
        integer(int64), allocatable :: iv(:)
        real(real64), allocatable :: rv(:)
        logical, allocatable :: lv(:)
        character(:), allocatable :: cv(:)
        integer, allocatable :: leaf(:)
        integer :: n, m, j, c, ios, st, w, dims(3)

        stat = SERIAL_OK
        st = META_OK
        n = doc%n(k)%nkids
        if (doc%n(k)%kind /= D_ARRAY) then
            call fail('expected an array')
            return
        end if
        if (f%type_module == '') then
            dims = -1
            allocate(leaf(0))
            call leaves(k, 1)
            if (stat /= SERIAL_OK) return
            n = product(dims, dims >= 0)
            m = n                                   ! what the component holds
            if (iand(f%flags, FIELD_ALLOCATABLE) == 0) then
                v = get(obj, f%name, st)
                m = size(v%r1)
                if (n > m .or. (n < m .and. f%type_name == 'logical')) then
                    call fail('expected ' // int_text(int(m, int64)) // ' elements, got ' // int_text(int(n, int64)))
                    return
                end if
                dims(1) = m
            end if
        end if
        select case (f%type_name)
        case ('integer')
            allocate(iv(m), source=0_int64)
            do j = 1, n
                read(doc%n(leaf(j))%text, *, iostat=ios) iv(j)
                if (ios /= 0) then
                    call fail('not an integer: "' // doc%n(leaf(j))%text // '"')
                    return
                end if
            end do
            if (f%rank == 2) then
                call set(obj, f%name, reshape(int(iv, int32), dims(1:2), order=[2, 1]), st)
            else
                call set(obj, f%name, int(iv, int32), st)
                if (st == META_TYPE_MISMATCH) call set(obj, f%name, iv, st)
                if (st == META_TYPE_MISMATCH) call set(obj, f%name, int(iv, int16), st)
                if (st == META_TYPE_MISMATCH) call set(obj, f%name, int(iv, int8), st)
            end if
        case ('real', 'double precision')
            allocate(rv(m), source=0.0_real64)
            do j = 1, n
                if (doc%n(leaf(j))%kind == D_NULL) then
                    rv(j) = ieee_value(rv(j), ieee_quiet_nan)
                    cycle
                end if
                read(doc%n(leaf(j))%text, *, iostat=ios) rv(j)
                if (ios /= 0) then
                    call fail('not a number: "' // doc%n(leaf(j))%text // '"')
                    return
                end if
            end do
            select case (f%rank)
            case (1); call set(obj, f%name, rv, st)
            case (2); call set(obj, f%name, reshape(rv, dims(1:2), order=[2, 1]), st)
            case (3); call set(obj, f%name, reshape(rv, dims, order=[3, 2, 1]), st)
            end select
            if (st == META_TYPE_MISMATCH .and. f%rank == 1) call set(obj, f%name, real(rv, real32), st)
        case ('logical')
            allocate(lv(n))
            do j = 1, n
                lv(j) = is_true(doc%n(leaf(j))%text)
            end do
            call set(obj, f%name, lv, st)
        case ('character')
            w = 1
            do j = 1, n
                w = max(w, len(doc%n(leaf(j))%text))
            end do
            allocate(character(w) :: cv(m))
            cv = ''
            do j = 1, n
                cv(j) = doc%n(leaf(j))%text
            end do
            if (f%rank == 2) then
                call set(obj, f%name, reshape(cv, dims(1:2), order=[2, 1]), st)
            else
                call set(obj, f%name, cv, st)
            end if
        case default
            ! An array of a derived type: as for a scalar, through a copy of
            ! the current elements when they are as many as the document
            ! gives; else, for an allocatable array, through n new objects.
            v = get(obj, f%name, st)
            if (st == META_OK) then
                if (size(v%r1) == n) allocate(tmp, source=v%r1)
            end if
            if (.not. allocated(tmp)) then
                if (iand(f%flags, FIELD_ALLOCATABLE) == 0) then
                    call fail('expected ' // int_text(int(size(v%r1), int64)) // ' elements, got ' // &
                            int_text(int(n, int64)))
                    return
                end if
                call create(qualified(f), proto, stat=st)
                if (st /= META_OK) then
                    call fail('cannot create a ' // f%type_name, SERIAL_UNSUPPORTED)
                    return
                end if
                allocate(tmp(n), source=proto)
            end if
            c = doc%n(k)%first
            do j = 1, n
                call from_doc(doc, c, tmp(j), stat, msg)
                if (stat /= SERIAL_OK) return
                c = doc%n(c)%next
            end do
            call set(obj, f%name, tmp, st)
        end select
        if (st /= META_OK) call fail('value of another type, kind or shape')
    contains
        !> Lists the elements of the array node id, row by row; rows of a
        !> level have the same length.
        recursive subroutine leaves(id, level)
            integer, intent(in) :: id, level
            !private
            integer :: c, i

            if (doc%n(id)%kind /= D_ARRAY) call fail('expected an array of rows')
            if (dims(level) < 0) dims(level) = doc%n(id)%nkids
            if (dims(level) /= doc%n(id)%nkids) call fail('rows of different lengths')
            if (stat /= SERIAL_OK) return
            c = doc%n(id)%first
            if (level == f%rank) then
                leaf = [leaf, (0, i=1, dims(level))]
                do i = size(leaf) - dims(level) + 1, size(leaf)
                    leaf(i) = c
                    c = doc%n(c)%next
                end do
                return
            end if
            do while (c /= 0 .and. stat == SERIAL_OK)
                call leaves(c, level + 1)
                c = doc%n(c)%next
            end do
        end subroutine
        subroutine fail(text, code)
            character(*), intent(in)      :: text
            integer, intent(in), optional :: code

            stat = SERIAL_MISMATCH
            if (present(code)) stat = code
            msg = text
        end subroutine
    end subroutine

    !> The type of field f as module::type, for create(); its plain name when
    !> the module is not known.
    function qualified(f) result(name)
        type(field_info), intent(in) :: f
        character(:), allocatable    :: name

        if (f%type_module /= '') then
            name = f%type_module // '::' // f%type_name
        else
            name = f%type_name
        end if
    end function

    logical function is_true(text)
        character(*), intent(in) :: text

        select case (trim(adjustl(text)))
        case ('true', '.true.', 'T', 't', '1')
            is_true = .true.
        case default
            is_true = .false.
        end select
    end function

    function int_text(i) result(s)
        integer(int64), intent(in) :: i
        character(:), allocatable  :: s
        !private
        character(24) :: buf

        write(buf, '(i0)') i
        s = trim(buf)
    end function

    !> A real as a JSON number: the fewest significant digits that read back
    !> to the same value (59.99, not 59.990000000000002), without trailing
    !> zeros.
    function real_text(x, single) result(s)
        real(real64), intent(in)  :: x
        logical, intent(in)       :: single
        character(:), allocatable :: s
        !private
        character(:), allocatable :: mantissa, expo
        character(40) :: buf
        character(16) :: fmt
        real(real32) :: y32
        real(real64) :: y64
        integer :: e, d, ios

        if (abs(x) < 1e15_real64 .and. x == anint(x)) then
            s = int_text(int(x, int64)) // '.0'
            return
        end if
        do d = 1, merge(9, 17, single)
            write(fmt, '("(g0.",i0,")")') d
            if (single) then
                write(buf, fmt) real(x, real32)
                read(buf, *, iostat=ios) y32
                if (ios == 0 .and. y32 == real(x, real32)) exit
            else
                write(buf, fmt) x
                read(buf, *, iostat=ios) y64
                if (ios == 0 .and. y64 == x) exit
            end if
        end do
        s = trim(adjustl(buf))
        e = scan(s, 'eE')
        if (e > 0) then
            mantissa = s(:e - 1)
            expo = s(e:)
        else
            mantissa = s
            expo = ''
        end if
        if (index(mantissa, '.') > 0) then
            do while (mantissa(len(mantissa):) == '0')
                mantissa = mantissa(:len(mantissa) - 1)
            end do
            if (mantissa(len(mantissa):) == '.') mantissa = mantissa // '0'
            if (mantissa(1:1) == '.') mantissa = '0' // mantissa
            if (mantissa(1:2) == '-.') mantissa = '-0' // mantissa(2:)
        end if
        s = mantissa // expo
    end function

end module
