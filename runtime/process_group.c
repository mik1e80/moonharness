#if defined(__linux__) && !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include <errno.h>
#include <stdint.h>

#if defined(__linux__)
#include <signal.h>
#include <sys/prctl.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>

int32_t moonharness_has_linux_groups(void) { return 1; }

#if defined(SYS_pidfd_open) && defined(SYS_pidfd_send_signal)
static int pidfd_group_signal(int fd, int signal) {
  // PIDFD_SIGNAL_PROCESS_GROUP from the Linux 6.9 UAPI. Older headers
  // can compile the stub, and older kernels reject the flag at runtime.
  return syscall(SYS_pidfd_send_signal, fd, signal, NULL, 1UL << 2);
}
#endif

int32_t moonharness_open_group_handle(int32_t pid) {
#if defined(SYS_pidfd_open) && defined(SYS_pidfd_send_signal)
  int fd = syscall(SYS_pidfd_open, (pid_t)pid, 0U);
  if (fd >= 0) {
    if (pidfd_group_signal(fd, 0) == 0 || errno == ESRCH) {
      return fd;
    }
    close(fd);
  }
#else
  (void)pid;
#endif
  return -1;
}

void moonharness_close_group_handle(int32_t fd) {
  if (fd >= 0) {
    close(fd);
  }
}

/* A visible leader after waitpid collected our worker owns a reused PID.
 * The kernel keeps an old PGID allocated while members remain in it.
 * This guard cannot make the lookup and the subsequent group syscall atomic. */
static int32_t reject_reused_leader(pid_t pid) {
  if (getpgid(pid) >= 0) {
    return -ESTALE;
  }
  return errno == ESRCH ? 0 : -errno;
}

/* Probe, terminate gracefully, or kill. 1 means the group is gone. */
int32_t moonharness_signal_group(int32_t pid, int32_t fd, int32_t action, int32_t leader_reaped) {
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
#if defined(SYS_pidfd_open) && defined(SYS_pidfd_send_signal)
  if (fd >= 0) {
    if (pidfd_group_signal(fd, sig) == 0) {
      return 0;
    }
    return errno == ESRCH ? 1 : -errno;
  }
#else
  (void)fd;
#endif
  if (leader_reaped) {
    int32_t error = reject_reused_leader((pid_t)pid);
    if (error != 0) {
      return error;
    }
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
  int32_t error = reject_reused_leader((pid_t)pid);
  if (error != 0) {
    return error;
  }
  pid_t result = waitpid(-(pid_t)pid, NULL, WNOHANG);
  if (result > 0 || result == 0) {
    return result > 0 ? 1 : 0;
  }
  error = errno;
  if (error == EINTR) {
    return 1;
  }
  return error == ECHILD ? 0 : -error;
}
#else
int32_t moonharness_has_linux_groups(void) { return 0; }
int32_t moonharness_open_group_handle(int32_t pid) {
  (void)pid;
  return -1;
}
void moonharness_close_group_handle(int32_t fd) { (void)fd; }
int32_t moonharness_signal_group(int32_t pid, int32_t fd, int32_t action, int32_t leader_reaped) {
  (void)pid;
  (void)fd;
  (void)action;
  (void)leader_reaped;
  return -ENOSYS;
}
int32_t moonharness_enable_subreaper(void) { return ENOSYS; }
int32_t moonharness_reap_group_child(int32_t pid) {
  (void)pid;
  return -ENOSYS;
}
#endif
