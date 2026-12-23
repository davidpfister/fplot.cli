!> A small document tree: what JSON text parses to and is written from.
!>
!> Derived from examples/serialization of metafor.f, MIT License,
!> Copyright (c) 2025 davidpfister.
!>
!> Nodes live in one array and refer to each other by index (0: none). A node
!> has a kind, a name (the key of an object member, '' in an array) and, for
!> scalars, its text as written in the document.
module serial_doc
    implicit none
    private
    public :: doc_t, D_NULL, D_BOOL, D_NUMBER, D_STRING, D_ARRAY, D_OBJECT

    integer, parameter :: D_NULL = 0, D_BOOL = 1, D_NUMBER = 2, D_STRING = 3, D_ARRAY = 4, D_OBJECT = 5

    type :: dnode_t
        integer :: kind = D_NULL
        character(:), allocatable :: name, text
        integer :: first = 0, last = 0, next = 0, nkids = 0
    end type

    type :: doc_t
        type(dnode_t), allocatable :: n(:)
        integer :: count = 0
    contains
        procedure :: add
    end type

contains

    !> Creates a node, appended to the children of parent when parent > 0.
    integer function add(doc, kind, name, text, parent) result(id)
        class(doc_t), intent(inout) :: doc
        integer, intent(in)         :: kind, parent
        character(*), intent(in)    :: name, text
        !private
        type(dnode_t), allocatable :: tmp(:)
        integer :: k

        if (.not. allocated(doc%n)) allocate (doc%n(64))
        if (doc%count == size(doc%n)) then
            allocate (tmp(2 * size(doc%n)))
            do k = 1, doc%count
                tmp(k)%kind = doc%n(k)%kind
                tmp(k)%first = doc%n(k)%first
                tmp(k)%last = doc%n(k)%last
                tmp(k)%next = doc%n(k)%next
                tmp(k)%nkids = doc%n(k)%nkids
                call move_alloc(doc%n(k)%name, tmp(k)%name)
                call move_alloc(doc%n(k)%text, tmp(k)%text)
            end do
            call move_alloc(tmp, doc%n)
        end if
        doc%count = doc%count + 1
        id = doc%count
        doc%n(id)%kind = kind
        doc%n(id)%name = name
        doc%n(id)%text = text
        if (parent > 0) then
            if (doc%n(parent)%last == 0) then
                doc%n(parent)%first = id
            else
                doc%n(doc%n(parent)%last)%next = id
            end if
            doc%n(parent)%last = id
            doc%n(parent)%nkids = doc%n(parent)%nkids + 1
        end if
    end function

end module
