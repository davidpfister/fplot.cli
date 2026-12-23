!> JSON serialization of any reflected derived type.
!>
!>    text = to_json(obj)                  ! members in component order
!>    call from_json(text, obj, stat, msg) ! sets the components the text names
!>    call set_path(obj, 'axes.1.title', 'New title', stat, msg)
!>
!> Derived from examples/serialization of metafor.f, MIT License,
!> Copyright (c) 2025 davidpfister.
module json_serializer
    use metafor, only: is_registered, field_info, value_t, fields, get, set, META_OK
    use serial_doc
    use serial_reflect
    implicit none
    private
    public :: to_json, from_json, set_path
    public :: SERIAL_OK, SERIAL_SYNTAX, SERIAL_MISMATCH, SERIAL_UNSUPPORTED

    character(*), parameter :: NL = new_line('a')
    character(*), parameter :: BLANKS = ' ' // achar(9) // achar(10) // achar(13)

    !> Text that grows by doubling, so that a long document is not copied at
    !> each piece appended.
    type :: buffer_t
        character(:), allocatable :: s
        integer :: n = 0
    contains
        procedure :: put
    end type

contains

    !> The JSON text of obj, indented by two spaces; '' when obj is not
    !! reflected. With nulls, unallocated components are written as null.
    function to_json(obj, nulls) result(text)
        class(*), intent(in), target  :: obj
        logical, intent(in), optional :: nulls
        character(:), allocatable     :: text
        !private
        type(doc_t) :: doc
        type(buffer_t) :: out
        integer :: root
        logical :: all_fields

        text = ''
        if (.not. is_registered(obj)) return
        all_fields = .false.
        if (present(nulls)) all_fields = nulls
        root = to_doc(doc, obj, '', 0, all_fields)
        call emit(doc, root, 0, out)
        text = out%s(:out%n) // NL
    end function

    !> Sets the components of obj from a JSON object.
    !! stat: SERIAL_OK or an error code, with a message in msg.
    subroutine from_json(text, obj, stat, msg)
        character(*), intent(in)               :: text
        class(*), intent(inout), target        :: obj
        integer, intent(out)                   :: stat
        character(:), allocatable, intent(out) :: msg
        !private
        type(doc_t) :: doc
        integer :: root

        call parse(text, doc, root, msg)
        if (len(msg) == 0) then
            if (doc%n(root)%kind /= D_OBJECT) msg = 'not a JSON object'
        end if
        stat = SERIAL_SYNTAX
        if (len(msg) == 0) call from_doc(doc, root, obj, '', stat, msg)
    end subroutine

    !> Sets one component by its path: names and element numbers (from 1)
    !! joined by dots, such as axes.1.series.2.color. A string component takes
    !! value as it is; any other reads it as JSON.
    recursive subroutine set_path(obj, path, value, stat, msg, prefix)
        class(*), intent(inout), target        :: obj
        character(*), intent(in)               :: path, value
        integer, intent(out)                   :: stat
        character(:), allocatable, intent(out) :: msg
        character(*), intent(in), optional     :: prefix
        !private
        type(field_info), allocatable :: f(:)
        type(value_t) :: v
        type(doc_t) :: doc
        character(:), allocatable :: here, name, rest
        character(12) :: count
        integer :: i, j, k, st, ios

        stat = SERIAL_MISMATCH
        msg = ''
        call cut(path, name, rest)
        here = name
        if (present(prefix)) here = prefix // '.' // name
        f = fields(obj)
        do i = 1, size(f)
            if (f(i)%name == name) exit
        end do
        if (i > size(f) .or. len(name) == 0) then
            msg = here // ': unknown field'
            return
        end if

        if (len(rest) == 0) then
            if (f(i)%rank == 0 .and. f(i)%type_name == 'character') then
                k = doc%add(D_STRING, '', value, 0)
            else
                call parse(value, doc, k, msg)
                if (len(msg) > 0) then
                    msg = here // ': ' // msg
                    return
                end if
                if (doc%n(k)%kind == D_NULL) then
                    msg = here // ': null cannot unset a field'
                    return
                end if
            end if
            call set_node(doc, k, obj, f(i), here, stat, msg)
            return
        end if

        if (f(i)%type_module == '' .or. f(i)%rank > 1) then
            msg = here // ': has no fields; set it as a whole'
            return
        end if
        v = get(obj, i, st)
        if (st /= META_OK) then
            msg = here // ': not present in the figure'
            return
        end if
        if (f(i)%rank == 0) then
            call set_path(v%scalar, rest, value, stat, msg, here)
            return
        end if
        call cut(rest, name, rest)
        read (name, *, iostat=ios) j
        if (ios /= 0 .or. verify(name, '0123456789') /= 0) j = 0
        if (j < 1 .or. j > size(v%r1)) then
            write (count, '(i0)') size(v%r1)
            msg = here // ': no element "' // name // '", there are ' // trim(count) // ' (numbered from 1)'
            return
        end if
        here = here // '.' // name
        if (len(rest) == 0) then
            if (f(i)%type_name == TEXT_TYPE) then
                call set(v%r1(j), TEXT_FIELD, value, stat)
            else
                msg = here // ': name a field of it'
            end if
            return
        end if
        call set_path(v%r1(j), rest, value, stat, msg, here)
    end subroutine

    !> name: path up to its first dot; rest: what follows.
    subroutine cut(path, name, rest)
        character(*), intent(in)               :: path
        character(:), allocatable, intent(out) :: name
        character(:), allocatable, intent(inout) :: rest
        !private
        character(:), allocatable :: whole
        integer :: p

        whole = path
        p = index(whole, '.')
        if (p == 0) then
            name = whole
            rest = ''
        else
            name = whole(:p - 1)
            rest = whole(p + 1:)
        end if
    end subroutine

    ! ---- writing --------------------------------------------------------------

    subroutine put(self, text)
        class(buffer_t), intent(inout) :: self
        character(*), intent(in)       :: text
        !private
        character(:), allocatable :: tmp

        if (.not. allocated(self%s)) allocate (character(4096) :: self%s)
        if (self%n + len(text) > len(self%s)) then
            allocate (character(2 * (self%n + len(text))) :: tmp)
            tmp(:self%n) = self%s(:self%n)
            call move_alloc(tmp, self%s)
        end if
        self%s(self%n + 1:self%n + len(text)) = text
        self%n = self%n + len(text)
    end subroutine

    recursive subroutine emit(doc, id, ind, out)
        type(doc_t), intent(in)       :: doc
        integer, intent(in)           :: id, ind
        type(buffer_t), intent(inout) :: out
        !private
        integer :: c
        logical :: inline

        select case (doc%n(id)%kind)
        case (D_NULL)
            call out%put('null')
        case (D_BOOL, D_NUMBER)
            call out%put(doc%n(id)%text)
        case (D_STRING)
            call out%put(quoted(doc%n(id)%text))
        case (D_ARRAY)
            ! An array of scalars on one line; of objects or rows, one per line.
            inline = .true.
            c = doc%n(id)%first
            do while (c /= 0)
                if (doc%n(c)%kind == D_OBJECT .or. doc%n(c)%kind == D_ARRAY) inline = .false.
                c = doc%n(c)%next
            end do
            call out%put('[')
            c = doc%n(id)%first
            do while (c /= 0)
                if (.not. inline) call out%put(NL // repeat(' ', ind + 2))
                call emit(doc, c, ind + 2, out)
                c = doc%n(c)%next
                if (c /= 0) call out%put(',')
                if (c /= 0 .and. inline) call out%put(' ')
            end do
            if (.not. inline) call out%put(NL // repeat(' ', ind))
            call out%put(']')
        case (D_OBJECT)
            call out%put('{')
            c = doc%n(id)%first
            do while (c /= 0)
                call out%put(NL // repeat(' ', ind + 2) // quoted(doc%n(c)%name) // ': ')
                call emit(doc, c, ind + 2, out)
                c = doc%n(c)%next
                if (c /= 0) call out%put(',')
            end do
            if (doc%n(id)%nkids > 0) call out%put(NL // repeat(' ', ind))
            call out%put('}')
        end select
    end subroutine

    function quoted(s) result(q)
        character(*), intent(in)  :: s
        character(:), allocatable :: q
        !private
        character(6) :: u
        integer :: i, c

        q = '"'
        do i = 1, len(s)
            c = iachar(s(i:i))
            select case (c)
            case (34); q = q // '\"'
            case (92); q = q // '\\'
            case (10); q = q // '\n'
            case (13); q = q // '\r'
            case (9); q = q // '\t'
            case (0:8, 11:12, 14:31)
                write (u, '("\u",z4.4)') c
                q = q // u
            case default; q = q // s(i:i)
            end select
        end do
        q = q // '"'
    end function

    ! ---- reading --------------------------------------------------------------

    !> Parses the one value text holds. m: '' or an error.
    subroutine parse(text, doc, root, m)
        character(*), intent(in)               :: text
        type(doc_t), intent(inout)             :: doc
        integer, intent(out)                   :: root
        character(:), allocatable, intent(out) :: m
        !private
        integer :: p

        m = ''
        p = 1
        root = parse_value(text, p, doc, '', 0, m)
        if (len(m) > 0) return
        call skip_ws(text, p)
        if (p <= len(text)) m = 'text after the value at ' // where(text, p)
    end subroutine

    !> Parses the value at text(p:) into doc under parent; m: '' or an error.
    recursive integer function parse_value(text, p, doc, name, parent, m) result(id)
        character(*), intent(in)                 :: text, name
        integer, intent(inout)                   :: p
        type(doc_t), intent(inout)               :: doc
        integer, intent(in)                      :: parent
        character(:), allocatable, intent(inout) :: m
        !private
        character(:), allocatable :: key, s
        integer :: c, q

        id = 0
        call skip_ws(text, p)
        if (p > len(text)) then
            m = 'unexpected end of text'
            return
        end if
        select case (text(p:p))
        case ('{')
            id = doc%add(D_OBJECT, name, '', parent)
            p = p + 1
            call skip_ws(text, p)
            if (at(text, p, '}')) then
                p = p + 1
                return
            end if
            do
                call skip_ws(text, p)
                if (.not. at(text, p, '"')) then
                    m = 'expected a member name at ' // where(text, p)
                    return
                end if
                key = parse_string(text, p, m)
                if (len(m) > 0) return
                call skip_ws(text, p)
                if (.not. at(text, p, ':')) then
                    m = 'expected ":" at ' // where(text, p)
                    return
                end if
                p = p + 1
                c = parse_value(text, p, doc, key, id, m)
                if (len(m) > 0) return
                call skip_ws(text, p)
                if (at(text, p, ',')) then
                    p = p + 1
                else if (at(text, p, '}')) then
                    p = p + 1
                    return
                else
                    m = 'expected "," or "}" at ' // where(text, p)
                    return
                end if
            end do
        case ('[')
            id = doc%add(D_ARRAY, name, '', parent)
            p = p + 1
            call skip_ws(text, p)
            if (at(text, p, ']')) then
                p = p + 1
                return
            end if
            do
                c = parse_value(text, p, doc, '', id, m)
                if (len(m) > 0) return
                call skip_ws(text, p)
                if (at(text, p, ',')) then
                    p = p + 1
                else if (at(text, p, ']')) then
                    p = p + 1
                    return
                else
                    m = 'expected "," or "]" at ' // where(text, p)
                    return
                end if
            end do
        case ('"')
            s = parse_string(text, p, m)
            if (len(m) > 0) return
            id = doc%add(D_STRING, name, s, parent)
        case ('t', 'f', 'n')
            if (starts(text, p, 'true')) then
                id = doc%add(D_BOOL, name, 'true', parent)
                p = p + 4
            else if (starts(text, p, 'false')) then
                id = doc%add(D_BOOL, name, 'false', parent)
                p = p + 5
            else if (starts(text, p, 'null')) then
                id = doc%add(D_NULL, name, '', parent)
                p = p + 4
            else
                m = 'unexpected word at ' // where(text, p)
            end if
        case ('-', '0':'9')
            q = p
            do while (p <= len(text))
                if (index('+-0123456789.eE', text(p:p)) == 0) exit
                p = p + 1
            end do
            if (.not. is_number(text(q:p - 1))) then
                m = 'bad number "' // text(q:p - 1) // '" at ' // where(text, q)
                return
            end if
            id = doc%add(D_NUMBER, name, text(q:p - 1), parent)
        case default
            m = 'unexpected "' // text(p:p) // '" at ' // where(text, p)
        end select
    end function

    !> Whether s is a number as JSON writes them: -?int[.digits][e[+-]digits].
    pure logical function is_number(s)
        character(*), intent(in) :: s
        !private
        integer :: p, q

        is_number = .false.
        p = 1
        if (s(1:1) == '-') p = 2
        q = p
        call digits(p)
        if (p == q) return
        if (p - q > 1 .and. s(q:q) == '0') return
        if (p <= len(s)) then
            if (s(p:p) == '.') then
                p = p + 1
                q = p
                call digits(p)
                if (p == q) return
            end if
        end if
        if (p <= len(s)) then
            if (scan(s(p:p), 'eE') == 0) return
            p = p + 1
            if (p <= len(s)) then
                if (scan(s(p:p), '+-') > 0) p = p + 1
            end if
            q = p
            call digits(p)
            if (p == q) return
        end if
        is_number = p > len(s)
    contains
        pure subroutine digits(p)
            integer, intent(inout) :: p

            do while (p <= len(s))
                if (verify(s(p:p), '0123456789') /= 0) exit
                p = p + 1
            end do
        end subroutine
    end function

    !> The string starting at the quote text(p:p), unescaped; p moves past it.
    function parse_string(text, p, m) result(s)
        character(*), intent(in)                 :: text
        integer, intent(inout)                   :: p
        character(:), allocatable, intent(inout) :: m
        character(:), allocatable                :: s
        !private
        integer :: code, low

        s = ''
        p = p + 1
        do while (p <= len(text))
            select case (text(p:p))
            case ('"')
                p = p + 1
                return
            case ('\')
                if (p + 1 > len(text)) exit
                p = p + 1
                select case (text(p:p))
                case ('"', '\', '/'); s = s // text(p:p)
                case ('n'); s = s // achar(10)
                case ('r'); s = s // achar(13)
                case ('t'); s = s // achar(9)
                case ('b'); s = s // achar(8)
                case ('f'); s = s // achar(12)
                case ('u')
                    code = hex4(text, p + 1)
                    p = p + 4
                    if (code >= 55296 .and. code < 56320) then
                        ! The first half of a surrogate pair.
                        low = -1
                        if (starts(text, p + 1, '\u')) low = hex4(text, p + 3)
                        if (low >= 56320 .and. low < 57344) then
                            code = 65536 + (code - 55296) * 1024 + (low - 56320)
                            p = p + 6
                        else
                            code = -1
                        end if
                    end if
                    if (code < 0) then
                        m = 'bad \u escape at ' // where(text, p)
                        return
                    end if
                    s = s // utf8(code)
                case default
                    m = 'bad escape at ' // where(text, p)
                    return
                end select
                p = p + 1
            case default
                s = s // text(p:p)
                p = p + 1
            end select
        end do
        m = 'unterminated string'
    end function

    !> The value of the four hexadecimal digits at text(p:), -1 if they are not.
    pure integer function hex4(text, p) result(code)
        character(*), intent(in) :: text
        integer, intent(in)      :: p

        code = -1
        if (p + 3 > len(text)) return
        if (verify(text(p:p + 3), '0123456789abcdefABCDEF') /= 0) return
        read (text(p:p + 3), '(z4)') code
    end function

    pure function utf8(code) result(s)
        integer, intent(in)       :: code
        character(:), allocatable :: s

        if (code < 128) then
            s = char(code)
        else if (code < 2048) then
            s = char(192 + code / 64) // char(128 + mod(code, 64))
        else if (code < 65536) then
            s = char(224 + code / 4096) // char(128 + mod(code / 64, 64)) // char(128 + mod(code, 64))
        else
            s = char(240 + code / 262144) // char(128 + mod(code / 4096, 64)) // &
                char(128 + mod(code / 64, 64)) // char(128 + mod(code, 64))
        end if
    end function

    pure subroutine skip_ws(text, p)
        character(*), intent(in) :: text
        integer, intent(inout)   :: p

        do while (p <= len(text))
            if (index(BLANKS, text(p:p)) == 0) exit
            p = p + 1
        end do
    end subroutine

    pure logical function at(text, p, c)
        character(*), intent(in) :: text, c
        integer, intent(in)      :: p

        at = .false.
        if (p <= len(text)) at = text(p:p) == c
    end function

    pure logical function starts(text, p, word)
        character(*), intent(in) :: text, word
        integer, intent(in)      :: p

        starts = .false.
        if (p + len(word) - 1 <= len(text)) starts = text(p:p + len(word) - 1) == word
    end function

    !> 'line L, column C' of position p.
    function where(text, p) result(s)
        character(*), intent(in)  :: text
        integer, intent(in)       :: p
        character(:), allocatable :: s
        !private
        character(40) :: buf
        integer :: i, line, col

        line = 1
        col = 1
        do i = 1, min(p, len(text) + 1) - 1
            if (text(i:i) == achar(10)) then
                line = line + 1
                col = 1
            else
                col = col + 1
            end if
        end do
        write (buf, '("line ",i0,", column ",i0)') line, col
        s = trim(buf)
    end function

end module
