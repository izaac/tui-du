/* du_posix_c.h: fixed-argument POSIX shims imported by Du_Posix. */
#ifndef DU_POSIX_C_H
#define DU_POSIX_C_H

int tui_du_lstat(const char *path,
                 int *kind,
                 long long *size,
                 long long *blocks);
int tui_du_isatty(int fd);

#endif /* DU_POSIX_C_H */
