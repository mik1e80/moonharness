#include <errno.h>
#include <stdint.h>

#if defined(__linux__)
#include <signal.h>
#include <sys/prctl.h>
#include <sys/wait.h>
#include <unistd.h>

int32_t moonharness_has_linux_groups(void) { return 1; }

/* Probe, terminate gracefully, or kill. 1 means the group is gone. */
int32_t moonharness_signal_group(int32_t pid, int32_t action) {
  if (pid <= 1 || (pid_t)pid == getpgrp()) {
    return -EINVAL;
  }
  int sig;
  switch (action) {
    case 0: sig = 0; break;
    case 1: sig = SIGTERM; break;
    case 2: sig = SIGKILL; break;
    default: return -EINVAL;
  }
  if (kill(-(pid_t)pid, sig) == 0) {
    return 0;
  }
  int error = errno;
  return error == ESRCH ? 1 : -error;
}

int32_t moonharness_enable_subreaper(void) {
  return prctl(PR_SET_CHILD_SUBREAPER, 1L, 0L, 0L, 0L) == 0 ? 0 : errno;
}

/* Called only after the async backend has collected the direct child. */
int32_t moonharness_reap_group_child(int32_t pid) {
  if (pid <= 1 || (pid_t)pid == getpgrp()) {
    return -EINVAL;
  }
  pid_t result = waitpid(-(pid_t)pid, NULL, WNOHANG);
  if (result > 0 || result == 0) {
    return result > 0 ? 1 : 0;
  }
  int error = errno;
  if (error == EINTR) {
    return 1;
  }
  return error == ECHILD ? 0 : -error;
}
#else
int32_t moonharness_has_linux_groups(void) { return 0; }
int32_t moonharness_signal_group(int32_t pid, int32_t action) {
  (void)pid;
  (void)action;
  return -ENOSYS;
}
int32_t moonharness_enable_subreaper(void) { return ENOSYS; }
int32_t moonharness_reap_group_child(int32_t pid) {
  (void)pid;
  return -ENOSYS;
}
#endif
