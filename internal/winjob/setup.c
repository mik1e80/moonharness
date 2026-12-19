#include <stdint.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>

/* Positive = handle, zero = child gone, negative = operation and full DWORD.
 * Capture the error before cleanup calls can change the last-error value. */
enum operation { OPEN_PROCESS = 1, CREATE_JOB, SET_LIMITS, ASSIGN_JOB };
static int64_t failure(enum operation op, DWORD code) {
  return -(((int64_t)op << 32) | code);
}

static int64_t setup_job(HANDLE process, int child) {
  HANDLE job = CreateJobObjectW(NULL, NULL);
  if (!job) return failure(CREATE_JOB, GetLastError());
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION info = {0};
  info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  if (!SetInformationJobObject(job, JobObjectExtendedLimitInformation,
                               &info, sizeof(info))) {
    DWORD error = GetLastError();
    CloseHandle(job);
    return failure(SET_LIMITS, error);
  }
  if (!AssignProcessToJobObject(job, process)) {
    DWORD error = GetLastError();
    int exited = child && WaitForSingleObject(process, 0) == WAIT_OBJECT_0;
    CloseHandle(job);
    return exited ? 0 : failure(ASSIGN_JOB, error);
  }
  return (int64_t)(intptr_t)job;
}

int64_t mh_job_attach(int32_t pid) {
  HANDLE process = OpenProcess(PROCESS_SET_QUOTA | PROCESS_TERMINATE |
                              PROCESS_QUERY_LIMITED_INFORMATION | SYNCHRONIZE,
                              FALSE, (DWORD)pid);
  if (!process) {
    DWORD error = GetLastError();
    return error == ERROR_INVALID_PARAMETER ? 0 : failure(OPEN_PROCESS, error);
  }
  int64_t result = setup_job(process, 1);
  CloseHandle(process);
  return result;
}

/* The outer non-inheritable job must remain open until the CLI exits.
 * Closing it early would also terminate the CLI. */
int64_t mh_cli_guard(void) {
  int64_t result = setup_job(GetCurrentProcess(), 0);
  return result < 0 ? result : 0;
}
#else
int64_t mh_job_attach(int32_t pid) { (void)pid; return 0; }
int64_t mh_cli_guard(void) { return 0; }
#endif
