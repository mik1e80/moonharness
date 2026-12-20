#include <stdint.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>

/* Refuse reparse points. Withhold delete sharing while this directory
 * and its ancestors are being enumerated. Child files remain writable. */
int64_t mh_pin_dir(const uint16_t *wide, const char *unused) {
  (void)unused;
  HANDLE dir = CreateFileW((LPCWSTR)wide, FILE_LIST_DIRECTORY | FILE_READ_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE,
    NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OPEN_REPARSE_POINT, NULL);
  if (dir == INVALID_HANDLE_VALUE) return -(int64_t)GetLastError();
  BY_HANDLE_FILE_INFORMATION info;
  DWORD error = 0;
  if (!GetFileInformationByHandle(dir, &info)) error = GetLastError();
  else if (!(info.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) ||
           (info.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT))
    error = ERROR_DIRECTORY;
  if (error) {
    CloseHandle(dir);
    return -(int64_t)error;
  }
  return (int64_t)(intptr_t)dir;
}

void mh_unpin_dir(int64_t dir) { CloseHandle((HANDLE)(intptr_t)dir); }
int32_t mh_clear_posix(int64_t parent, int64_t dir) {
  (void)parent; (void)dir; return ERROR_NOT_SUPPORTED;
}
#else
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <dirent.h>
#include <string.h>

#define DIR_FLAGS (O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)

int64_t mh_pin_dir(const uint16_t *unused, const char *path) {
  (void)unused;
  int fd = open(path, DIR_FLAGS);
  return fd < 0 ? -(int64_t)errno : fd;
}

void mh_unpin_dir(int64_t fd) { close((int)fd); }

static int same_dir(int parent, const char *name, int fd) {
  struct stat entry, opened;
  if (fstat(fd, &opened) || fstatat(parent, name, &entry, AT_SYMLINK_NOFOLLOW))
    return errno;
  return S_ISDIR(entry.st_mode) && entry.st_dev == opened.st_dev &&
         entry.st_ino == opened.st_ino ? 0 : EIO;
}

/* All child lookups stay relative to a live descriptor. Never recurse by
 * rebuilding an absolute path from names returned by readdir. */
static int clear_dir(int parent, const char *name, int fd, unsigned depth) {
  if (depth > 128) return ELOOP;
  int error = same_dir(parent, name, fd);
  if (error) return error;
  int copy = openat(fd, ".", DIR_FLAGS);
  if (copy < 0) return errno;
  DIR *stream = fdopendir(copy);
  if (!stream) { error = errno; close(copy); return error; }
  for (;;) {
    errno = 0;
    struct dirent *entry = readdir(stream);
    if (!entry) { error = errno; break; }
    const char *leaf = entry->d_name;
    if (!strcmp(leaf, ".") || !strcmp(leaf, "..")) continue;
    struct stat st;
    if (fstatat(fd, leaf, &st, AT_SYMLINK_NOFOLLOW)) { error = errno; break; }
    if (S_ISDIR(st.st_mode)) {
      int child = openat(fd, leaf, DIR_FLAGS);
      if (child < 0) { error = errno; break; }
      error = clear_dir(fd, leaf, child, depth + 1);
      close(child);
      if (error) break;
    } else if (unlinkat(fd, leaf, 0)) {
      error = errno;
      break;
    }
  }
  closedir(stream);
  if (error) return error;
  error = same_dir(parent, name, fd);
  if (error) return error;
  return unlinkat(parent, name, AT_REMOVEDIR) ? errno : 0;
}

int32_t mh_clear_posix(int64_t parent, int64_t dir) {
  return clear_dir((int)parent, "fixture", (int)dir, 0);
}
#endif
