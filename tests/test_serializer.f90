#include <assertion.inc>
TESTPROGRAM(test_serializer)

    TEST('test_values')
        use fplotlib_state, only: series_t, axes_t
        use fplot_serializer

        type(axes_t), target :: ax
        type(series_t), target :: s
        character(:), allocatable :: errmsg

        call from_json('{"title": "a \"b\" \\ \u00b0", "legend_on": true, "n_series": 3}', ax, errmsg)
        EXPECT_STREQ(errmsg, '')
        EXPECT_STREQ(trim(ax%title), 'a "b" \ '//char(194)//char(176))
        EXPECT_TRUE(ax%legend_on)
        EXPECT_EQ(ax%n_series, 3)

        call from_json('{"x": [0.5, -2e3, null], "y": [], "zg": [[1, 2, 3], [4, 5, 6]]}', s, errmsg)
        EXPECT_STREQ(errmsg, '')
        EXPECT_EQ(size(s%x), 3)
        EXPECT_EQ(s%x(2), -2000.0d0)
        EXPECT_TRUE(s%x(3) /= s%x(3))
        EXPECT_EQ(size(s%y), 0)
        EXPECT_EQ(size(s%zg, 1), 2)
        EXPECT_EQ(size(s%zg, 2), 3)
        EXPECT_EQ(s%zg(2, 1), 4.0d0)

        ! A character beyond U+FFFF is written as two codes
        call from_json('{"title": "\ud83d\ude00!"}', ax, errmsg)
        EXPECT_STREQ(errmsg, '')
        EXPECT_STREQ(trim(ax%title), char(240)//char(159)//char(152)//char(128)//'!')

        ! Empty arrays, and a second reading that replaces the first
        call from_json('{"x": [], "pcolor": [], "zg": []}', s, errmsg)
        EXPECT_STREQ(errmsg, '')
        EXPECT_EQ(size(s%x), 0)
        EXPECT_EQ(size(s%pcolor), 0)
        EXPECT_EQ(size(s%zg), 0)
        call from_json('{"series": []}', ax, errmsg)
        EXPECT_STREQ(errmsg, '')
        EXPECT_EQ(size(ax%series), 0)
        call from_json('{"xtick_pos": [1, 2, 3]}', ax, errmsg)
        call from_json('{"xtick_pos": [4]}', ax, errmsg)
        EXPECT_STREQ(errmsg, '')
        EXPECT_EQ(ax%xtick_pos(1), 4.0d0)
        EXPECT_EQ(ax%xtick_pos(2), 0.0d0)
    END_TEST

    TEST('test_defaults')
        use fplotlib_state, only: series_t
        use fplot_serializer

        type(series_t), target :: s

        EXPECT_STREQ(to_json(s), '{}'//new_line('a'))
        s%label = 'x'
        s%x = [1.0d0, 0.1d0, 1d-7]
        EXPECT_TRUE(index(to_json(s), '"label": "x"') > 0)
        EXPECT_TRUE(index(to_json(s), '"x": [1.0, 0.1, ') > 0)
    END_TEST

    TEST('test_strings')
        use fplotlib_state, only: axes_t
        use fplot_serializer

        type(axes_t), target :: a, b
        character(:), allocatable :: errmsg

        a%title = 'tab'//achar(9)//' "quoted" \alpha [1, {2'
        call from_json(to_json(a), b, errmsg)
        EXPECT_STREQ(errmsg, '')
        EXPECT_TRUE(a%title == b%title)
        ! Fewer elements than the array of fixed size has
        call from_json('{"xtick_lab": ["a, b", "]"]}', b, errmsg)
        EXPECT_STREQ(errmsg, '')
        EXPECT_STREQ(trim(b%xtick_lab(1)), 'a, b')
        EXPECT_STREQ(trim(b%xtick_lab(2)), ']')
        EXPECT_STREQ(trim(b%xtick_lab(3)), '')
    END_TEST

    TEST('test_errors')
        use fplotlib_state, only: figure_t
        use fplot_serializer

        type(figure_t), target :: fig
        character(:), allocatable :: errmsg

        call from_json('{"ax": ['//new_line('a')//'{"titel": "x"}]}', fig, errmsg)
        EXPECT_STREQ(errmsg, 'line 2, column 9: axes_t has no component "titel"')
        call from_json('{"ax": [{"title": 5}]}', fig, errmsg)
        EXPECT_STREQ(errmsg, 'line 1, column 19: expected a string')
        call from_json('{"ax": [{"n_series": 1.5}]}', fig, errmsg)
        EXPECT_TRUE(index(errmsg, 'expected an integer') > 0)
        call from_json('{"ax": [{"series": [{"x": [1, "2"]}]}]}', fig, errmsg)
        EXPECT_TRUE(index(errmsg, 'expected a number') > 0)
        call from_json('{"ax": [{"series": [{"zg": [[1, 2], [3]]}]}]}', fig, errmsg)
        EXPECT_TRUE(index(errmsg, 'rows of different lengths') > 0)
        call from_json('{"ax": [{"series": [{"zg": [[1], [2, 3]]}]}]}', fig, errmsg)
        EXPECT_TRUE(index(errmsg, 'more than 1 elements') > 0)
        call from_json('{"ax": [{"series": [{"zg": [1, 2]}]}]}', fig, errmsg)
        EXPECT_TRUE(index(errmsg, 'expected "["') > 0)
        call from_json('{"ax": [{"series": 3}]}', fig, errmsg)
        EXPECT_TRUE(len(errmsg) > 0)
        call from_json('{"dpi": 80', fig, errmsg)
        EXPECT_STREQ(errmsg, 'line 1, column 11: expected "}"')
        call from_json('{"dpi": 1-2}', fig, errmsg)
        EXPECT_TRUE(index(errmsg, 'expected a number') > 0)
        call from_json('{"dpi" 80}', fig, errmsg)
        EXPECT_TRUE(index(errmsg, 'expected ":"') > 0)
        call from_json('{"dpi": 80} x', fig, errmsg)
        EXPECT_TRUE(index(errmsg, 'after the object') > 0)
        call from_json('{"ax": [{"title": "x', fig, errmsg)
        EXPECT_TRUE(index(errmsg, 'string without an end') > 0)
        call from_json('', fig, errmsg)
        EXPECT_STREQ(errmsg, 'line 1, column 1: expected "{"')
        call from_json('[1]', fig, errmsg)
        EXPECT_TRUE(len(errmsg) > 0)
    END_TEST

END_TESTPROGRAM
