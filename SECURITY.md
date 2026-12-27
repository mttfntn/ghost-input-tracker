# Security policy

## Supported versions

Only the latest release receives fixes. It supports Windows 11 and Windows 10 version 2004 or later.

## What counts as a security problem

The program listens to input events, reads the list of connections and can disable devices. For example: text typed by a program, or keys
pressed on a real keyboard, ending up in the window, the log or a file; a way for another program to make it
run a command or disable a device; or `[block]` being offered for something the mouse or keyboard depends on.

Known and by design: a program can copy a learned signature, programs that imitate a real device aren't
recognized, and malware running as administrator can hide from it. The README lists the other
[known limits](README.md#known-limits).

## Reporting a problem

**Please don't open a public issue.** Report it privately instead: go to the repository's
**Security** tab and choose **Report a vulnerability**
([direct link](https://github.com/mttfntn/ghost-input-tracker/security/advisories/new)).

Please describe the problem and how to reproduce it, without personal data from your log. You'll get a
reply as soon as possible, and the fix will be released before the details are made public.
