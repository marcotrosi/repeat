#!/bin/sh
# usage: tst/run.sh <path to repeat>

BIN=${1:-bin/repeat}
TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
pass=0
fail=0

# check <name> <expected exit code> <expected output, printf format> [repeat args...]
# stdin always holds a line, repeat must ignore it
check()
{
   name=$1; code=$2; expected=$3
   shift 3
   printf -- "$expected" > "$TMP/expected"
   printf 'stdin\n' | "$BIN" "$@" > "$TMP/out" 2> "$TMP/err"
   result $? "$code" "$name"
}

# result <actual exit code> <expected exit code> <name>, compares $TMP/out with $TMP/expected
result()
{
   if [ "$1" -eq "$2" ] && cmp -s "$TMP/expected" "$TMP/out"; then
      pass=$((pass + 1))
   else
      fail=$((fail + 1))
      echo "FAIL: $3 (exit code $1, expected $2)"
      diff "$TMP/expected" "$TMP/out"
   fi
}

# README examples
check "plain"                  0 'foofoofoo\n'                3 foo
check "-s"                     0 'foo,foo,foo\n'              -s ',' 3 foo
check "negative reverses"      0 'oofoof\n'                   -- -2 foo
check "-e -s tab"              0 'foo\tfoo\tfoo\n'            -e -s '\t' 3 foo

# counts and strings
check "zero"                   0 '\n'                         0 foo
check "one"                    0 'foo\n'                      1 foo
check "-1 reverses"            0 'cba\n'                      -- -1 abc
check "empty string"           0 '\n'                         3 ''
check "string with spaces"     0 'a b a b \n'                 2 'a b '
check "string looks like option" 0 '-x-x\n'                   -- 2 -x
long=$(printf '%05000d' 0)
check "5000 byte string"       0 "${long}${long}\n"           2 "$long"

# repetitions value
check "+3"                     0 'foofoofoo\n'                +3 foo
check "-0"                     0 '\n'                         -- -0 foo
check "leading zeros"          0 'aaaaaaa\n'                  007 a
check "not a number"           4 ''                           abc foo
check "trailing garbage"       4 ''                           3x foo
check "empty"                  4 ''                           '' foo
check "leading space"          4 ''                           ' 3' foo
check "trailing space"         4 ''                           '3 ' foo
check "only +"                 4 ''                           + foo
check "only -"                 4 ''                           -- - foo
check "decimal"                4 ''                           1.5 foo
check "too large"              4 ''                           99999999999999999999 foo
check "too small"              4 ''                           -- -99999999999999999999 foo
check "LONG_MIN"               4 ''                           -- -9223372036854775808 foo

# reversing by UTF-8 character
check "reverse ASCII"          0 'fedcba\n'                   -- -1 abcdef
check "reverse 2 byte"         0 'bä\n'                       -- -1 äb
check "reverse mixed"          0 'üöäcba\n'                   -- -1 abcäöü
check "reverse 3 byte"         0 '3€2€1\n'                    -- -1 1€2€3
check "reverse 4 byte"         0 'b😀a\n'                     -- -1 a😀b
check "reverse twice"          0 'bäbä\n'                     -- -2 äb
check "reverse with separator" 0 'bä,bä\n'                    -s , -- -2 äb
check "reverse stray continuation" 0 'ba\200\n'               -- -1 "$(printf 'a\200b')"
check "reverse leading continuation" 0 'ba\200\n'             -- -1 "$(printf '\200ab')"
check "reverse -e"             0 'c\nb\ta\n'                  -e -- -1 'a\tb\nc'

# separator
check "-s one repetition"      0 'foo\n'                      -s ',' 1 foo
check "-s zero repetitions"    0 '\n'                         -s ',' 0 foo
check "-s empty"               0 'foofoofoo\n'                -s '' 3 foo
check "-s multi char"          0 'a<->a<->a\n'                -s '<->' 3 a
sep=$(printf '%0600d' 0)
check "600 byte separator"     0 "a${sep}a\n"                 -s "$sep" 2 a
check "-s with -e off"         0 'a\\ta\n'                    -s '\t' 2 a

# -n
check "-n"                     0 'foofoo'                     -n 2 foo
check "-n -s"                  0 'a,a'                        -n -s , 2 a
check "-n zero"                0 ''                           -n 0 foo

# -e escape sequences
check "-e each sequence"       0 '\\ \a \b \f \n \r \t \v|\n' -e 1 '\\ \a \b \f \n \r \t \v|'
check "-e backslash in middle" 0 'a\tb\\c\n'                  -e 1 'a\tb\\c'
check "-e tab then backslash"  0 '\t\\\n'                     -e 1 '\t\\'
check "-e tab then unknown"    0 '\t\\x\n'                    -e 1 '\t\x'
check "-e unknown sequence"    0 '\\q\n'                      -e 1 '\q'
check "-e double backslash"    0 '\\\\\n'                     -e 1 '\\\\'
check "-e escaped backslash t" 0 '\\t\n'                      -e 1 '\\t'
check "-e trailing backslash"  0 'ab\\\n'                     -e 1 'ab\'
check "-e only backslash"      0 '\\\\\n'                     -e 2 '\'
check "-e no sequences"        0 'abcabc\n'                   -e 2 abc
check "-e separator CRLF"      0 'a\r\na\n'                   -e -s '\r\n' 2 a
check "-e string reversed"     0 'b\ta\n'                     -e -- -1 'a\tb'
check "no -e keeps backslash"  0 'a\\tb\n'                    1 'a\tb'

# options
check "-v"                     0 'VERSION: 0.4\n'             -v
check "-v ignores arguments"   0 'VERSION: 0.4\n'             -v 3 foo
"$BIN" -h > "$TMP/full" 2> "$TMP/err"
code=$?
head -n 1 "$TMP/full" > "$TMP/out"
printf 'USAGE: repeat [-v] [-h] [-n] [-e] [-s <sep>] repetitions string\n' > "$TMP/expected"
result $code 0 "-h prints help to stdout"

# option parsing: same on every system, options end at the first argument
check "string -x"              0 '-x-x\n'                     2 -x
check "string -"               0 '-----\n'                    5 -
check "option after string"    3 ''                           3 foo -n
check "-- then -x"             0 '-x-x\n'                     -- 2 -x
check "combined -ne"           0 'a\ta'                       -ne -s '\t' 2 a
check "combined -ns,"          0 'a,a'                        -ns, 2 a
check "-s attached value"      0 'a,a\n'                      -s, 2 a
check "-s value like option"   0 'a-na\n'                     -s -n 2 a
check "-s value --"            0 'a--a\n'                     -s -- 2 a
check "-s at end of cluster"   0 'a\ta\n'                     -es '\t' 2 a
check "-e twice"               0 'a\ta\n'                     -e -e 1 'a\ta'

# errors
check "-s without value"       1 ''                           -s
check "unknown option"         2 ''                           -x 3 foo
check "unknown in cluster"     2 ''                           -nx 3 foo
check "-s missing in cluster"  1 ''                           -ns
check "negative without --"    2 ''                           -2 foo
check "no arguments"           3 ''
check "only repetitions"       3 ''                           3
check "too many arguments"     3 ''                           3 foo bar

# write errors: closed stdout works everywhere, /dev/full only exists on some systems
: > "$TMP/expected"
: > "$TMP/out"
"$BIN" 3 foo >&- 2> "$TMP/err"
result $? 5 "closed stdout"
"$BIN" -v >&- 2> "$TMP/err"
result $? 5 "closed stdout -v"
"$BIN" -h >&- 2> "$TMP/err"
result $? 5 "closed stdout -h"
"$BIN" 999999999999 foo >&- 2> "$TMP/err"
result $? 5 "closed stdout stops loop"
if [ -c /dev/full ]; then
   "$BIN" 3 foo > /dev/full 2> "$TMP/err"
   result $? 5 "full disk"
else
   echo "SKIP: full disk (no /dev/full)"
fi

# output larger than the stdio buffer
"$BIN" 100000 foo > "$TMP/out" 2> "$TMP/err"
code=$?
yes foo | head -n 100000 | tr -d '\n' > "$TMP/expected"
echo >> "$TMP/expected"
result $code 0 "large output"

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
