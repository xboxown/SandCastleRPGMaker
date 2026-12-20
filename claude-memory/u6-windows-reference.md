---
name: u6-windows-reference
description: "STANDING RULE 2026-12-20: Ultima 6 Windows is the reference; every IIgs fix/feature must be in Windows U6 too; future changes go to Windows first, IIgs copies it"
metadata:
  type: feedback
---

User 2026-12-20: make sure Ultima 6 Windows has ALL the bug fixes and features done on the Apple IIgs. From now on every change lands in U6 Windows first ("gets the treatment"), and the Apple IIgs uses Windows as the reference.

**Why:** the user wants to move projects between Windows and IIgs (issues.odt 2026-12-19) and expects both to match.
**How to apply:** when fixing an IIgs-only bug, check whether Windows U6 has the same gap and fix it there too. Audit the IIgs-only fixes (b618-b851) for any Windows gaps. Related: [[all-platforms-parity-rule]].
