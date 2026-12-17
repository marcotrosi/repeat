<img width="1440" height="370" alt="repeat_header" src="https://github.com/user-attachments/assets/b3b87721-9667-46d3-90dd-3c8c32828668" />


# repeat

Command-line program that repeats a string by a given amount. Supports a separator string and reversing the input string.


## Background

In our Unix chat group the question "how can a string be printed repeatedly?" came up, and after some investigations on
the internet we had to admit that
[there was no satisfying POSIX-like solution available](https://superuser.com/questions/86340/linux-command-to-repeat-a-string-n-times)
as we know it from tools like cut, tr, grep, tac, wc, and so on. Here some possibilities ...

    $ yes foo | head -n 3 | tr -d '\n'
    foofoofoo

    $ printf 'foo%.0s' {1..3}
    foofoofoo

    $ for i in `seq 3`; do echo -n 'foo'; done
    foofoofoo

There is also a Rust implementation called [`rpt`](https://github.com/alenpaul2001/rpt). Thank you **alenpaul2001**.


## Building

    make        # builds bin/repeat
    make test   # runs the tests in tst/


## Examples

    $ repeat 3 foo
    foofoofoo

    $ repeat -s ',' 3 foo
    foo,foo,foo

    $ repeat -- -2 foo
    oofoof

    $ repeat -e -s '\t' 3 foo
    foo<TAB>foo<TAB>foo

    $ repeat 40 -
    ----------------------------------------


## Usage

    repeat [-v] [-h] [-n] [-e] [-s <sep>] repetitions string


## Options

    -s <sep>  optional separator string
    -n        do not output the trailing newline
    -e        interpret escape sequences (\\ \a \b \f \n \r \t \v)
    -v        print version info
    -h        print help text

