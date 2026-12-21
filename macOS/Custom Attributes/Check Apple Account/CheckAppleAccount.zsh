#!/bin/zsh
#set -x

############################################################################################
##
## Extension Attribute script to return the user's macOS Apple Account sign-in status and username
##
############################################################################################

## Copyright (c) 2026 Microsoft Corp. All rights reserved.
## Scripts are not supported under any Microsoft standard support program or service. The scripts are provided AS IS without warranty of any kind.
## Microsoft disclaims all implied warranties including, without limitation, any implied warranties of merchantability or of fitness for a
## particular purpose. The entire risk arising out of the use or performance of the scripts and documentation remains with you. In no event shall
## Microsoft, its authors, or anyone else involved in the creation, production, or delivery of the scripts be liable for any damages whatsoever
## (including, without limitation, damages for loss of business profits, business interruption, loss of business information, or other pecuniary
## loss) arising out of the use of or inability to use the sample scripts or documentation, even if Microsoft has been advised of the possibility
## of such damages.
## Feedback: neiljohn@microsoft.com

# Get the username of the currently logged-in console user
CURRENT_USER=$(/usr/bin/stat -f "%Su" /dev/console 2>/dev/null)

# Return a single-line String result with separators and exit successfully
report() {
    /usr/bin/printf 'Username=%s | AppleAccountSignedIn=%s | AppleAccount=%s\n' "$CURRENT_USER" "$1" "$2"
    exit 0
}

# Handle cases where no regular user is logged in
case "$CURRENT_USER" in
    ""|root|loginwindow|_mbsetupuser)
        CURRENT_USER=none
        report Unknown unknown
        ;;
esac

# Get the UID of the logged-in user
USER_UID=$(/usr/bin/id -u "$CURRENT_USER" 2>/dev/null) || report Unknown unknown
# Read the actual home directory of the logged-in user from Directory Services
USER_HOME=$(/usr/bin/dscl /Search -read "/Users/$CURRENT_USER" NFSHomeDirectory 2>/dev/null | /usr/bin/sed -n 's/^NFSHomeDirectory: //p')
# Return Unknown if the user's home directory cannot be determined
[[ -n "$USER_HOME" && "$USER_HOME" == /* ]] || report Unknown unknown

# Define the path to the user's macOS accounts database
ACCOUNT_DB="$USER_HOME/Library/Accounts/Accounts4.sqlite"

# Prefer the macOS account database. Do not equate inaccessible data with signed out.
# The AppleAccount account type identifies iCloud accounts, not App Store-only accounts.
if [[ -f "$ACCOUNT_DB" ]]; then
    # Reject a symbolic link and verify that the database belongs to the logged-in user
    [[ ! -L "$ACCOUNT_DB" ]] || report Unknown unknown
    DB_OWNER=$(/usr/bin/stat -f "%u" "$ACCOUNT_DB" 2>/dev/null) || report Unknown unknown
    [[ "$DB_OWNER" == "$USER_UID" ]] || report Unknown unknown

    # Build the query to retrieve only Apple Account (iCloud) records.
    # Yes: at least one account is active and authenticated.
    # No: the readable database contains no matching Apple Account records.
    # Unknown: an account exists but is not confirmed as active and authenticated.
    # Multiple matching usernames are separated by semicolons.
    QUERY="
    WITH apple_accounts AS (
        SELECT NULLIF(TRIM(a.ZUSERNAME), '') AS account_id,
               a.ZACTIVE AS active,
               a.ZAUTHENTICATED AS authenticated
        FROM ZACCOUNT a
        JOIN ZACCOUNTTYPE t ON a.ZACCOUNTTYPE = t.Z_PK
        WHERE t.ZIDENTIFIER = 'com.apple.account.AppleAccount'
    )
    SELECT
        CASE
            WHEN COUNT(*) = 0 THEN 'No'
            WHEN COUNT(CASE WHEN active = 1 AND authenticated = 1 THEN 1 END) > 0 THEN 'Yes'
            ELSE 'Unknown'
        END,
        CASE
            WHEN COUNT(*) = 0 THEN 'none'
            WHEN COUNT(CASE WHEN active = 1 AND authenticated = 1 THEN 1 END) > 0
                THEN COALESCE(REPLACE(GROUP_CONCAT(DISTINCT CASE WHEN active = 1 AND authenticated = 1 THEN account_id END), ',', ';'), 'unknown')
            ELSE COALESCE(REPLACE(GROUP_CONCAT(DISTINCT account_id), ',', ';'), 'unknown')
        END
    FROM apple_accounts;
    "

    # Execute the SQLite query in read-only mode with a three-second lock timeout.
    # Return Unknown if the database cannot be read, including permission errors.
    RESULT=$(/usr/bin/sqlite3 -readonly -batch -noheader -separator '|' -cmd '.timeout 3000' "$ACCOUNT_DB" "$QUERY" 2>/dev/null) || report Unknown unknown

    # The query emits exactly one result, even if no Apple Account rows exist.
    ACCOUNT_STATUS="${RESULT%%|*}"
    ACCOUNT_ID="${RESULT#*|}"

    # Validate the sign-in status and return the final Intune custom attribute result
    case "$ACCOUNT_STATUS" in
        Yes|No|Unknown)
            report "$ACCOUNT_STATUS" "${ACCOUNT_ID:-unknown}"
            ;;
        *)
            report Unknown unknown
            ;;
    esac
fi

# Legacy fallback: if the database is not present, accept an explicitly signed-in
# account from a readable MobileMeAccounts plist. Missing data remains Unknown.
LEGACY_PLIST="$USER_HOME/Library/Preferences/MobileMeAccounts.plist"
if [[ -f "$LEGACY_PLIST" && ! -L "$LEGACY_PLIST" ]]; then
    # Read the first legacy iCloud account username and its local sign-in flag
    ACCOUNT_ID=$(/usr/bin/plutil -extract Accounts.0.AccountID raw -o - "$LEGACY_PLIST" 2>/dev/null) || ACCOUNT_ID=""
    LOGGED_IN=$(/usr/bin/plutil -extract Accounts.0.LoggedIn raw -o - "$LEGACY_PLIST" 2>/dev/null) || LOGGED_IN=""

    # Report Yes only when the legacy preference explicitly indicates a sign-in
    if [[ "$LOGGED_IN" == "true" || "$LOGGED_IN" == "1" ]]; then
        report Yes "${ACCOUNT_ID:-unknown}"
    fi
    # If only the username is available, retain it but report the status as Unknown
    if [[ -n "$ACCOUNT_ID" ]]; then
        report Unknown "$ACCOUNT_ID"
    fi
fi

# Return Unknown if neither data source can establish the sign-in status
report Unknown unknown
