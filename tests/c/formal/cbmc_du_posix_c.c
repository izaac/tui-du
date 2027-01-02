/* CBMC harness for src/du_posix_c.c. Invoke with:
   cbmc cbmc_du_posix_c.c --function harness_lstat --bounds-check
        --pointer-check --signed-overflow-check
*/
#include <stddef.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static int model_rc;
static mode_t model_mode;
static off_t model_size;
static long model_blocks;
static int model_isatty_ret;

static int model_lstat(const char *path, struct stat *st) {
   (void)path;
   if (model_rc == 0) {
      memset(st, 0, sizeof *st);
      st->st_mode = model_mode;
      st->st_size = model_size;
      st->st_blocks = model_blocks;
   }
   return model_rc;
}

static int model_isatty(int fd) {
   (void)fd;
   return model_isatty_ret;
}

#define lstat model_lstat
#define isatty model_isatty
#include "../../../src/du_posix_c.c"
#undef lstat
#undef isatty

void harness_lstat(void) {
   char path[2];
   int kind;
   long long size;
   long long blocks;
   int rc;
   mode_t mode;
   off_t fsize;
   long fblocks;
   int r;

   path[0] = path[1] = 0;
   model_rc = rc;
   model_mode = mode;
   model_size = fsize;
   model_blocks = fblocks;

   kind = -7;
   size = -7;
   blocks = -7;
   r = tui_du_lstat(path, &kind, &size, &blocks);
   if (rc != 0) {
      __CPROVER_assert(r == -1, "failed lstat returns -1");
      __CPROVER_assert(kind == 0 && size == 0 && blocks == 0,
                       "failed lstat zeroes outputs");
   } else {
      __CPROVER_assert(r == 0, "successful lstat returns 0");
      __CPROVER_assert(kind >= 1 && kind <= 4, "kind is a valid entry kind");
      __CPROVER_assert(size == (long long)fsize, "size forwarded");
      __CPROVER_assert(blocks == (long long)fblocks, "blocks forwarded");
   }

   __CPROVER_assert(tui_du_lstat(path, NULL, &size, &blocks) == -1,
                    "null kind rejected");
   __CPROVER_assert(tui_du_lstat(path, &kind, NULL, &blocks) == -1,
                    "null size rejected");
   __CPROVER_assert(tui_du_lstat(path, &kind, &size, NULL) == -1,
                    "null blocks rejected");
   kind = -7;
   size = -7;
   blocks = -7;
   __CPROVER_assert(tui_du_lstat(NULL, &kind, &size, &blocks) == -1,
                    "null path rejected");
   __CPROVER_assert(kind == 0 && size == 0 && blocks == 0,
                    "null path zeroes outputs");
   model_isatty_ret = rc;
   __CPROVER_assert(tui_du_isatty(-1) == (rc != 0 ? 1 : 0),
                    "isatty is normalized to 0 or 1");
}
