#if defined(__linux__)
#include <errno.h>
#include <signal.h>
#include <stdint.h>
#include <unistd.h>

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
#else
typedef int moonharness_process_groups_are_linux_only;
#endif
