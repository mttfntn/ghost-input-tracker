# Contributing to Ghost Input Tracker

Thanks for helping! Bug reports, ideas and pull requests are all welcome.

## Reporting a bug or suggesting a feature

Open an [issue](https://github.com/mttfntn/ghost-input-tracker/issues/new/choose) and pick a form:

- **Bug report:** say which version (in the window's title), which Windows, which device, and what happened.
  **Remove file names, folders and anything personal** from the log lines you paste.
- **Feature request:** describe what you're trying to do, not only the solution you have in mind.

Reports about devices are welcome even when everything works. First, check whether someone has already
opened an issue for the same thing, and read the README's
[known limits](https://github.com/mttfntn/ghost-input-tracker#known-limits). Security problems go through
[SECURITY.md](SECURITY.md), not public issues.

## Changing the code

[HANDOVER.md](HANDOVER.md) explains how the project is organized. Read it before a larger change.

1. **Fork** the repository and create a branch for your change.
2. Run the tests from the repository root, on Windows:

   ```
   powershell -ExecutionPolicy Bypass -File tests\test_logic.ps1
   powershell -ExecutionPolicy Bypass -File tests\test_windows.ps1
   python tests\test_package.py
   ```

   Expected: only lines starting with `OK` or `Skipped`, and a few details.
3. **If you fix a bug,** add a test that fails without your fix.
4. **Try it by hand** if you change the window or how a device is recognized, and say which device you used.
5. **Open a pull request.** The template has a short checklist. CI runs the tests on Windows.

### Style

- Windows PowerShell 5.1 and C# 5, plain ASCII, no libraries.
- No network access. Never show or log text typed by programs, or the keys pressed on a real keyboard.
- Comments must say what the code does; check them when you change the code.
- Keep commits small, with messages that explain what changed and how you checked it.

## License

This project is GPL-3.0-or-later. By contributing, you agree that your contribution is released under
the same license.
