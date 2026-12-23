# Check Language and Locale Settings

## Overview

[CheckLanguageAndLocaleSettings.zsh](./CheckLanguageAndLocaleSettings.zsh) is a macOS custom attribute script for Microsoft Intune. It reports the currently logged-in console user's username, primary preferred language and regional locale settings as a single string.

Use this script to inventory language and region preferences across managed Macs, identify configuration differences and troubleshoot localization issues. It is read-only and does not change any user or device settings.

## How it works

1. Identifies the current console user using the owner of `/dev/console`.
2. If no regular user is logged in, returns a default result and exits successfully.
3. Retrieves the console user's UID and uses `launchctl asuser` and `sudo -u` to read preferences in that user's context.
4. Reads the first language from `AppleLanguages` and the locale from `AppleLocale` in `NSGlobalDomain`.
5. Returns all three values in a pipe-separated string. Missing language or locale values are reported as `unknown`.

## Example output

A Mac with English (United States) as the primary language and Finland as the locale might return:

```text
Username=jdoe | Language=en-US | Locale=fi_FI
```

A Mac with Finnish language and locale settings might return:

```text
Username=jdoe | Language=fi-FI | Locale=fi_FI
```

If no regular console user is logged in:

```text
Username=none | Language=unknown | Locale=unknown
```

| Field | Description |
| --- | --- |
| `Username` | Short username of the current console user. |
| `Language` | First entry in the user's preferred language list. |
| `Locale` | User's configured locale, which influences regional formatting such as dates, numbers and currency. |

Language identifiers and locale strings may vary depending on the user's configuration and macOS version. The script does not normalize these values.

## Deploy with Microsoft Intune

1. Download [CheckLanguageAndLocaleSettings.zsh](./CheckLanguageAndLocaleSettings.zsh).
2. Sign in to the [Microsoft Intune admin center](https://intune.microsoft.com/).
3. Navigate to **Devices > By platform > macOS > Organize devices > Custom attributes for macOS** and select **Add**.
4. Configure the custom attribute using the following settings (example):

   | Setting | Value |
   | --- | --- |
   | Name | Check Language and Locale Settings |
   | Description | Reports the current console user's macOS language and locale preferences. |
   | Data type of attribute | String |
   | Script | `CheckLanguageAndLocaleSettings.zsh` |

5. Assign the profile to the appropriate user or device groups.
6. Review the configuration and select **Add**.

To view the collected values, open the custom attribute profile and check its **Device status** or **User status** report. The output appears in the **Result** column. Intune custom attribute scripts run on an approximately eight-hour reporting cycle.

## Test locally

On a Mac, open Terminal in the directory containing the script and run:

```sh
sudo /bin/zsh ./CheckLanguageAndLocaleSettings.zsh
```

Verify the returned language and locale against the logged-in user's settings under **System Settings > General > Language & Region**.

## Notes and limitations

- Only the current console user's settings are collected; other local accounts are not inventoried.
- The script reports the user's first preferred language, not the complete list or per-application language overrides.
- The locale and language can differ. This is normal and does not indicate a configuration error.
- If a preference cannot be read, or if the language parser does not find a quoted value, the corresponding field is `unknown`. A successful Intune status does not necessarily mean every field was retrieved.
- The result is a snapshot from the most recent script run, not real-time information.
- The result contains a username. Ensure that collecting and reporting this information is consistent with your organization's privacy and data handling policies.

## Disclaimer

This sample is provided as-is. Test it in a pilot environment before deploying it broadly.