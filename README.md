<!--! @mainpage -->
<h1 class="title">
    <span class="name">FPLOT</span>
    <br>
    <span class="text">fplotlib figures as JSON</span>
    <br>
    <span class="tagline">
    Save the figures of a Fortran program, and draw them from the command line.
    </span>
</h1>
<br>

<div class="actions">
    <div class="action">
        <a class="button medium brand" href="index.html#autotoc_md2">Get Started</a>
    </div>
    <div class="action">
        <a class="button medium alt" href="topics.html">API</a>
    </div>
    <div class="action">
        <a class="button medium alt" href="https://github.com/davidpfister/fplot" target="_blank" rel="noreferrer">View on GitHub</a>
    </div>
</div>

# Introduction
<!-- ABOUT THE PROJECT -->
## About the Project
<center>
<p align="center">
  <img src="https://github.com/davidpfister/fplot/blob/master/.dox/images/logo.png?raw=true" width="300" height="300">
</p>
</center>

[fplotlib](https://github.com/fortran-lang/fplotlib) draws figures from Fortran, in the way of Matplotlib. `fplot` saves these figures as JSON and draws them again from the command line, so that the rendering of a figure no longer needs the program that computed it.

`fplot` has no model of its own. The JSON is `figure_t`, the type in which fplotlib parks a figure, serialized through the reflection code that [metafor](https://github.com/davidpfister/metafor.f) generates from the sources of fplotlib. It can be used as a command-line tool or directly embedded into any solution with the module `fplot_json`.

* [![fpm][fpm]][fpm-url]
* [![gfortran][gfortran]][gfortran-url]
* [![ifx][ifx]][ifx-url]
* [![flang][flang]][flang-url]
* [![lfortran][lfortran]][lfortran-url]

`fplot` supports:
- all the figures of fplotlib: lines, bars, images, contours, vector fields, 3D surfaces, tables, subplots...
- output to SVG, PNG, PDF and EPS
- figures written by hand: components that have their default value may be left out
- the style of the figure, set with `style_use`, `rc` or a `style_t` object
- missing samples, as `null`
- errors with the line and the column in the file

<!-- GETTING STARTED -->
## Installation

### Requirements

To build that library you need

- a Fortran 2018 compliant compiler.

The following compilers are tested:

<center>

| Name |	Version	| Platform	| Architecture |
|:--:|:--:|:--:|:--:|
| GCC Fortran | 13, 14, 16 | Ubuntu | x86_64 |
| Intel oneAPI ifx | 2026.3 | Ubuntu | x86_64 |
| LLVM flang | 23.1 | Ubuntu | x86_64 |
| LFortran | 0.71 | Ubuntu | x86_64 |

</center>

- a preprocessor. The console line application uses the header file ['app.inc'](https://github.com/davidpfister/fortiche/tree/master/src/app) from the ['fortiche'](https://github.com/davidpfister/fortiche) repo.

Unit test rely on the the header file [`assertion.inc`](https://github.com/davidpfister/fortiche/tree/master/src/assertion). Since the whole framework fits in a single file, it has been added directly to the repo.

[fplotlib](https://github.com/fortran-lang/fplotlib) is fetched by _fpm_. So is [metafor](https://github.com/davidpfister/metafor.f), for its runtime module.

### Building

#### Get the code
```bash
   git clone https://github.com/davidpfister/fplot
   cd fplot
```

#### Build with fpm

The repo can be build using _fpm_ (version 0.13 or later, for the `[features]` table of the manifest)
```bash
   fpm build
```

Another compiler than gfortran is chosen with `--compiler`:
```bash
   fpm build --compiler ifx        # or flang, lfortran
```
The flags that a compiler needs are in the manifest. LFortran does not pass them on to a project that depends on `fplot`: there, add `--flag "--separate-compilation --realloc-lhs-arrays"`.

To install the command-line tool, optimized:
```bash
   fpm install --profile release
```

#### Run the tests

```bash
   fpm test --flag "-g -fcheck=all -fbacktrace"
```
The `[profiles]` table of the manifest replaces the default flags of _fpm_, so the debugging and checking flags are given on the command line. With another compiler, use its own flags or none. The tests draw 30 figures, save and load each of them, and compare the two drawings byte for byte.

#### Generated code

The folder _src/generated_ is written by metafor from the sources of fplotlib. It has to be written again only when the version of fplotlib changes in _fpm.toml_, with the executable of metafor on the `PATH`:
```bash
   fpm @generate
```

<!-- USAGE EXAMPLES -->
## Quick Start

### Command line
```bash
   fplot examples/wave.json -o wave.pdf
```
The following options are available:
<center>

|Option|Definition|
|:--|:--|
|`-o`, `--output`|Output file path with name and extension: `svg`, `png`, `pdf`, `eps`, or `json` to write the figure again without its default values.|
|`-h`, `--help`, `-?`|Display this help.|
|`-v`, `--version`|Display the version of the program.|

</center>

Errors are written to the standard error stream, and `fplot` then exits with status 1.

### Embedded
```fortran
program test
    use fplotlib
    use fplot_json

    call plot([1.0_dp, 2.0_dp, 3.0_dp], [2.0_dp, 1.0_dp, 3.0_dp])
    call save_json('figure.json')
end program
```

### Styles
The style in use is saved with the figure, in the member `style`, and `load_json` restores it:
```json
{"style": {"axes_face": "#eaeaf2", "grid_color": "#ffffff"}, "ax": [{"grid_on": true, "series": [{"x": [0, 1, 2], "y": [1, 3, 2]}]}]}
```
In a program, a style is an object of type `style_t`:
```fortran
    use fplot_style

    type(style_t) :: style

    call style_use('ggplot')
    style = get_style()
    style%axes_face = '#fafafa'
    call set_style(style)
```

_For more examples, please refer to the [Documentation](https://davidpfister.github.io/fplot/index.html)_

<!-- CONTRIBUTING -->
## Contributing

Contributions are what make the open source community such an amazing place to learn, inspire, and create. Any contributions you make are **greatly appreciated**. So, thank you for considering contributing to _fplot_.

By contributing to _fplot_, you certify that you own or are allowed to share the content of your contribution under the same license.

<!-- LICENSE -->
## License

Distributed under the MIT License.

[![Contributors][contributors-shield]][contributors-url]
[![Forks][forks-shield]][forks-url]
[![Stargazers][stars-shield]][stars-url]
[![Issues][issues-shield]][issues-url]
[![MIT License][license-shield]][license-url]

<!-- MARKDOWN LINKS & IMAGES -->
[contributors-shield]: https://img.shields.io/github/contributors/davidpfister/fplot.svg?style=for-the-badge
[contributors-url]: https://github.com/davidpfister/fplot/graphs/contributors
[forks-shield]: https://img.shields.io/github/forks/davidpfister/fplot.svg?style=for-the-badge
[forks-url]: https://github.com/davidpfister/fplot/network/members
[stars-shield]: https://img.shields.io/github/stars/davidpfister/fplot.svg?style=for-the-badge
[stars-url]: https://github.com/davidpfister/fplot/stargazers
[issues-shield]: https://img.shields.io/github/issues/davidpfister/fplot.svg?style=for-the-badge
[issues-url]: https://github.com/davidpfister/fplot/issues
[license-shield]: https://img.shields.io/github/license/davidpfister/fplot.svg?style=for-the-badge
[license-url]: https://github.com/davidpfister/fplot/blob/master/LICENSE
[gfortran]: https://img.shields.io/badge/gfortran-000000?style=for-the-badge&logo=gnu&logoColor=white
[gfortran-url]: https://gcc.gnu.org/wiki/GFortran
[ifx]: https://img.shields.io/badge/ifx-000000?style=for-the-badge&logo=Intel&logoColor=61DAFB
[ifx-url]: https://www.intel.com/content/www/us/en/developer/tools/oneapi/fortran-compiler.html
[flang]: https://img.shields.io/badge/flang-000000?style=for-the-badge&logo=llvm&logoColor=white
[flang-url]: https://flang.llvm.org
[lfortran]: https://img.shields.io/badge/lfortran-000000?style=for-the-badge
[lfortran-url]: https://lfortran.org
[fpm]: https://img.shields.io/badge/fpm-000000?style=for-the-badge&logo=Fortran&logoColor=734F96
[fpm-url]: https://fpm.fortran-lang.org/