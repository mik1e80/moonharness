#include <stdint.h>

/* Called only by the config and report CLI, after a regular-file and bounded-size
 * preflight. Recheck the opened object before reading; do not trust the
 * pathname's preflight metadata. Read exactly the expected size, then at most
 * one extra byte to reject a file that grew. No temporary output is written. */
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>

int32_t mh_read_local(const uint16_t *wide, const char *unused,
                       uint8_t *data, int32_t expected) {
  (void)unused;
  if (expected < 0) return -1;
  HANDLE file = CreateFileW((LPCWSTR)wide, GENERIC_READ, FILE_SHARE_READ,
    NULL, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, NULL);
  if (file == INVALID_HANDLE_VALUE) return -1;

  int32_t result = -1;
  BY_HANDLE_FILE_INFORMATION info;
  LARGE_INTEGER size;
  if (GetFileType(file) != FILE_TYPE_DISK ||
      !GetFileInformationByHandle(file, &info) ||
      (info.dwFileAttributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)) ||
      !GetFileSizeEx(file, &size) || size.QuadPart != expected) goto done;

  int32_t count = 0;
  while (count < expected) {
    DWORD got = 0;
    if (!ReadFile(file, data + count, (DWORD)(expected - count), &got, NULL) ||
        got == 0) goto done;
    count += (int32_t)got;
  }
  uint8_t extra;
  DWORD got = 0;
  if (ReadFile(file, &extra, 1, &got, NULL) && got == 0) result = count;
done:
  CloseHandle(file);
  return result;
}
#else
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>

int32_t mh_read_local(const uint16_t *unused, const char *path,
                       uint8_t *data, int32_t expected) {
  (void)unused;
  if (expected < 0) return -1;
  int fd = open(path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC);
  if (fd < 0) return -1;

  int32_t result = -1;
  struct stat st;
  if (fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_size != expected) goto done;

  int32_t count = 0;
  while (count < expected) {
    ssize_t got = read(fd, data + count, (size_t)(expected - count));
    if (got < 0 && errno == EINTR) continue;
    if (got <= 0) goto done;
    count += (int32_t)got;
  }
  uint8_t extra;
  ssize_t got;
  do { got = read(fd, &extra, 1); } while (got < 0 && errno == EINTR);
  if (got == 0) result = count;
done:
  close(fd);
  return result;
}
#endif
