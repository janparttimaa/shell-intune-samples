# Check Apple Account

This Extension Attribute script returns the user's macOS Apple Account sign-in status and username to Microsoft Intune. It can be used to inventory Apple Accounts (formerly Apple IDs) on managed Mac devices.

The script checks the currently logged-in console user by querying the local macOS accounts database (`Accounts4.sqlite`). If the database is not found, it attempts to read the legacy `MobileMeAccounts.plist` preference file. The script is read-only and does not sign users in or out, modify account settings, or collect passwords or authentication tokens.

## Pre-requisites

* The Mac devices must be managed by Microsoft Intune and have the [Microsoft Intune Management Agent](https://learn.microsoft.com/en-us/intune/app-management/deployment/management-agent-macos) installed.
* A regular user must be logged in to macOS to determine the user's Apple Account status.
* **The Microsoft Intune Management Agent requires Full Disk Access (FDA)** to read the user's protected macOS accounts database (`Accounts4.sqlite`) for this Custom Attribute. Running the script as root alone is not sufficient.

Ensure Full Disk Access is granted to the Microsoft Intune Management Agent before deploying this script. If the responsible Intune process does not already have this permission, deploy the following PPPC configuration profile to managed Mac devices.

| Platform | Profile type | Setting | Value | More information |
| --- | --- | --- | --- | --- |
| macOS | Settings catalog | Privacy Preferences Policy Control (PPPC) > System Policy All Files | Allow | Required for the Intune Management Agent to read the protected accounts database. Verify the responsible Intune process and configure its exact identifier and code requirement. An additional profile is not needed if the required permission is already granted. |

For more information, see [Privacy Preferences Policy Control](https://support.apple.com/guide/deployment/privacy-preferences-policy-control-payload-dep38df53c2a/web).

## Script Settings (example)

Deploy this script as a **Custom Attribute** rather than a standard shell script.

In the Microsoft Intune admin center, navigate to **Devices > By platform > macOS > Organize devices > Custom attributes for macOS > Add**.

* Name: Apple Account Status
* Description: Extension Attribute script to return the user's macOS Apple Account sign-in status and username.
* Data type of attribute: String
* Script: CheckAppleAccount.zsh
* Assignments: Select the appropriate device or user groups. Start with a pilot group.
* Execution frequency: Every 8 hours (managed automatically by Intune).

For additional details, see [Custom attributes for macOS](https://learn.microsoft.com/en-us/intune/device-management/tools/run-shell-scripts-macos#custom-attributes-for-macos).

## Script Output

The script returns a single-line string to Intune. It does not create a separate log file. Results can be viewed under the custom attribute's **Device status** or **User status** reports.

| AppleAccountSignedIn | Description |
| --- | --- |
| Yes | At least one Apple Account is active and authenticated in the local database, or the legacy preference explicitly reports a sign-in. |
| No | The accounts database was read successfully and contains no matching Apple Account records. |
| Unknown | The sign-in status could not be confirmed, for example because of insufficient permissions, missing or unreadable account data, an inactive or unauthenticated account, or no regular console user. |

**Example output when signed in:**

```text
Username=johndoe | AppleAccountSignedIn=Yes | AppleAccount=john.doe@example.com
```

**Example output when not signed in:**

```text
Username=johndoe | AppleAccountSignedIn=No | AppleAccount=none
```

**Example output when the account status cannot be determined:**

```text
Username=johndoe | AppleAccountSignedIn=Unknown | AppleAccount=unknown
```

If multiple Apple Accounts are found that are active and authenticated, their usernames are separated by a semicolon. If an account username is available but its status cannot be confirmed, it may be reported alongside an `Unknown` status.

The script returns exit code 0 when reporting any of the above results. An Intune script result of Success does not necessarily mean that the user is signed in.

## Notes

* The script checks iCloud Apple Account records for the current console user, not separate App Store-only accounts. It does not distinguish the primary account from secondary iCloud accounts, or personal Apple Accounts from Managed Apple Accounts.
* The account database is an undocumented macOS data source, so results should be validated after major macOS updates. See [Fleet Apple Accounts documentation](https://fleetdm.com/tables/apple_accounts) for further information about this data source.
* Apple Account usernames may contain personal email addresses. Ensure collection and access to custom attribute results follow your organization's privacy and data handling policies.
