---
name: modern-fortran
description: Write, review, document, build and test modern Fortran (2008/2018) libraries and tools with fpm on Windows and Linux, using gfortran, ifx or lfortran. Use for .f90/.F90 sources, fpm.toml manifests, Doxygen comments, or compiler, PATH and linker problems.
---

# Modern Fortran: conventions, documentation and builds

Conventions distilled from the [fpx](https://github.com/davidpfister/fpx.f) preprocessor, written to be reused in any Fortran project. Copy this file as is, or as `SKILL.md` for a coding agent.

In an existing project, its own conventions win. Match the surrounding code, and keep restyling separate from functional changes.

**Contents:** [Workflow](#1-workflow) · [Code style](#2-code-style) · [Design](#3-design) · [Compiler pitfalls](#4-portability-and-compiler-pitfalls) · [Documentation](#5-documentation) · [Project setup](#6-project-setup-with-fpm) · [Builds](#7-building) · [Tests](#8-testing) · [Checklist](#9-checklist-before-committing)

## 1. Workflow

1. Read `fpm.toml`, the CI workflow and one representative module before writing code.
2. For a bug, write the failing test first.
3. Make the smallest change that solves the problem. One feature or fix per pull request.
4. Build and test with runtime checks, with at least two compilers when they are available.
5. Update the Doxygen comments in the same change as the code.
6. Report what was run and what was not. A build that links is not a test that passes.

## 2. Code style

### Layout

- Free form, 4 spaces per level, no tabs. The contents of `module`, `contains`, `interface` and `type` are indented.
- 132 columns at most. Trailing `!<` comments are the only lines tolerated beyond that.
- Continuation lines are indented by 8 spaces, with `&` right after the text, not aligned at the margin.
- One blank line between procedures, never two in a row. No trailing whitespace.
- Lowercase keywords and intrinsics.
- `end if`, `end do`, `end select`: two words. **End statements are not named**: `end subroutine`, `end function`, `end module`.
- `==`, `/=`, `<`, `>=`, never `.eq.` or `.lt.`. Spaces around binary operators, none around `=` in keyword arguments: `index(path, '.', back=.true.)`.
- Array constructors use `[ ]`, not `(/ /)`.
- Single quotes for strings; double quotes when the text contains a single quote.
- Always write `::` in declarations. Align the `::` within the argument list.

### Names

| Entity | Convention | Example |
|---|---|---|
| Source file | lowercase, one module per file | `path.f90` |
| Module | `<project>_<file>` | `fpx_path` |
| Procedure, variable, type | `snake_case`, no `_t` suffix | `split_path`, `run_state` |
| Named constant | `UPPER_CASE` | `MAX_COND_DEPTH` |
| Logical function | reads as a predicate | `is_absolute`, `is_defined` |
| Specific procedure of a generic | `<type>_<operation>` or `<operation>_<types>` | `string_trim`, `join_string_character` |
| Directive or event handler | `handle_<name>` | `handle_include` |
| Subroutine form of a character function | `<name>_to` | `filename_to` |
| Function result | `res` | `result(res)` |

Names from an external API keep their original spelling (`CreateToolhelp32Snapshot`, `dwSize`).

### Modules

- `implicit none; private` on one line, then an explicit `public ::` list, or the `public` attribute on types and constants.
- `use, intrinsic ::` for `iso_fortran_env` and `iso_c_binding`.
- Prefer `only:` for intrinsic and third-party modules, and wherever names could clash. A plain `use` is accepted between modules of the same project.
- Every `interface` body has its own `implicit none`, plus `import`.

### Procedures

- Every dummy argument has an `intent`, except procedure arguments and `value` arguments.
- Declare arguments first, in call order. Then write the marker comment `!private`, then the local variables.
- Functions have no side effects and use `result(res)`. Use a subroutine to modify arguments.
- Mark procedures `pure` or `elemental` whenever possible, and `recursive` whenever a call chain can come back to them.
- Take text as `character(*), intent(in)`; return or store it as `character(:), allocatable`.
- Return early instead of nesting. Use `cycle` and `exit` in loops.

### Template

```fortran
!> @file
!! @defgroup group_extension Extension
!! Extraction of file extensions.
!!
!! Works on the text of a path only: the file does not need to exist.
!!
!! @section extension_examples Examples
!! @code{.f90}
!! character(:), allocatable :: ext
!!
!! call extension_to(ext, 'archive.tar.gz')
!! print *, ext    ! gz
!! @endcode
module demo_extension
    implicit none; private

    public :: extension_to

    character(*), parameter :: SEPARATORS = '/\'  !< Directory separators

contains

    !> Returns the extension of a path in `res`.
    !!
    !! The extension is what follows the last dot of the filename. A dot in a
    !! directory name is ignored, and the result is empty without extension.
    !!
    !! @param[out] res      Extension, without the dot
    !! @param[in]  filepath Full or relative path
    !! @param[in]  keepdot  Optional; include the dot when `.true.`
    !!
    !! @ingroup group_extension
    pure subroutine extension_to(res, filepath, keepdot)
        character(:), allocatable, intent(out)  :: res
        character(*), intent(in)                :: filepath
        logical, intent(in), optional           :: keepdot
        !private
        integer :: first

        res = ''
        first = index(filepath, '.', back=.true.)
        if (first <= scan(filepath, SEPARATORS, back=.true.)) return

        res = trim(filepath(first + 1:))
        if (present(keepdot)) then
            if (keepdot) res = '.' // res
        end if
    end subroutine
end module
```

### Avoid

`goto`, `common`, `equivalence`, implicit typing, fixed form, literal kinds such as `real(8)` or `real*8` (use `real64`, `c_int`...), assumed-size arrays outside C bindings, and magic numbers.

## 3. Design

- **Allocatable before pointer.** Allocatables are freed automatically and cannot leak.
- **Pass state explicitly.** Group everything that changes during a run in one derived type, create it in the entry point, and pass it down. Keep module variables for settings that are only read during a run.
- **A library never stops the program that embeds it.** Report a diagnostic, count it, and let the caller decide. Only the command-line program calls `stop`.
- **Diagnostics go to standard error**, never mixed with the output of the tool. The program exits with a nonzero status when an error was reported.
- **Limits are initial capacities.** Grow buffers instead of truncating silently. If a hard limit is needed, report when it is reached.
- **Break circular dependencies with interfaces.** Declare the callback's `interface` in a low-level module and pass the procedure as an argument.
- **Generic names for one concept.** Use an `interface` with several `module procedure`s, not `join_cs`, `join_sc`... in the public API.
- **Comments explain why.** A workaround names the compiler and the bug (`GCC PR 113797`), so that it can be removed later.

### Files and I/O

- `open(newunit=u, ...)`, never a fixed unit number.
- Use `iostat=`, and `iomsg=` when the message is shown, on anything that depends on user input. Close the unit on every exit path.
- Check that the input and output are not the same file before opening the output.

## 4. Portability and compiler pitfalls

### Traps of the language

- **`.and.` and `.or.` do not guarantee short-circuit evaluation.** Nest the tests:

  ```fortran
  if (present(flag)) then
      if (flag) call run()
  end if
  ```

  The same holds for `allocated(x)` followed by an access to `x`, and for a bounds test followed by an indexing.
- **Deep recursion and big temporaries exhaust the stack.** ifx gives programs a 1 MB stack on Windows. Keep calls that build large temporaries (diagnostics, string concatenations) out of recursive procedures, in a non-recursive helper.
- **An initializer in a procedure implies `save`.** `integer :: n = 0` keeps its value between calls. Declare, then assign.
- **Substrings can go out of bounds silently.** Test the length before `s(1:1)`, and run the tests with bounds checking.
- `random_number` is a subroutine, and `pi` is not an intrinsic.
- No I/O to external units in a `pure` procedure. Declarations come before executable statements; open a `block` to declare later.

### Thread safety with gfortran

These two cases (seen up to gfortran 15.2) give wrong results or crashes when threads run the same code. They compile without a warning.

| Construct | What gfortran does | Do instead |
|---|---|---|
| Call of a function returning `character(:), allocatable` | keeps the result length in a static variable of the caller (GCC PR 113797) | a subroutine with an `intent(out)` argument (`*_to`), or a result length given by an expression |
| `write(formatted)` binding on a derived type | makes every local variable of that type, and of its extensions, static | leave the binding out: `#ifndef __GFORTRAN__` |

A convenience function may stay in the public API as a thin wrapper around its `*_to` subroutine, provided that the library itself only calls the subroutine. To find hidden static variables, compile with `-fdump-tree-original` and look for `static` in the dump. In fpx, `tools/check-thread-safety.sh` automates this.

For an intentional per-thread cache, use `save` together with `!$omp threadprivate`.

### Platform code

- Select it with `#ifdef _WIN32`. **gfortran does not predefine `_WIN32`**, so define it in the build (see [section 6](#6-project-setup-with-fpm)).
- `__GFORTRAN__`, `__INTEL_COMPILER` and `__LFORTRAN__` identify the compiler.
- gfortran's preprocessor runs in traditional mode, without `#` and `##`. Give such macros a `__GFORTRAN__` branch.
- Traditional mode also joins a macro result to the text that follows it (`ID(x)y` gives `xy`). A standard C preprocessor gives `x y`. Join names with `##` only.
- The operands of `##` are not expanded. To paste the result of another macro, or to nest calls, go through a second macro:

  ```fortran
  #define CONCAT_(a, b) a##b
  #define CONCAT(a, b) CONCAT_(a, b)

  integer :: CONCAT(CONCAT(var_, KIND_NAME), 8)   ! var_int8 with KIND_NAME = int
  ```

  With a single `#define CONCAT(a, b) a##b`, the outer call pastes `)` and `8`, which is an error.
- In sources that go through a C preprocessor, never write `/*` or `*/`, even in a string or a `!` comment: the preprocessor may take it as a C comment.
- Do not pass quoted strings as macros on the command line. Shells treat the quotes differently: pass integers.
- Bind to C with `bind(C, name='...')` and `iso_c_binding` kinds. End strings with `c_null_char`.

## 5. Documentation

Documentation is written in Doxygen comments, next to the code. It serves users, who need to know what a feature does and how to call it, and maintainers, who need the reasons behind it.
Use [foxygen](https://github.com/davidpfister/foxygen) template. 
### Rules

- Describe **observable behavior**: what the feature does, why it exists, how it is meant to be used. Do not narrate the implementation.
- Explain the behavior **before** the parameters.
- Full sentences, present tense, active voice: "Expands the loop body", not "This function is used to expand...".
- `!>` opens a block, `!!` continues it, `!<` documents a component or constant on its own line.
- The first sentence is the summary. Do not write `@brief`.
- **Every public symbol ends with `@ingroup group_<name>`.** The group must exist: a misspelled name only produces a warning.
- Hide internals with `@private`, or `@cond` ... `@endcond`. Never put them in a public group.
- Plain comments (`!`) explain non-obvious code inside procedures.

### What to document

| Entity | Content |
|---|---|
| Module | `@file`, `@defgroup`, summary, purpose, features as a list, guarantees and limits, `@section <name>_examples Examples` |
| Derived type | role and semantics, relations with other types, constructors with their arguments, an example; `!<` on each component |
| Generic interface | the abstraction, the supported overloads, guarantees; not a repetition of the name |
| Procedure | summary, behavior, `@param[in]`/`[out]`/`[inout]`, `@return` with its meaning (not only its type), side effects, edge cases |
| Callback interface | why it exists, who implements it, when it is called |
| Constant | meaning, and what happens when a limit is reached |

Order examples from basic to realistic. Put them in `@code{.f90}` ... `@endcode`, and show the expected result in a comment (`! --> 'foo'`). Use `@note` for guarantees and warnings, and `@ref` or `@link ... @endlink` for cross-references.

The [template](#template) shows a documented module and procedure. A generic interface looks like this:

```fortran
!> Joins two path components with the platform separator.
!!
!! Accepts any combination of `character(*)` and `string` arguments.
!!
!! @b Examples
!! @code{.f90}
!! p = join('/usr', 'bin')    ! --> '/usr/bin'
!! @endcode
!!
!! @ingroup group_path
interface join
    module procedure :: join_character_character
    module procedure :: join_string_character
end interface
```

### Doxygen settings

```
OPTIMIZE_FOR_FORTRAN   = YES
EXTENSION_MAPPING      = f=FortranFixed f90=FortranFree F90=FortranFree inc=FortranFree
JAVADOC_AUTOBRIEF      = NO
QT_AUTOBRIEF           = NO
EXTRACT_ALL            = NO
EXTRACT_PRIVATE        = NO
WARN_IF_UNDOCUMENTED   = YES
WARN_IF_DOC_ERROR      = YES
WARN_IF_INCOMPLETE_DOC = YES
```

Read the warnings after each build: unknown groups, unresolved references and undocumented parameters appear there and nowhere else. Keep the generated site out of git, and publish it from CI with a pinned Doxygen version.

### Instructions for an agent that documents existing code

> Document the public API of this file in Doxygen, following the rules above. Infer the intent from the implementation, its callers and its tests. Only add or replace comments: do not change executable statements or signatures. Explain the behavior before the parameters. Order examples from simple to realistic. If the behavior is unclear, say so instead of guessing.

## 6. Project setup with fpm

```
app/      main program: arguments, exit status, nothing else
src/      library, one module per file
include/  .inc files
tests/    one program per suite, plus input (.F90) and expected output (.ref) files
.dox/     Doxyfile, articles
fpm.toml  manifest
```

```toml
name = "demo"
version = "0.1.0"

[build]
auto-executables = false
auto-tests = false
auto-examples = false

[library]
source-dir = "src"
include-dir = ["include"]

[fortran]
implicit-external = false

[preprocess]
cpp.suffixes = ["F90", "f90"]
cpp.macros = ["_FPM"]

# gfortran does not predefine _WIN32 (requires fpm >= 0.13)
[features]
platform.windows.preprocess.cpp.macros = ["_WIN32"]

[profiles]
default = ["platform"]

[[test]]
name = "test_path"
source-dir = "tests"
main = "test_path.f90"

[extra.fortitude.check]
select = ["C", "E", "S"]
ignore = ["S001", "S061", "C121", "C003", "C072"]
line-length = 132
```

- With the auto-discovery turned off, declare each program in an `[[executable]]` or `[[test]]` table.
- Defining `[profiles]` replaces fpm's default flags. Pass the debugging flags on the command line.
- The ignored lint rules match the style above: `S061` asks for named end statements, `C121` for `only:` on every `use`, `S001` checks the line length.
- `fortitude check ./src` lints, and `codee format ./src` formats (settings in `.codee-format`). Look at the diff after `fortitude check --fix`.

## 7. Building

| Compiler | Works from | Needs | Runtime checks |
|---|---|---|---|
| gfortran (MSYS2) | PowerShell, cmd, Git Bash | MSYS2 first on `PATH` in Git Bash | `-g -fcheck=all -fbacktrace` |
| ifx | cmd script | MSVC and Intel environments | `/check:bounds /traceback` |
| lfortran | cmd script | MSVC environment and conda | on by default for array shapes |

The recipes below were tested on Windows 11 in December 2026 with fpm 0.14, gfortran 15.2, ifx 2024.2, lfortran 0.69 and Visual Studio 2019. Adapt the versions in the paths.

**The usual cause of trouble is `PATH` order.** Git Bash puts its own directories first, and two of them hide what the compilers need:

| Git Bash provides | It hides | Symptom |
|---|---|---|
| DLLs in `Git\ucrt64\bin` | the MSYS2 DLLs of the same name | gfortran stops with an internal compiler error, even on a trivial file |
| `link` in `Git\usr\bin` (a coreutils command) | the MSVC linker `link.exe` | `link: extra operand ...` with ifx or lfortran |

Check with `which -a gfortran link` in Git Bash, or `where link.exe` in cmd: the first line is the one used.

### gfortran

From PowerShell or cmd, no preparation is needed if `C:\msys64\mingw64\bin` is on `PATH`:

```powershell
fpm test --flag "-g -fcheck=all -fbacktrace -ffree-line-length-none"
```

From Git Bash, put MSYS2 first:

```bash
export PATH="/c/msys64/mingw64/bin:$PATH"
fpm test --flag "-g -fcheck=all -fbacktrace -ffree-line-length-none"
```

- Do **not** also prepend `C:\msys64\usr\bin`: the shell commands that fpm runs then fail with "Access is denied".
- `-ffree-line-length-none` is for macros that expand to lines longer than 132 columns.

### ifx

ifx needs the MSVC linker and the Intel libraries. Intel's `setvars.bat` can fail when it does not find `vswhere`, so this script sets the environment directly. Save it as `build-ifx.cmd` at the project root:

```bat
@echo off
call "C:\Program Files (x86)\Microsoft Visual Studio\2019\Professional\VC\Auxiliary\Build\vcvars64.bat" >nul
set "ONEAPI=C:\Program Files (x86)\Intel\oneAPI\compiler\2024.2"
set "LIB=%ONEAPI%\lib;%LIB%"
set "PATH=%VCToolsInstallDir%bin\Hostx64\x64;%ONEAPI%\bin;%PATH%"
cd /d "%~dp0"
fpm test --compiler ifx --flag "/check:bounds /traceback"
```

- The order matters: call `vcvars64.bat` first, then prepend the MSVC directory again, so that its `link.exe` comes before the one of Git.
- A missing `LIB` entry shows up as `cannot open file 'ifmodintr.lib'`.
- The message `'vswhere.exe' is not recognized` from `vcvars64.bat` is harmless.
- From Git Bash, give the full path: `cmd //c "$(cygpath -w "$PWD/build-ifx.cmd")"`. A bare script name may not be found.
- On Linux, `source /opt/intel/oneapi/setvars.sh`, then use `-check bounds -traceback`.

### lfortran

lfortran is installed in the conda environment `fortran`. It targets MSVC, so it needs the MSVC linker too. Save this as `build-lfortran.cmd`:

```bat
@echo off
call "C:\Program Files (x86)\Microsoft Visual Studio\2019\Professional\VC\Auxiliary\Build\vcvars64.bat" >nul
set "PATH=%VCToolsInstallDir%bin\Hostx64\x64;%PATH%;%USERPROFILE%\miniconda3\envs\fortran\Library\bin"
cd /d "%~dp0"
fpm test --compiler lfortran --flag "--realloc-lhs-arrays"
```

- The conda directory goes **last**, so that its DLLs and tools do not hide those of the other compilers. The environment does not contain fpm: it comes from MSYS2 here.
- For a quick check, `conda run -n fortran lfortran --version` is enough. `conda activate fortran` alone does not provide the linker.
- **`--realloc-lhs-arrays` is required** for code that relies on Fortran 2003 reallocation on assignment, such as `list = [list, item]`. Without it, the program stops with "Array shape mismatch in assignment".
- lfortran is still alpha software. Use it as an additional check on portability, not as the reference. It compiles all of fpx v1.2.2, but 3 of the 7 test suites have failures.

The same conda environment also provides `fortitude` (in `Scripts`) and `flang`. flang was not tested here.

### gfortran on Windows: prefer the MSVCRT runtime

MinGW-w64 builds of gfortran exist for two C runtimes: MSVCRT (MSYS2 `mingw64`, the `msvcrt` archives of mingw-builds) and UCRT (MSYS2 `ucrt64`, the `ucrt` archives, and what `fortran-lang/setup-fortran` installs on Windows runners). Up to GCC 16, with UCRT, each formatted `read` or `write` restores the locale through freed memory ([GCC PR 128183](https://gcc.gnu.org/PR128183), fixed for GCC 17). Programs then crash at random, with a `SIGSEGV` in `st_read_done` or `st_write_done`, and an unrelated commit seems to cause it. In CI, install a pinned MSVCRT build on Windows instead, and verify its checksum.

### Problems common to all compilers

- **Stale binaries.** After a change in `src/`, fpm may keep old test executables, and after a change of a derived type, old test objects. The results are then wrong, or the tests crash. Remove the build directory before trusting a result: `fpm clean --all`.
- **"Access is denied" on a program that was just built** comes from the security software of the machine, not from the compiler. Tests that compile and then run a program can fail this way.
- fpm keeps one build directory per compiler and set of flags, so compilers can be alternated without cleaning.
- **A crash that only happens in CI** can be located without debug information. The backtrace that libgfortran prints gives each return address minus 1, and each module is loaded at an address aligned on 64 KiB. Download the same compiler, and look for the low 16 bits of each address, plus 1, just after a `call` in `objdump -d` of the same module.

## 8. Testing

- One test program per area, declared in `fpm.toml`. It must exit with a nonzero status on failure, or CI will not see it.
- fpx uses the header-only macros of [`assertion.inc`](https://github.com/davidpfister/fortiche/tree/master/src/assertion), in the style of GoogleTest:

  ```fortran
  #include <assertion.inc>
  TESTPROGRAM(test_path)
      ! Regression test for #12: a dot in a directory name is not an extension.
      TEST('extension')
          use demo_extension

          character(:), allocatable :: ext

          call extension_to(ext, 'a.b/file')
          EXPECT_EQ(len(ext), 0)
          call extension_to(ext, 'a.b/file.txt')
          EXPECT_STREQ(ext, 'txt')
      END_TEST
  END_TESTPROGRAM
  ```

  `EXPECT_*` continues after a failure, `ASSERT_*` stops.
- For text output, compare a generated file with a reference file (`case.F90` and `case.ref`), line by line, including the number of lines. Review a changed `.ref` file like code.
- Each bug fix comes with a regression test, and a comment that names the bug.
- Cover the edges: empty input, missing final newline, unclosed constructs, nesting beyond the limit, unallocated arguments.
- Tests that need files create them and delete them.
- In CI, run gfortran on Linux, macOS and Windows (MSVCRT build, see [section 7](#gfortran-on-windows-prefer-the-msvcrt-runtime)), and ifx on Linux.

## 9. Checklist before committing

- [ ] `implicit none; private`, and an explicit public API.
- [ ] `intent` on every argument; `pure` where possible.
- [ ] No test that relies on short-circuit evaluation, and no local variable with an initializer by accident.
- [ ] No new mutable module variable. No call of a deferred-length character function in code that threads may run.
- [ ] Public symbols documented, with a valid `@ingroup`. No new Doxygen warning.
- [ ] A test for the new behavior, with old test binaries removed.
- [ ] Tests pass with runtime checks, with two compilers if possible.
- [ ] No generated file (`build/`, `*.mod`, documentation site) in the commit.
