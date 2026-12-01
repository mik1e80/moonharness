# Security

MoonHarness runs local programs under the invoking account. Use configurations, executables, working directories and output roots you trust. The CLI passes argument vectors directly, accepts local config files, and confines readiness probes to numeric loopback addresses. Children inherit the caller's environment and may print secrets into captured logs. Review reports and logs before sharing them. File permissions depend on the platform.

The orchestrator manages its direct children and limits startup concurrency, timeouts and captured bytes. Apply OS-level isolation separately when needed. Report vulnerabilities privately using GitHub's private vulnerability reporting if enabled, or contact the maintainer without posting sensitive details publicly.
