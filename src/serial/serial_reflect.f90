!> Maps a reflected object to a document tree and back, with the metafor
!> runtime API only: fields() lists the components, get() points at one,
!> set() writes one, create() makes an object. Nothing here knows the types.
!>
!> Derived from examples/serialization of metafor.f, MIT License,
!> Copyright (c) 2025 davidpfister. Changed here: rank-2 numbers (an array of
!> rows), null for a missing number (NaN), errors that name the path, unknown
!> members and values of the wrong type refused, set_path.
!>
!> Supported components: integer (int32, int64), real (real32, real64),
!> logical and character scalars and rank-1 arrays, rank-2 real arrays, and
!> components of a reflected type (scalars and rank-1 arrays, recursively).
!> A list of strings is an array of string_t (TEXT_TYPE).
module serial_reflect
    use, intrinsic :: iso_fortran_env, only: int32, int64, real32, real64
    use, intrinsic :: ieee_arithmetic, only: ieee_value, ieee_quiet_nan, ieee_is_finite
    use metafor, only: field_info, value_t, fields, get, set, create, is_registered, type_name, &
            META_OK, META_NOT_DEFINED, META_TYPE_MISMATCH, &
            FIELD_ALLOCATABLE, FIELD_POINTER, FIELD_POLYMORPHIC, FIELD_PROCEDURE
    use serial_doc
    implicit none
    private
    public :: to_doc, from_doc, set_node, json_type, is_skipped, TEXT_TYPE, TEXT_FIELD
    public :: SERIAL_OK, SERIAL_SYNTAX, SERIAL_MISMATCH, SERIAL_UNSUPPORTED

    integer, parameter :: SERIAL_OK = 0          !< Success.
    integer, parameter :: SERIAL_SYNTAX = 1      !< The text is not well-formed.
    integer, parameter :: SERIAL_MISMATCH = 2    !< A value does not fit its component.
    integer, parameter :: SERIAL_UNSUPPORTED = 3 !< The object or a component cannot be read.

    !> A type of this name with this one component stands for a JSON string.
    character(*), parameter :: TEXT_TYPE = 'string_t', TEXT_FIELD = 's'

    integer, parameter :: SKIPPED = FIELD_POINTER + FIELD_POLYMORPHIC + FIELD_PROCEDURE

contains

    ! ---- object to document ---------------------------------------------------

    !> Adds obj to doc as an object node named name, under parent (0: root).
    !! Unallocated components are left out, or null with nulls.
    recursive integer function to_doc(doc, obj, name, parent, nulls) result(id)
        type(doc_t), intent(inout)   :: doc
        class(*), intent(in), target :: obj
        character(*), intent(in)     :: name
        integer, intent(in)          :: parent
        logical, intent(in)          :: nulls
        !private
        type(field_info), allocatable :: f(:)
        type(value_t) :: v
        integer :: i, j, k, arr, row, st, c

        f = fields(obj)
        id = doc%add(D_OBJECT, name, '', parent)
        do i = 1, size(f)
            if (is_skipped(f(i))) cycle
            v = get(obj, i, st)
            if (st == META_NOT_DEFINED) then
                if (nulls) c = doc%add(D_NULL, f(i)%name, '', id)
                cycle
            end if
            if (st /= META_OK) cycle
            select case (v%rank)
            case (0)
                c = value_node(doc, v%scalar, f(i)%name, id, nulls)
            case (1)
                arr = doc%add(D_ARRAY, f(i)%name, '', id)
                do k = 1, size(v%r1)
                    c = value_node(doc, v%r1(k), '', arr, nulls)
                end do
            case (2)
                arr = doc%add(D_ARRAY, f(i)%name, '', id)
                do k = 1, size(v%r2, 1)
                    row = doc%add(D_ARRAY, '', '', arr)
                    do j = 1, size(v%r2, 2)
                        c = value_node(doc, v%r2(k, j), '', row, nulls)
                    end do
                end do
            end select
        end do
    end function

    !> Adds the scalar x to doc; a reflected derived type becomes an object.
    recursive integer function value_node(doc, x, name, parent, nulls) result(id)
        type(doc_t), intent(inout)   :: doc
        class(*), intent(in), target :: x
        character(*), intent(in)     :: name
        integer, intent(in)          :: parent
        logical, intent(in)          :: nulls
        !private
        type(value_t) :: v
        integer :: st

        select type (x)
        type is (integer(int32))
            id = doc%add(D_NUMBER, name, int_text(int(x, int64)), parent)
        type is (integer(int64))
            id = doc%add(D_NUMBER, name, int_text(x), parent)
        type is (real(real32))
            id = real_node(real(x, real64), .true.)
        type is (real(real64))
            id = real_node(x, .false.)
        type is (logical)
            if (x) then
                id = doc%add(D_BOOL, name, 'true', parent)
            else
                id = doc%add(D_BOOL, name, 'false', parent)
            end if
        type is (character(*))
            id = doc%add(D_STRING, name, x, parent)
        class default
            if (.not. is_registered(x)) then
                id = doc%add(D_NULL, name, '', parent)
            else if (type_name(x) == TEXT_TYPE) then
                v = get(x, TEXT_FIELD, st)
                if (st == META_OK) then
                    id = value_node(doc, v%scalar, name, parent, nulls)
                else
                    id = doc%add(D_STRING, name, '', parent)
                end if
            else
                id = to_doc(doc, x, name, parent, nulls)
            end if
        end select
    contains
        !> JSON has no NaN or infinity: null stands for a missing sample.
        integer function real_node(r, single) result(id)
            real(real64), intent(in) :: r
            logical, intent(in)      :: single

            if (ieee_is_finite(r)) then
                id = doc%add(D_NUMBER, name, real_text(r, single), parent)
            else
                id = doc%add(D_NULL, name, '', parent)
            end if
        end function
    end function

    ! ---- document to object ---------------------------------------------------

    !> Sets the components of obj from the object node id of doc. path names
    !! obj in messages. Members starting with "$" or "_" are comments.
    recursive subroutine from_doc(doc, id, obj, path, stat, msg)
        type(doc_t), intent(in)                  :: doc
        integer, intent(in)                      :: id
        class(*), intent(inout), target          :: obj
        character(*), intent(in)                 :: path
        integer, intent(out)                     :: stat
        character(:), allocatable, intent(inout) :: msg
        !private
        type(field_info), allocatable :: f(:)
        character(:), allocatable :: hint
        integer :: i, k

        stat = SERIAL_OK
        if (.not. is_registered(obj)) then
            stat = SERIAL_UNSUPPORTED
            msg = path // ': type not reflected'
            return
        end if
        if (doc%n(id)%kind /= D_OBJECT) then
            stat = SERIAL_MISMATCH
            msg = path // ': expected an object, got ' // described(doc, id)
            return
        end if
        f = fields(obj)
        k = doc%n(id)%first
        do while (k /= 0)
            i = field_named(f, doc%n(k)%name)
            if (i > 0) then
                call set_node(doc, k, obj, f(i), joined(path, f(i)%name), stat, msg)
            else if (scan(doc%n(k)%name, '$_') /= 1) then
                stat = SERIAL_MISMATCH
                hint = nearest(f, doc%n(k)%name)
                msg = joined(path, doc%n(k)%name) // ': unknown field'
                if (len(hint) > 0) msg = msg // ', did you mean "' // hint // '"?'
            end if
            if (stat /= SERIAL_OK) return
            k = doc%n(k)%next
        end do
    end subroutine

    !> Sets the component f of obj from node k; null leaves it as it is.
    recursive subroutine set_node(doc, k, obj, f, path, stat, msg)
        type(doc_t), intent(in)                  :: doc
        integer, intent(in)                      :: k
        class(*), intent(inout), target          :: obj
        type(field_info), intent(in)             :: f
        character(*), intent(in)                 :: path
        integer, intent(out)                     :: stat
        character(:), allocatable, intent(inout) :: msg

        stat = SERIAL_OK
        if (is_skipped(f)) then
            stat = SERIAL_UNSUPPORTED
            msg = path // ': cannot be read from JSON'
            return
        end if
        if (doc%n(k)%kind == D_NULL) return
        select case (f%rank)
        case (0)
            call read_scalar(doc, k, obj, f, path, stat, msg)
        case (1)
            call read_array(doc, k, obj, f, path, stat, msg)
        case (2)
            call read_matrix(doc, k, obj, f, path, stat, msg)
        end select
    end subroutine

    recursive subroutine read_scalar(doc, k, obj, f, path, stat, msg)
        type(doc_t), intent(in)                  :: doc
        integer, intent(in)                      :: k
        class(*), intent(inout), target          :: obj
        type(field_info), intent(in)             :: f
        character(*), intent(in)                 :: path
        integer, intent(out)                     :: stat
        character(:), allocatable, intent(inout) :: msg
        !private
        class(*), allocatable :: new
        type(value_t) :: v
        integer(int64) :: iv
        real(real64) :: rv
        integer :: st
        logical :: ok

        stat = SERIAL_OK
        ok = .true.
        st = META_OK
        select case (f%type_name)
        case ('integer')
            call int_of(doc, k, iv, ok)
            ! The kind is unknown here: set() refuses a value of another kind.
            if (ok) call set(obj, f%name, int(iv, int32), st)
            if (st == META_TYPE_MISMATCH) call set(obj, f%name, iv, st)
        case ('real', 'double precision')
            call real_of(doc, k, rv, ok)
            if (ok) call set(obj, f%name, rv, st)
            if (st == META_TYPE_MISMATCH) call set(obj, f%name, real(rv, real32), st)
        case ('logical')
            ok = doc%n(k)%kind == D_BOOL
            if (ok) call set(obj, f%name, doc%n(k)%text == 'true', st)
        case ('character')
            ok = doc%n(k)%kind == D_STRING
            if (ok) call set(obj, f%name, doc%n(k)%text, st)
        case default
            v = get(obj, f%name, st)
            if (st == META_NOT_DEFINED) then
                call create(qualified(f), new, stat=st)
                if (st == META_OK) call set(obj, f%name, new, st)
                if (st == META_OK) v = get(obj, f%name, st)
            end if
            if (st == META_OK) call from_doc(doc, k, v%scalar, path, stat, msg)
        end select
        if (.not. ok .or. st /= META_OK) call refuse(doc, k, f, path, stat, msg)
    end subroutine

    recursive subroutine read_array(doc, k, obj, f, path, stat, msg)
        type(doc_t), intent(in)                  :: doc
        integer, intent(in)                      :: k
        class(*), intent(inout), target          :: obj
        type(field_info), intent(in)             :: f
        character(*), intent(in)                 :: path
        integer, intent(out)                     :: stat
        character(:), allocatable, intent(inout) :: msg
        !private
        class(*), allocatable :: new, many(:)
        type(value_t) :: v
        integer(int64), allocatable :: iv(:)
        real(real64), allocatable :: rv(:)
        logical, allocatable :: lv(:)
        integer :: n, j, c, st
        logical :: ok

        stat = SERIAL_OK
        st = META_OK
        if (doc%n(k)%kind /= D_ARRAY) then
            call refuse(doc, k, f, path, stat, msg)
            return
        end if
        n = doc%n(k)%nkids
        c = doc%n(k)%first
        select case (f%type_name)
        case ('integer')
            allocate (iv(n))
            do j = 1, n
                call int_of(doc, c, iv(j), ok)
                if (.not. ok) exit
                c = doc%n(c)%next
            end do
            if (c == 0) call set(obj, f%name, int(iv, int32), st)
            if (st == META_TYPE_MISMATCH) call set(obj, f%name, iv, st)
        case ('real', 'double precision')
            allocate (rv(n))
            do j = 1, n
                call real_of(doc, c, rv(j), ok, missing=.true.)
                if (.not. ok) exit
                c = doc%n(c)%next
            end do
            if (c == 0) call set(obj, f%name, rv, st)
            if (st == META_TYPE_MISMATCH) call set(obj, f%name, real(rv, real32), st)
        case ('logical')
            allocate (lv(n))
            do j = 1, n
                if (doc%n(c)%kind /= D_BOOL) exit
                lv(j) = doc%n(c)%text == 'true'
                c = doc%n(c)%next
            end do
            if (c == 0) call set(obj, f%name, lv, st)
        case default
            ! n new objects, then each filled where it stands.
            call create(qualified(f), new, stat=st)
            if (st == META_OK) then
                allocate (many(n), source=new)
                call set(obj, f%name, many, st)
            end if
            if (st == META_OK) v = get(obj, f%name, st)
            if (st /= META_OK) then
                stat = SERIAL_UNSUPPORTED
                msg = path // ': cannot make ' // int_text(int(n, int64)) // ' ' // f%type_name
                return
            end if
            do j = 1, n
                if (f%type_name == TEXT_TYPE) then
                    if (doc%n(c)%kind /= D_STRING) exit
                    call set(v%r1(j), TEXT_FIELD, doc%n(c)%text, st)
                    c = doc%n(c)%next
                    cycle
                end if
                call from_doc(doc, c, v%r1(j), joined(path, int_text(int(j, int64))), stat, msg)
                if (stat /= SERIAL_OK) return
                c = doc%n(c)%next
            end do
        end select
        if (c /= 0) then
            ! Element j stopped the reading.
            stat = SERIAL_MISMATCH
            msg = joined(path, int_text(int(j, int64))) // ': expected ' // element_type(f) // ', got ' // described(doc, c)
        else if (st /= META_OK) then
            call refuse(doc, k, f, path, stat, msg)
        end if
    end subroutine

    !> A rank-2 real component from an array of rows of the same length.
    subroutine read_matrix(doc, k, obj, f, path, stat, msg)
        type(doc_t), intent(in)                  :: doc
        integer, intent(in)                      :: k
        class(*), intent(inout), target          :: obj
        type(field_info), intent(in)             :: f
        character(*), intent(in)                 :: path
        integer, intent(out)                     :: stat
        character(:), allocatable, intent(inout) :: msg
        !private
        real(real64), allocatable :: a(:, :)
        integer :: i, j, row, c, st
        logical :: ok

        stat = SERIAL_MISMATCH
        if (f%type_name /= 'real' .or. doc%n(k)%kind /= D_ARRAY .or. doc%n(k)%nkids == 0) then
            call refuse(doc, k, f, path, stat, msg)
            return
        end if
        row = doc%n(k)%first
        allocate (a(doc%n(k)%nkids, doc%n(row)%nkids))
        do i = 1, size(a, 1)
            if (doc%n(row)%kind /= D_ARRAY) then
                msg = joined(path, int_text(int(i, int64))) // ': expected a row of numbers, got ' // described(doc, row)
                return
            end if
            if (doc%n(row)%nkids /= size(a, 2)) then
                msg = joined(path, int_text(int(i, int64))) // ': expected ' // int_text(size(a, 2, int64)) // &
                      ' numbers as in the first row, got ' // int_text(int(doc%n(row)%nkids, int64))
                return
            end if
            c = doc%n(row)%first
            do j = 1, size(a, 2)
                call real_of(doc, c, a(i, j), ok, missing=.true.)
                if (.not. ok) then
                    msg = joined(joined(path, int_text(int(i, int64))), int_text(int(j, int64))) // &
                          ': expected a number, got ' // described(doc, c)
                    return
                end if
                c = doc%n(c)%next
            end do
            row = doc%n(row)%next
        end do
        call set(obj, f%name, a, st)
        if (st == META_TYPE_MISMATCH) call set(obj, f%name, real(a, real32), st)
        stat = SERIAL_OK
        if (st /= META_OK) call refuse(doc, k, f, path, stat, msg)
    end subroutine

    ! ---- values and messages ----------------------------------------------------

    pure logical function is_skipped(f)
        type(field_info), intent(in) :: f

        is_skipped = iand(f%flags, SKIPPED) /= 0
    end function

    subroutine int_of(doc, k, i, ok)
        type(doc_t), intent(in)     :: doc
        integer, intent(in)         :: k
        integer(int64), intent(out) :: i
        logical, intent(out)        :: ok
        !private
        integer :: ios

        i = 0
        ok = .false.
        if (doc%n(k)%kind /= D_NUMBER) return
        if (scan(doc%n(k)%text, '.eE') > 0) return
        read (doc%n(k)%text, *, iostat=ios) i
        ok = ios == 0 .and. abs(i) <= huge(1_int32)
    end subroutine

    !> The number of node k; with missing, null is a missing sample (NaN).
    subroutine real_of(doc, k, r, ok, missing)
        type(doc_t), intent(in)       :: doc
        integer, intent(in)           :: k
        real(real64), intent(out)     :: r
        logical, intent(out)          :: ok
        logical, intent(in), optional :: missing
        !private
        integer :: ios

        r = 0
        ok = .false.
        if (doc%n(k)%kind == D_NUMBER) then
            read (doc%n(k)%text, *, iostat=ios) r
            ok = ios == 0
        else if (present(missing) .and. doc%n(k)%kind == D_NULL) then
            r = ieee_value(r, ieee_quiet_nan)
            ok = .true.
        end if
    end subroutine

    subroutine refuse(doc, k, f, path, stat, msg)
        type(doc_t), intent(in)                  :: doc
        integer, intent(in)                      :: k
        type(field_info), intent(in)             :: f
        character(*), intent(in)                 :: path
        integer, intent(out)                     :: stat
        character(:), allocatable, intent(inout) :: msg

        stat = SERIAL_MISMATCH
        msg = path // ': expected ' // json_type(f) // ', got ' // described(doc, k)
    end subroutine

    !> The JSON type a component is read from, in words.
    function json_type(f) result(s)
        type(field_info), intent(in) :: f
        character(:), allocatable    :: s

        select case (f%rank)
        case (0); s = element_type(f)
        case (1); s = 'an array, each element ' // element_type(f)
        case default; s = 'an array of rows, each element ' // element_type(f)
        end select
    end function

    function element_type(f) result(s)
        type(field_info), intent(in) :: f
        character(:), allocatable    :: s

        select case (f%type_name)
        case ('integer'); s = 'an integer'
        case ('real', 'double precision'); s = 'a number'
        case ('logical'); s = 'true or false'
        case ('character', TEXT_TYPE); s = 'a string'
        case default; s = 'an object'
        end select
    end function

    function described(doc, k) result(s)
        type(doc_t), intent(in)   :: doc
        integer, intent(in)       :: k
        character(:), allocatable :: s

        select case (doc%n(k)%kind)
        case (D_NULL); s = 'null'
        case (D_STRING); s = '"' // doc%n(k)%text // '"'
        case (D_ARRAY); s = 'an array'
        case (D_OBJECT); s = 'an object'
        case default; s = doc%n(k)%text
        end select
    end function

    pure function joined(path, name) result(s)
        character(*), intent(in)  :: path, name
        character(:), allocatable :: s

        s = name
        if (len(path) > 0) s = path // '.' // name
    end function

    pure integer function field_named(f, name) result(i)
        type(field_info), intent(in) :: f(:)
        character(*), intent(in)     :: name

        do i = size(f), 1, -1
            if (len(f(i)%name) /= len(name)) cycle
            if (f(i)%name == name) return
        end do
    end function

    !> The field name closest to name, '' when none is close.
    function nearest(f, name) result(s)
        type(field_info), intent(in) :: f(:)
        character(*), intent(in)     :: name
        character(:), allocatable    :: s
        !private
        integer :: i, d, best

        s = ''
        best = max(1, len(name) / 3) + 1
        do i = 1, size(f)
            d = edits(f(i)%name, name)
            if (d >= best) cycle
            best = d
            s = f(i)%name
        end do
    end function

    !> The Levenshtein distance of a and b.
    pure integer function edits(a, b) result(d)
        character(*), intent(in) :: a, b
        !private
        integer :: row(0:len(b)), i, j, diag, up

        row = [(j, j=0, len(b))]
        do i = 1, len(a)
            diag = row(0)
            row(0) = i
            do j = 1, len(b)
                up = row(j)
                row(j) = min(up + 1, row(j - 1) + 1, diag + merge(0, 1, a(i:i) == b(j:j)))
                diag = up
            end do
        end do
        d = row(len(b))
    end function

    !> The type of field f as module::type, for create().
    function qualified(f) result(name)
        type(field_info), intent(in) :: f
        character(:), allocatable    :: name

        name = f%type_name
        if (f%type_module /= '') name = f%type_module // '::' // f%type_name
    end function

    function int_text(i) result(s)
        integer(int64), intent(in) :: i
        character(:), allocatable  :: s
        !private
        character(24) :: buf

        write (buf, '(i0)') i
        s = trim(buf)
    end function

    !> A finite real as a JSON number: the fewest significant digits that read
    !> back to the same value, without an exponent when that is readable.
    function real_text(x, single) result(s)
        real(real64), intent(in)  :: x
        logical, intent(in)       :: single
        character(:), allocatable :: s
        !private
        character(40) :: buf
        character(16) :: fmt
        character(:), allocatable :: digits
        real(real64) :: y
        integer :: d, e, k, ios

        if (abs(x) < 1e15_real64) then
            if (x == aint(x)) then
                s = int_text(int(x, int64))
                return
            end if
        end if
        do d = 0, 16
            write (fmt, '("(es40.",i0,"e3)")') d
            write (buf, fmt) abs(x)
            read (buf, *, iostat=ios) y
            if (ios /= 0) cycle
            if (y == abs(x)) exit
            if (single .and. real(y, real32) == real(abs(x), real32)) exit
        end do
        buf = adjustl(buf)
        k = index(buf, 'E')
        read (buf(k + 1:), *) e
        digits = buf(1:1) // buf(3:k - 1)
        if (e >= 0 .and. e < 15) then
            if (len(digits) <= e + 1) then
                s = digits // repeat('0', e + 1 - len(digits))
            else
                s = digits(:e + 1) // '.' // digits(e + 2:)
            end if
        else if (e < 0 .and. e >= -5) then
            s = '0.' // repeat('0', -e - 1) // digits
        else
            s = digits(1:1)
            if (len(digits) > 1) s = s // '.' // digits(2:)
            s = s // 'e' // int_text(int(e, int64))
        end if
        if (x < 0) s = '-' // s
    end function

end module
