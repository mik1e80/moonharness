#include <errno.h>
#include <stdint.h>

#if defined(__linux__) || defined(__APPLE__)
#include <signal.h>
#ifdef __APPLE__
#include <sys/sysctl.h>
#endif
#ifdef __linux__
#include <sys/prctl.h>
#endif
#include <sys/wait.h>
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
#ifdef __APPLE__
  /* A group with only exiting members can transiently reject signals.
     Never turn an actual permissions error into successful cleanup. */
  if (error == EPERM) {
    int mib[] = {CTL_KERN, KERN_PROC, KERN_PROC_PGRP, pid};
    struct kinfo_proc member;
    size_t bytes = sizeof(member);
    if (sysctl(mib, 4, &member, &bytes, NULL, 0) == 0 && bytes == 0) {
      return 1;
    }
    if (sig == 0) return 0;
  }
#endif
  return error == ESRCH ? 1 : -error;
}

int32_t moonharness_enable_subreaper(void) {
#ifdef __linux__
  return prctl(PR_SET_CHILD_SUBREAPER, 1L, 0L, 0L, 0L) == 0 ? 0 : errno;
#else
  return ENOSYS;
#endif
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
