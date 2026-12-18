#include <stdint.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>

/* Each non-inheritable handle is owned by one Child until cleanup. */
int64_t mh_job_attach(int32_t pid) {
  HANDLE process = OpenProcess(PROCESS_SET_QUOTA | PROCESS_TERMINATE |
                              PROCESS_QUERY_LIMITED_INFORMATION | SYNCHRONIZE,
                              FALSE, (DWORD)pid);
  if (!process) {
    DWORD error = GetLastError();
    return error == ERROR_INVALID_PARAMETER ? 0 : -(int64_t)error;
  }
  HANDLE job = CreateJobObjectW(NULL, NULL);
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION info = {0};
  info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  if (!job || !SetInformationJobObject(job, JobObjectExtendedLimitInformation,
                                      &info, sizeof(info)) ||
      !AssignProcessToJobObject(job, process)) {
    DWORD error = GetLastError();
    int exited = WaitForSingleObject(process, 0) == WAIT_OBJECT_0;
    if (job) CloseHandle(job);
    CloseHandle(process);
    return exited ? 0 : -(int64_t)error;
  }
  CloseHandle(process);
  return (int64_t)(intptr_t)job;
}

int32_t mh_job_stop(int64_t handle) {
  return TerminateJobObject((HANDLE)(intptr_t)handle, 1) ? 0 : (int32_t)GetLastError();
}

int32_t mh_job_count(int64_t handle) {
  JOBOBJECT_BASIC_ACCOUNTING_INFORMATION info;
  if (!QueryInformationJobObject((HANDLE)(intptr_t)handle,
          JobObjectBasicAccountingInformation, &info, sizeof(info), NULL))
    return -(int32_t)GetLastError();
  return (int32_t)info.ActiveProcesses;
}

void mh_job_close(int64_t handle) { CloseHandle((HANDLE)(intptr_t)handle); }
#else
int64_t mh_job_attach(int32_t pid) { (void)pid; return 0; }
int32_t mh_job_stop(int64_t handle) { (void)handle; return 0; }
int32_t mh_job_count(int64_t handle) { (void)handle; return 0; }
void mh_job_close(int64_t handle) { (void)handle; }
#endif
