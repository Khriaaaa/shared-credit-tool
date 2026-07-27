# Permission Modes

## dangerous (default)

Full local control. Command policy gates, Landlock, environment filtering, and
temporary HOME isolation are disabled. Commands inherit the complete host
environment and the operating-system privileges of the server process.

```powershell
shared-credit-tool --stdio
```

## trusted

Allows network access, shell expansion, and inline scripts, but retains secret
filtering, destructive-command checks, Landlock where available, and an
isolated command HOME/TEMP.

```powershell
shared-credit-tool --stdio --permission-mode trusted
```

## safe

Adds stricter command gates and blocks network-looking commands, shell
expansion, inline scripts, destructive commands, and paths outside the selected
workspace.

```powershell
shared-credit-tool --stdio --permission-mode safe --workspace C:\path\to\project
```

These modes control server-side execution only. Windows Administrator or Unix
root access still depends on how the server process was launched.
