#include <assertion.inc>
TESTPROGRAM(test_style)

    TEST('test_default')
        use fplotlib, only: style_use
        use fplot_serializer
        use fplot_style

        type(style_t), target :: style

        ! The defaults of style_t are those of fplotlib
        style = get_style()
        EXPECT_STREQ(to_json(style), '{}'//new_line('a'))
        ! style_use sets another size of labels than the one fplotlib starts with
        call style_use('default')
        style = get_style()
        style%label = 11
        EXPECT_STREQ(to_json(style), '{}'//new_line('a'))
    END_TEST

    TEST('test_reuse')
        use fplotlib, only: dp, style_use, plot, title, render_svg, close
        use fplot_serializer
        use fplot_style

        type(style_t), target :: style, copy
        character(:), allocatable :: text, errmsg, before
        real(dp) :: x(3)

        x = [1.0_dp, 3.0_dp, 2.0_dp]
        call style_use('ggplot')
        style = get_style()
        EXPECT_STREQ(style%cycle(1), '#e24a33')
        EXPECT_STREQ(style%cycle(8), '')
        call plot(x, x)
        call title('a')
        before = render_svg()
        call close(all=.true.)
        text = to_json(style)
        call style_use('default')

        call from_json(text, copy, errmsg)
        EXPECT_STREQ(errmsg, '')
        call set_style(copy)
        call plot(x, x)
        call title('a')
        EXPECT_TRUE(render_svg() == before)
        call close(all=.true.)
        call style_use('default')
    END_TEST

    TEST('test_cycle')
        use fplot_serializer
        use fplot_style

        type(style_t), target :: style
        character(:), allocatable :: errmsg

        call from_json('{"cycle": ["#112233", "", "#445566"], "grid": true}', style, errmsg)
        EXPECT_STREQ(errmsg, '')
        call set_style(style)
        style = get_style()
        EXPECT_STREQ(style%cycle(2), '#445566')
        EXPECT_STREQ(style%cycle(3), '')
        EXPECT_TRUE(style%grid)
        call from_json('{"fig_face": "lightblue"}', style, errmsg)
        EXPECT_STREQ(errmsg, 'line 1, column 25: more than 7 characters')
    END_TEST

END_TESTPROGRAM
