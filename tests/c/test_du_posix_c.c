/* Bounded regression harness for src/du_posix_c.c. */
#define _XOPEN_SOURCE 700
#define _DEFAULT_SOURCE 1
#include "du_posix_c.h"

#include <assert.h>
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

enum {
   DU_KIND_MISSING = 0,
   DU_KIND_REGULAR = 1,
   DU_KIND_DIRECTORY = 2,
   DU_KIND_SYMLINK = 3,
   DU_KIND_OTHER = 4
};

static void make_path(char *dst, size_t cap, const char *dir,
                      const char *name) {
   int n = snprintf(dst, cap, "%s/%s", dir, name);
   assert(n > 0 && (size_t)n < cap);
}

int main(void) {
   char dir[256];
   char file_path[300];
   char sub_path[300];
   char link_path[300];
   char fifo_path[300];
   char missing_path[300];
   char payload[123];
   int fd;
   int kind = -1;
   long long size = -1;
   long long blocks = -1;
   int fds[2];
   int n;

   n = snprintf(dir, sizeof dir, "/tmp/tui-du-c-%ld", (long)getpid());
   assert(n > 0 && (size_t)n < sizeof dir);
   assert(mkdir(dir, 0700) == 0);
   make_path(file_path, sizeof file_path, dir, "file.txt");
   make_path(sub_path, sizeof sub_path, dir, "sub");
   make_path(link_path, sizeof link_path, dir, "link");
   make_path(fifo_path, sizeof fifo_path, dir, "fifo");
   make_path(missing_path, sizeof missing_path, dir, "missing");

   memset(payload, 'x', sizeof payload);
   fd = open(file_path, O_CREAT | O_WRONLY | O_EXCL, 0600);
   assert(fd >= 0);
   assert(write(fd, payload, sizeof payload) == (ssize_t)sizeof payload);
   assert(close(fd) == 0);
   assert(mkdir(sub_path, 0700) == 0);
   assert(symlink("file.txt", link_path) == 0);
   assert(mkfifo(fifo_path, 0600) == 0);

   /* Null output pointers are rejected before any write. */
   assert(tui_du_lstat(file_path, NULL, &size, &blocks) == -1);
   assert(tui_du_lstat(file_path, &kind, NULL, &blocks) == -1);
   assert(tui_du_lstat(file_path, &kind, &size, NULL) == -1);
   kind = 7;
   size = 7;
   blocks = 7;
   assert(tui_du_lstat(NULL, &kind, &size, &blocks) == -1);
   assert(kind == DU_KIND_MISSING && size == 0 && blocks == 0);

   assert(tui_du_lstat(missing_path, &kind, &size, &blocks) == -1);
   assert(kind == DU_KIND_MISSING && size == 0 && blocks == 0);
   assert(tui_du_lstat(file_path, &kind, &size, &blocks) == 0);
   assert(kind == DU_KIND_REGULAR);
   assert(size == (long long)sizeof payload);
   assert(blocks >= 0);
   assert(tui_du_lstat(sub_path, &kind, &size, &blocks) == 0);
   assert(kind == DU_KIND_DIRECTORY);
   assert(tui_du_lstat(link_path, &kind, &size, &blocks) == 0);
   assert(kind == DU_KIND_SYMLINK);
   assert(tui_du_lstat(fifo_path, &kind, &size, &blocks) == 0);
   assert(kind == DU_KIND_OTHER);

   assert(tui_du_isatty(-1) == 0);
   assert(pipe(fds) == 0);
   assert(tui_du_isatty(fds[0]) == 0);
   assert(tui_du_isatty(fds[1]) == 0);
   close(fds[0]);
   close(fds[1]);

   assert(unlink(file_path) == 0);
   assert(unlink(link_path) == 0);
   assert(unlink(fifo_path) == 0);
   assert(rmdir(sub_path) == 0);
   assert(rmdir(dir) == 0);
   puts("test_du_posix_c: ok");
   return 0;
}
