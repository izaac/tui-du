/* du_posix.c: fixed-argument POSIX shims for tui-du.
   lstat(2) and isatty(3) take fixed arguments, but wrapping lstat keeps
   the Ada importing side free of struct stat layout differences between
   macOS and Linux. */

#ifndef _XOPEN_SOURCE
#define _XOPEN_SOURCE 700 /* NOLINT(bugprone-reserved-identifier, cert-dcl37-c, cert-dcl51-cpp) */
#endif

#include "du_posix_c.h"

#include <stddef.h>
#include <sys/stat.h>
#include <unistd.h>

/* Entry kind codes shared with Du_Posix.Entry_Kind. */
enum {
   DU_KIND_MISSING = 0,
   DU_KIND_REGULAR = 1,
   DU_KIND_DIRECTORY = 2,
   DU_KIND_SYMLINK = 3,
   DU_KIND_OTHER = 4
};

/*@ requires \valid(kind) && \valid(size) && \valid(blocks);
    requires path == \null || \valid_read(path);
    assigns *kind, *size, *blocks;
    ensures \result == 0 || \result == -1;
    ensures \result == -1 ==> *kind == 0 && *size == 0 && *blocks == 0;
    ensures path == \null ==> \result == -1;
*/
int tui_du_lstat(const char *path,
                 int *kind,
                 long long *size,
                 long long *blocks) {
   struct stat st;
   if (kind == NULL || size == NULL || blocks == NULL)
      return -1;
   *kind = DU_KIND_MISSING;
   *size = 0;
   *blocks = 0;
   if (path == NULL)
      return -1;
   if (lstat(path, &st) != 0)
      return -1;
   if (S_ISREG(st.st_mode))
      *kind = DU_KIND_REGULAR;
   else if (S_ISDIR(st.st_mode))
      *kind = DU_KIND_DIRECTORY;
   else if (S_ISLNK(st.st_mode))
      *kind = DU_KIND_SYMLINK;
   else
      *kind = DU_KIND_OTHER;
   *size = (long long) st.st_size;
   *blocks = (long long) st.st_blocks;
   return 0;
}

int tui_du_isatty(int fd) {
   return isatty(fd) ? 1 : 0;
}
