# Security Policy

## Supported Versions

The latest commit on the default branch is the only supported version.

## Reporting a Vulnerability

Please report security vulnerabilities privately via GitHub Security Advisories:

1. Go to the repository's **Security** tab.
2. Click **Report a vulnerability**.
3. Provide:
   - A description of the issue
   - Steps to reproduce
   - Potential impact
   - Any suggested mitigations

You will receive an initial response within 7 days. If the report is confirmed, a fix will be prepared privately and released with an advisory.

Please do **not** open public issues for security problems.

## Scope

This repository packages LiteLoaderCC and its plugins. Security issues within that software should be reported to the upstream project. This repo's security scope covers:

- A pinned source whose code was not read, or a `reviewed` mark that does not match what was read
- Build-time supply-chain issues (unpinned inputs, missing hash verification)
- A change the packaging makes to the Claude desktop app beyond adding the loader
- Misconfigured CI secrets or tokens
