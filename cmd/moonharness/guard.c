#include <stdint.h>
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>

/* CLI only. This job must live until process exit: closing its last handle
 * explicitly would also terminate the CLI itself. Never inherited by children.
 * It covers descendants created before per-child assignment completes. */
int32_t mh_cli_guard(void) {
  HANDLE job = CreateJobObjectW(NULL, NULL);
  if (!job) return (int32_t)GetLastError();
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION info = {0};
  info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  if (!SetInformationJobObject(job, JobObjectExtendedLimitInformation,
                               &info, sizeof(info)) ||
      !AssignProcessToJobObject(job, GetCurrentProcess())) {
    DWORD error = GetLastError();
    CloseHandle(job);
    return (int32_t)error;
  }
  return 0;
}
#else
int32_t mh_cli_guard(void) { return 0; }
#endif
