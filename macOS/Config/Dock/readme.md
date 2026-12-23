# Configure the macOS Dock with Microsoft Intune

These samples demonstrate how to configure the macOS Dock through Microsoft Intune, either automatically during device provisioning or on demand through Company Portal. The newer Zsh scripts also provide a way to preserve the existing Dock configuration of users who already have a Mac.

> **🚨 HUGE THANKS to [Tobias Almen](https://almenscorner.io)! 🚨**  
> Tobias was absolutely instrumental in getting this to work reliably via the Intune Script agent. Without his help, I’d probably still be banging my head against the wall. Check out his blog [Almen's Intune Corner](https://almenscorner.io)—seriously, he's awesome!

## Files in this directory

| File | Purpose |
| --- | --- |
| [dock.zsh](dock.zsh) | Configures the signed-in user's Dock with a predefined set of applications using dockutil. Supports ADE/DEP checks and skipping previously marked users. |
| [dockConfiguredMarker.zsh](dockConfiguredMarker.zsh) | Creates the user-specific Dock configuration marker without changing the existing Dock. Intended for existing Macs before rolling out the new Dock configuration. |
| [dockv5.sh](dockv5.sh) | Earlier Bash-based Dock configuration sample, which supports dockutil or direct modification of Dock preferences. |
| [dock.pkg](dock.pkg) | Placeholder package used for the optional Company Portal self-service deployment. |
| [Config Dock via Company Portal.mp4](Config%20Dock%20via%20Company%20Portal.mp4) | Video demonstrating the Company Portal deployment workflow. |

## Prerequisites

- Root privileges. Both newer scripts use Zsh (`/bin/zsh`); the legacy `dockv5.sh` uses Bash.
- A signed-in macOS user with an existing home directory and Library/Preferences directory.
- ADE/DEP enrollment when `abmcheck=true` (the default for both Zsh scripts).
- Access to the dockutil download location if using `dock.zsh` and dockutil is not already installed.

Test the scripts on a non-production Mac before deployment. Dock configuration replaces the user's existing pinned items; it does not uninstall applications.

## Script usage guide

### 1. dock.zsh — Configure the Dock

This script is intended for administrators who want a consistent initial Dock layout on newly provisioned Macs while allowing users to personalize the Dock afterwards.

#### Configuration options

The following settings are defined near the beginning of the script.

| Variable | Default | Description |
| --- | --- | --- |
| `appname` | `Dock` | Script name used for logging. |
| `waitForApps` | `true` | Waits for the listed applications to appear at their specified paths before configuring the Dock. Set to `false` to configure the Dock with applications that are already available. |
| `abmcheck` | `true` | Checks for Automated Device Enrollment (ADE, formerly DEP). Set to `false` to allow configuration on BYOD Macs. |
| `skipIfDockConfigured` | `true` | Skips configuration if the signed-in user's `.dockconfigured` file already exists. Set to `false` to configure the Dock regardless of the marker. |
| `dockutilpkg` | dockutil 3.1.3 | URL of the dockutil installer package. An existing installation at `/usr/local/bin/dockutil` is reused. |
| `logandmetadir` / `log` | See [logging](#logging-and-troubleshooting) | Directory and file for script output. |
| `dockapps` | See below | Ordered list of application bundle paths to pin to the Dock. |

Unlike `dockv5.sh`, this script always uses dockutil and has no `useDockUtil` option.

#### Default Dock layout

Applications are added in the following order:

1. Apps (or Launchpad on older macOS versions)
2. Microsoft Edge
3. Microsoft Outlook
4. Microsoft Word
5. Microsoft Excel
6. Microsoft PowerPoint
7. Microsoft OneNote
8. Microsoft Teams
9. Company Portal
10. System Settings (or System Preferences on older macOS versions)

```
dockapps=(  "/System/Applications/$LaunchPadApp"
            "/Applications/Microsoft Edge.app"
            "/Applications/Microsoft Outlook.app"
            "/Applications/Microsoft Word.app"
            "/Applications/Microsoft Excel.app"
            "/Applications/Microsoft PowerPoint.app"
            "/Applications/Microsoft OneNote.app"
            "/Applications/Microsoft Teams.app"
            "/Applications/Company Portal.app"
            "/System/Applications/$settingsApp")
```

The user's Downloads folder is also added as a stack, displayed as a fan and sorted by date added.

To customize the layout, edit the `dockapps` array. Use the actual bundle paths of applications in your environment and arrange them in the required order. Remove applications that should not be included, particularly if `waitForApps=true`.

#### What the script does

1. Prepares the log directory and waits for the Dock process to run, to avoid configuring a Setup Assistant account.
2. Identifies the active console user, UID and home directory.
3. If enabled, checks ADE/DEP enrollment by looking for `Enrolled via DEP: Yes` in the output of `profiles status -type enrollment`. If this text is not present, the script skips configuration.
4. Checks the user's marker file if `skipIfDockConfigured=true`. If it exists, the script exits successfully without modifying the Dock.
5. If enabled, checks the application bundle paths every five seconds until all are present or until its configured 7,200-second (two-hour) wait expires.
6. Installs the specified dockutil package if the utility is missing.
7. Clears the existing Dock items and adds the available applications in the configured order, followed by the Downloads stack.
8. Restarts the Dock and creates the `.dockconfigured` marker.
9. If swiftDialog is installed, writes progress and completion statuses to `/var/tmp/dialog.log` for compatible provisioning workflows.

> [!IMPORTANT]
> The application wait is an internal script setting; Microsoft Intune's shell script execution limit is 60 minutes. A script that runs for longer can be terminated before reaching Dock configuration. Also, the initial wait for the Dock process has no separate timeout. Ensure the required applications and user session are available in time, shorten the wait to suit your deployment, or use `waitForApps=false`. When the script's own application wait expires, it continues with the applications that are present.

#### Log file examples: dock.zsh

**Note:** The default log file is `/Library/Logs/Microsoft/IntuneScripts/Dock/Dock.log`. To collect the log remotely, see [Troubleshoot macOS shell script policies using log collection](https://learn.microsoft.com/en-us/intune/device-management/tools/run-shell-scripts-macos#troubleshoot-macos-shell-script-policies-using-log-collection).

The following are illustrative examples based on the script's actual log messages. Timestamps and conditions are examples, not logs collected from a real Mac.

**Example 1: Dock configuration on a new Mac**

In this example, the Mac is ADE/DEP-enrolled, all applications are available, dockutil is already installed, and swiftDialog is present.

```text
##############################################################
# Wed Dec 23 09:00:00 EET 2026 | Starting running of script Dock
##############################################################

Wed Dec 23 09:00:00 EET 2026 | Checking MDM Profile Type
Enrolled via DEP: Yes
Wed Dec 23 09:00:01 EET 2026 | Device is ABM Managed
Wed Dec 23 09:00:01 EET 2026 | Waiting for apps to be installed...
Wed Dec 23 09:00:01 EET 2026 | Updating Swift Dialog monitor for Dock to [wait]
Wed Dec 23 09:00:01 EET 2026 | All apps are installed
Wed Dec 23 09:00:01 EET 2026 | Configuring dock with dockutil
Wed Dec 23 09:00:01 EET 2026 | dockutil is already present
Wed Dec 23 09:00:01 EET 2026 | Updating Swift Dialog monitor for Dock to [wait]
Wed Dec 23 09:00:02 EET 2026 | Adding /System/Applications/Apps.app to Dock...
Wed Dec 23 09:00:02 EET 2026 | Adding /Applications/Microsoft Edge.app to Dock...
Wed Dec 23 09:00:03 EET 2026 | Adding /Applications/Microsoft Outlook.app to Dock...
Wed Dec 23 09:00:03 EET 2026 | Adding /Applications/Microsoft Word.app to Dock...
Wed Dec 23 09:00:04 EET 2026 | Adding /Applications/Microsoft Excel.app to Dock...
Wed Dec 23 09:00:04 EET 2026 | Adding /Applications/Microsoft PowerPoint.app to Dock...
Wed Dec 23 09:00:05 EET 2026 | Adding /Applications/Microsoft OneNote.app to Dock...
Wed Dec 23 09:00:05 EET 2026 | Adding /Applications/Microsoft Teams.app to Dock...
Wed Dec 23 09:00:06 EET 2026 | Adding /Applications/Company Portal.app to Dock...
Wed Dec 23 09:00:06 EET 2026 | Adding /System/Applications/System Settings.app to Dock...
Wed Dec 23 09:00:07 EET 2026 | Updating Swift Dialog monitor for Dock to [success]
```

The script also attempts to create the marker at the end but does not log marker creation separately. SwiftDialog status messages appear only if swiftDialog is installed.

**Example 2: Dock configuration skipped because the marker already exists**

```text
##############################################################
# Wed Dec 23 09:15:00 EET 2026 | Starting running of script Dock
##############################################################

Wed Dec 23 09:15:00 EET 2026 | Checking MDM Profile Type
Enrolled via DEP: Yes
Wed Dec 23 09:15:01 EET 2026 | Device is ABM Managed
Wed Dec 23 09:15:01 EET 2026 | Dock marker found - Skipping Dock configuration
Wed Dec 23 09:15:01 EET 2026 | Updating Swift Dialog monitor for Dock to [success]
```

**Exit status:** `0`. The user keeps the existing Dock layout.

### 2. dockConfiguredMarker.zsh — Preserve an existing Dock

Use this script to mark the accounts of existing Mac users before deploying `dock.zsh` with `skipIfDockConfigured=true`.

The marker is a hidden, normally empty file:

```text
~/Library/Preferences/.dockconfigured
```

Both Zsh scripts use the identified user's home directory, rather than the root user's home directory.

#### Configuration options

| Variable | Default | Description |
| --- | --- | --- |
| `appname` | `DockConfiguredMarker` | Script name used for its own log file. |
| `abmcheck` | `true` | Only creates the marker on ADE/DEP-enrolled devices. Disable this check if you want to deploy the script to BYOD-devices. |
| `logandmetadir` / `log` | See [logging](#logging-and-troubleshooting) | Directory and file for marker script output. |

#### What the script does

1. Confirms that it is running as root and initializes logging.
2. Performs the ADE/DEP check if enabled. A device that does not report DEP enrollment is intentionally skipped.
3. Identifies the signed-in console user, excluding the login window, root and Setup Assistant accounts.
4. Resolves the user's actual home directory and validates that the Preferences directory exists.
5. Checks for `.dockconfigured`. If the file exists, it leaves it unchanged and returns success.
6. If the file is missing, creates it under the user's own account and verifies that the file exists.

This script does not use dockutil, wait for the Dock process or applications, restart the Dock, or change any Dock preference.

#### Exit codes

| Exit code | Meaning |
| --- | --- |
| `0` | Marker created, marker already exists, or device intentionally skipped by the enrollment check. |
| `1` | Root privileges are missing, no eligible console user is signed in, the log or home directory cannot be prepared, or marker creation fails. |

When no eligible user is signed in, the script returns an error immediately rather than waiting. Configure retry behavior in Intune if needed, and confirm the marker is present after the user signs in.

#### Log file examples: dockConfiguredMarker.zsh

**Note:** The default log file is `/Library/Logs/Microsoft/IntuneScripts/DockConfiguredMarker/DockConfiguredMarker.log`. To collect the log remotely, see [Troubleshoot macOS shell script policies using log collection](https://learn.microsoft.com/en-us/intune/device-management/tools/run-shell-scripts-macos#troubleshoot-macos-shell-script-policies-using-log-collection).

The following examples use the script's actual log messages, with illustrative timestamps and the sample username `johndoe`.

**Example 1: Marker successfully created**

```text
##############################################################
# Wed Dec 23 08:30:00 EET 2026 | Starting running of script DockConfiguredMarker
##############################################################

Wed Dec 23 08:30:00 EET 2026 | Checking MDM Profile Type
Enrolled via DEP: Yes
Wed Dec 23 08:30:01 EET 2026 | Device is ABM Managed
Wed Dec 23 08:30:01 EET 2026 | Creating Dock configuration marker
Wed Dec 23 08:30:01 EET 2026 | Creating Dock marker - /Users/johndoe/Library/Preferences/.dockconfigured
Wed Dec 23 08:30:01 EET 2026 | Dock marker successfully created for johndoe
```

**Exit status:** `0`. The marker is created without changing the existing Dock.

**Example 2: Marker already exists**

```text
##############################################################
# Wed Dec 23 08:45:00 EET 2026 | Starting running of script DockConfiguredMarker
##############################################################

Wed Dec 23 08:45:00 EET 2026 | Checking MDM Profile Type
Enrolled via DEP: Yes
Wed Dec 23 08:45:01 EET 2026 | Device is ABM Managed
Wed Dec 23 08:45:01 EET 2026 | Creating Dock configuration marker
Wed Dec 23 08:45:01 EET 2026 | Dock marker already exists - /Users/johndoe/Library/Preferences/.dockconfigured
```

**Exit status:** `0`. The existing marker and Dock remain unchanged.

**Example 3: No eligible user is signed in**

```text
##############################################################
# Wed Dec 23 09:10:00 EET 2026 | Starting running of script DockConfiguredMarker
##############################################################

Wed Dec 23 09:10:00 EET 2026 | Checking MDM Profile Type
Enrolled via DEP: Yes
Wed Dec 23 09:10:01 EET 2026 | Device is ABM Managed
Wed Dec 23 09:10:01 EET 2026 | No eligible logged in user. Unable to create user-specific Dock marker
```

**Exit status:** `1`. No marker is created; retry when the intended user has signed in.

### How the scripts work together

With the default `skipIfDockConfigured=true` in `dock.zsh`:

| Scenario | Marker state | Result of running dock.zsh |
| --- | --- | --- |
| Existing Mac prepared with the marker script | Present | Existing Dock stays unchanged. |
| Newly provisioned Mac | Absent | Dock configuration is attempted and the marker is created at the end. |
| Subsequent execution for a marked user | Present | Dock configuration is skipped. |
| Administrator deliberately sets `skipIfDockConfigured=false` | Either | Dock is reconfigured regardless of the marker. |

This workflow is intended primarily for individually assigned work Macs. The marker is user-specific, not device-specific: a different user account on the same Mac has its own marker, and a migrated user profile may carry the marker to a replacement Mac.

> [!NOTE]
> The marker is a skip flag, not proof that Dock configuration succeeded. The marker-only script deliberately creates it without configuring the Dock. In addition, the current `dock.zsh` does not stop on every dockutil or marker creation error. Check the actual Dock layout and logs when validating deployment.

## Deployment

### Recommended rollout for an existing Mac fleet

To protect users' current Dock arrangements while configuring new Macs automatically:

1. Create a device group containing the existing Macs that should keep their current Dock layout. Do not include future devices in this marker deployment.
2. In Intune, upload `dockConfiguredMarker.zsh` as a macOS shell script and assign it to that group.
3. Verify that the expected users on those devices have the marker. A successful Intune status alone does not establish that the marker was created, because an enrollment-check skip also returns zero.
4. Keep devices whose marker has not yet been verified outside the Dock-configuration assignment until they are ready, including devices that are offline.
5. Deploy `dock.zsh` to new or prepared devices with `skipIfDockConfigured=true`. Keep the marker script restricted to the existing fleet; running it on a new Mac before Dock configuration would prevent the intended setup.

> [!WARNING]
> Do not deploy both scripts simultaneously to all Macs and assume they will run in order. Intune can execute shell scripts in parallel. Complete and verify the marker deployment on the existing fleet first.

### Deployment as a required shell script

In the [Intune admin center](https://intune.microsoft.com/), go to **Devices > By platform > macOS > Manage devices > Scripts** and add the appropriate script.

Suggested settings (example):

| Intune setting | Marker script | Dock configuration script |
| --- | --- | --- |
| Run script as signed-in user | No (root) | No (root) |
| Hide script notifications on devices | Yes | According to organizational preference |
| Script frequency | Not configured (one-time) | Not configured (one-time) |
| Max number of times to retry if script fails | 3 (example) | According to deployment requirements |
| Assignments | Existing Macs only | New Macs or verified, prepared devices |

For automated initial setup, use `waitForApps=true` if the intended applications will be available within the execution limit. Ensure that missing or optional applications do not cause unnecessary delays.

For a deliberately recurring Dock configuration, be aware that `skipIfDockConfigured=false` will replace users' pinned items on every run. The scripts do not continuously enforce or lock the Dock.

See [Use shell scripts on macOS devices in Microsoft Intune](https://learn.microsoft.com/en-us/intune/device-management/tools/run-shell-scripts-macos) for the current agent requirements, settings and execution limits.

### Deployment as self-service via Company Portal

If users should be able to request a standard Dock layout themselves, use the included `dock.pkg` as a macOS unmanaged PKG app. The original deployment sample uses an empty package with the receipt identifier `com.intune.dock`.

1. Add [dock.pkg](dock.pkg) to Intune as a macOS PKG app.
2. Paste the contents of the chosen Dock configuration script into the app's post-install script field.
3. For on-demand setup using `dock.zsh`, set `waitForApps=false`. If the purpose is to let users explicitly reset their Dock, also set `skipIfDockConfigured=false` for this self-service copy. Otherwise, an existing marker will make the script skip the reset.
4. Assign the app as **Available** to the intended users.
5. Test the Company Portal installation and confirm the resulting Dock layout. A PKG installation reported as successful does not, by itself, establish successful post-install script execution.

The older `dockv5.sh` is also available for the original self-service workflow, with `waitForApps=false` and the preferred configuration method.

See [Add an unmanaged macOS PKG app to Microsoft Intune](https://learn.microsoft.com/en-us/intune/intune-service/apps/macos-unmanaged-pkg) for post-install script requirements. An example of the original deployment is included in [this video](Config%20Dock%20via%20Company%20Portal.mp4):

https://github.com/user-attachments/assets/c565611d-a798-4b64-847f-04f69955b04d

## Manual testing

Run the scripts from Terminal on a test Mac while signed in as the intended user. Open Terminal in the directory containing the scripts.

To create the marker without changing the Dock:

```bash
sudo /bin/zsh ./dockConfiguredMarker.zsh
```

To verify the marker for the signed-in user, without sudo:

```bash
ls -la ~/Library/Preferences/.dockconfigured
```

An empty file is expected. In Finder, open `~/Library/Preferences/` and press Command + Shift + Period to display hidden files.

To test whether the marked user is correctly skipped, set `skipIfDockConfigured=true` and run:

```bash
sudo /bin/zsh ./dock.zsh
```

Review the log for the marker skip message. Test configuration of an unmarked user on a separate test Mac or test account; the configuration script will replace its Dock pins. When testing on a Mac that is not ADE/DEP enrolled, change `abmcheck` to `false` in the local test copies only if appropriate.

## Logging and troubleshooting

| Script | Log file |
| --- | --- |
| `dock.zsh` | `/Library/Logs/Microsoft/IntuneScripts/Dock/Dock.log` |
| `dockConfiguredMarker.zsh` | `/Library/Logs/Microsoft/IntuneScripts/DockConfiguredMarker/DockConfiguredMarker.log` |
| `dockv5.sh` | `/Library/Logs/Microsoft/IntuneScripts/addAppstoDock/addAppstoDock.log` |

For example, review the marker script's log in Terminal:

```bash
sudo tail -n 50 /Library/Logs/Microsoft/IntuneScripts/DockConfiguredMarker/DockConfiguredMarker.log
```

| Log message or symptom | What to check |
| --- | --- |
| `Dock marker already exists` | The user is already marked; no changes are necessary. |
| `Dock marker successfully created` | Verify the marker in the intended user's home directory. |
| `Dock marker found - Skipping Dock configuration` | Expected when the skip option is enabled and the marker exists. |
| `This device is not ABM managed` | Review the ADE/DEP status and whether `abmcheck=true` is intended. |
| `No eligible logged in user` | Have the intended user sign in and retry the marker script. |
| `Timeout reached` or incomplete Dock configuration | Check application installation paths, Intune execution limits, dockutil availability and the log. |

You can also inspect the enrollment state with:

```bash
sudo profiles status -type enrollment
```

## Legacy script: dockv5.sh

The earlier Bash-based sample remains available for environments that need a choice of configuration method.

| Option | Current default | Description |
| --- | --- | --- |
| `useDockUtil` | `false` | Uses dockutil when enabled; otherwise modifies the Dock's preferences through `defaults`. |
| `waitForApps` | `true` | Waits for the specified application paths; the legacy application wait is 900 seconds (15 minutes). |
| `dockapps` | Defined in the script | Ordered list of applications; the legacy sample includes additional tools such as Visual Studio Code, Microsoft AutoUpdate, App Store and Terminal. |

Although the legacy script writes a `.dockconfigured` file, it does not check for that marker before reconfiguring the Dock. It also does not implement the newer `abmcheck` or `skipIfDockConfigured` options. Use `dock.zsh` for the marker-based rollout described above.

## References

- [Microsoft Intune: macOS shell scripts](https://learn.microsoft.com/en-us/intune/device-management/tools/run-shell-scripts-macos)
- [Microsoft Intune: unmanaged macOS PKG apps](https://learn.microsoft.com/en-us/intune/intune-service/apps/macos-unmanaged-pkg)
- [dockutil project](https://github.com/kcrawford/dockutil)
- [Almen's Intune Corner](https://almenscorner.io/)

These are sample scripts provided as-is. Review and test them in your own environment before production deployment.
