#include <stdint.h>
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
int32_t mh_test_live(int32_t pid) {
  HANDLE p = OpenProcess(SYNCHRONIZE, FALSE, (DWORD)pid);
  if (!p) return GetLastError() == ERROR_INVALID_PARAMETER ? 0 : -1;
  DWORD status = WaitForSingleObject(p, 0);
  CloseHandle(p);
  return status == WAIT_TIMEOUT ? 1 : status == WAIT_OBJECT_0 ? 0 : -1;
}
#else
int32_t mh_test_live(int32_t pid) { (void)pid; return -1; }
#endif
