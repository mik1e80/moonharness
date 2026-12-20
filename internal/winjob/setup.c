#include <stdint.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <tlhelp32.h>

/* Positive = handle, zero = child gone, negative = operation and full DWORD.
 * Capture the error before cleanup calls can change the last-error value. */
enum operation { OPEN_PROCESS = 1, CREATE_JOB, SET_LIMITS, ASSIGN_JOB, VERIFY_CHILD };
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
    /* A short-lived process can already be terminating while its handle
     * is not signaled yet. Only wait on the failure path and only accept
     * a confirmed exit from the handle we verified. */
    int exited = child && WaitForSingleObject(process, 100) == WAIT_OBJECT_0;
    CloseHandle(job);
    return exited ? 0 : failure(ASSIGN_JOB, error);
  }
  return (int64_t)(intptr_t)job;
}

/* Hold the opened handle through verification and assignment. A stale PID
 * must never enroll a process belonging to another parent in a kill job. */
static DWORD verify_child(DWORD pid) {
  HANDLE snapshot = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if (snapshot == INVALID_HANDLE_VALUE) return GetLastError();
  PROCESSENTRY32W entry = {0};
  entry.dwSize = sizeof(entry);
  DWORD error = ERROR_NOT_FOUND;
  if (Process32FirstW(snapshot, &entry)) {
    do {
      if (entry.th32ProcessID == pid) {
        error = entry.th32ParentProcessID == GetCurrentProcessId()
          ? ERROR_SUCCESS : ERROR_ACCESS_DENIED;
        break;
      }
    } while (Process32NextW(snapshot, &entry));
  } else {
    error = GetLastError();
  }
  CloseHandle(snapshot);
  return error;
}

int64_t mh_job_attach(int32_t pid) {
  HANDLE process = OpenProcess(PROCESS_SET_QUOTA | PROCESS_TERMINATE |
                              PROCESS_QUERY_LIMITED_INFORMATION | SYNCHRONIZE,
                              FALSE, (DWORD)pid);
  if (!process) {
    DWORD error = GetLastError();
    return error == ERROR_INVALID_PARAMETER ? 0 : failure(OPEN_PROCESS, error);
  }
  DWORD error = verify_child((DWORD)pid);
  DWORD state = WaitForSingleObject(process, 0);
  if (state == WAIT_FAILED) error = GetLastError();
  if (state != WAIT_TIMEOUT || error != ERROR_SUCCESS) {
    CloseHandle(process);
    return state == WAIT_OBJECT_0 ? 0 : failure(VERIFY_CHILD, error);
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
