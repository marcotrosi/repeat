#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include <limits.h>

#define VERSION "0.4"
#define USAGE   "USAGE: repeat [-v] [-h] [-n] [-e] [-s <sep>] repetitions string\n"

/* exit codes, keep in sync with EXIT STATUS in man/repeat.1 */
enum
{
   RC_OK            = 0,
   RC_MISSING_SEP   = 1, /* option -s without value */
   RC_UNKNOWN_OPT   = 2,
   RC_ARGS          = 3, /* too few or too many arguments */
   RC_REPETITIONS   = 4, /* not an integer or out of range */
   RC_WRITE         = 5
};

/* functions <<< */
static void printHelp(void)
{
   printf(USAGE);
   printf("\n");
   printf("OPTIONS:\n");
   printf("  -s <sep>  optional separator string\n");
   printf("  -n        do not output the trailing newline\n");
   printf("  -e        interpret escape sequences (\\\\ \\a \\b \\f \\n \\r \\t \\v)\n");
   printf("  -v        print version info\n");
   printf("  -h        print help text\n");
   printf("\n");
   printf("EXAMPLES:\n");
   printf("  repeat 2 foo\n");
   printf("    => foofoo\n");
   printf("  repeat -s ',' 3 foo\n");
   printf("    => foo,foo,foo\n");
   printf("  repeat -- -2 foo\n");
   printf("    => oofoof\n");
   printf("  repeat -e -s '\\t' 3 foo\n");
   printf("    => foo\tfoo\tfoo\n");
}

static void printUsage(void)
{
   fprintf(stderr, USAGE);
   fprintf(stderr, "run 'repeat -h' for more information\n");
}

static void printVersion(void)
{
   printf("VERSION: " VERSION "\n");
}

/* reverses n bytes starting at str */
static void reverseBytes(char *str, size_t n)
{
   char tmp;
   size_t i;

   for(i = 0; i < n / 2; i++)
   {
      tmp = str[i];
      str[i] = str[n - i - 1];
      str[n - i - 1] = tmp;
   }
}

/* reverses str by UTF-8 character: first the bytes inside each character,
 * then the whole string, which puts each character's bytes back in order */
static void reverseString(char *str)
{
   size_t n = strlen(str);
   size_t start = 0;
   size_t end;

   while(start < n)
   {
      end = start + 1;
      while((end < n) && (((unsigned char)str[end] & 0xC0) == 0x80)) /* continuation byte 10xxxxxx */
      {
         end++;
      }
      reverseBytes(&str[start], end - start);
      start = end;
   }

   reverseBytes(str, n);
}

/* replaces \\ \a \b \f \n \r \t \v in place, other backslashes are kept */
static void replEscSeq(char *str)
{
   const char *rd = str;
   char *wr       = str;
   char c;

   while(*rd != '\0')
   {
      if(rd[0] == '\\')
      {
         switch(rd[1])
         {
            case '\\': c = '\\'; break;
            case 'a':  c = '\a'; break;
            case 'b':  c = '\b'; break;
            case 'f':  c = '\f'; break;
            case 'n':  c = '\n'; break;
            case 'r':  c = '\r'; break;
            case 't':  c = '\t'; break;
            case 'v':  c = '\v'; break;
            default:   c = '\0'; break; /* unknown sequence or trailing backslash */
         }

         if(c != '\0')
         {
            *wr++ = c;
            rd += 2;
            continue;
         }
      }

      *wr++ = *rd++;
   }

   *wr = '\0';
}

/* accepts an optional sign followed by digits only, range -LONG_MAX..LONG_MAX
 * returns RC_OK or RC_REPETITIONS after reporting the error */
static int parseRepetitions(const char *str, long *value)
{
   const char *p = str;

   if((*p == '+') || (*p == '-'))
   {
      p++;
   }

   if(*p == '\0')
   {
      fprintf(stderr, "repeat error: repetitions is not an integer => '%s'\n", str);
      return RC_REPETITIONS;
   }

   for(; *p != '\0'; p++)
   {
      if((*p < '0') || (*p > '9'))
      {
         fprintf(stderr, "repeat error: repetitions is not an integer => '%s'\n", str);
         return RC_REPETITIONS;
      }
   }

   errno = 0;
   *value = strtol(str, NULL, 10);
   if((errno == ERANGE) || (*value == LONG_MIN)) /* -LONG_MIN does not fit into a long */
   {
      fprintf(stderr, "repeat error: repetitions out of range => '%s'\n", str);
      return RC_REPETITIONS;
   }

   return RC_OK;
}

/* flushes stdout, returns RC_OK or RC_WRITE after reporting a write error */
static int flushOutput(void)
{
   if((fflush(stdout) == EOF) || ferror(stdout))
   {
      fprintf(stderr, "repeat error: write error: %s\n", strerror(errno));
      return RC_WRITE;
   }

   return RC_OK;
}

/* >>> */

int main(int argc, char *argv[])
{
   long repetitions = 0;
   int rc;
   long i;
   char *string;
   char *separator = NULL;
   bool version = false;
   bool help    = false;
   bool escape  = false;
   bool addlf   = true;
   int argi;
   char *c;

   /* options end at the first argument not starting with '-', at "-" or after "--" <<< */
   for(argi = 1; argi < argc; argi++)
   {
      if((argv[argi][0] != '-') || (argv[argi][1] == '\0'))
      {
         break;
      }

      if(strcmp(argv[argi], "--") == 0)
      {
         argi++;
         break;
      }

      for(c = &argv[argi][1]; *c != '\0'; c++) /* flags can be combined, e.g. -ne */
      {
         if(*c == 's') /* value is the rest of this argument or the next argument */
         {
            if(c[1] != '\0')
            {
               separator = c + 1;
            }
            else if((argi + 1) < argc)
            {
               argi++;
               separator = argv[argi];
            }
            else
            {
               fprintf(stderr, "repeat error: option -s (separator) needs a string value\n");
               return RC_MISSING_SEP;
            }
            break;
         }

         switch(*c)
         {
            case 'v':
               {
                  version = true;
                  break;
               }
            case 'h':
               {
                  help = true;
                  break;
               }
            case 'n':
               {
                  addlf = false;
                  break;
               }
            case 'e':
               {
                  escape = true;
                  break;
               }
            default:
               {
                  fprintf(stderr, "repeat error: unknown option => '%c'\n", *c);
                  return RC_UNKNOWN_OPT;
               }
         }
      }
   } /* >>> */

   if(help)
   {
      printHelp();
      return flushOutput();
   }

   if(version)
   {
      printVersion();
      return flushOutput();
   }

   if((argc - argi) != 2)
   {
      fprintf(stderr, "repeat error: too %s arguments\n", ((argc - argi) < 2) ? "few" : "many");
      printUsage();
      return RC_ARGS;
   }

   string = argv[argi+1]; /* argv strings are modifiable, reverse and -e work in place */

   rc = parseRepetitions(argv[argi], &repetitions);
   if(rc != RC_OK)
   {
      return rc;
   }

   if(escape)
   {
      replEscSeq(string);

      if(separator != NULL)
      {
         replEscSeq(separator);
      }
   }

   if(repetitions < 0)
   {
      reverseString(string);
      repetitions = labs(repetitions);
   }

   for(i=0; (i < repetitions) && !ferror(stdout); i++) /* stop on write error */
   {
      fputs(string, stdout);
      if((separator != NULL) && (i < (repetitions-1)))
      {
         fputs(separator, stdout);
      }
   }

   if(addlf) /* add line feed to output */
   {
      fputc('\n', stdout);
   }

   return flushOutput();
}

/* vim: fmr=<<<,>>> fdm=marker
 */
