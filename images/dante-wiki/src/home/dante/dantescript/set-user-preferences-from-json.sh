#!/bin/bash

# Sets the MediaWiki preferences of user WK_ADMIN_USER in every wiki of the family from JSON files.
# Replacement for set-user-preferences.sh, which takes the values from shell variables.
#
# Needs in the configuration:
#   USER_PREFERENCES_ARRAY   JSON files to be used, each as <directory>/<file>.json or <file>.json relative to PREFERENCES_DIR
#                            An empty array () means: no preferences are set. If files contain the same preference, the last one wins.
#
# Every file is one flat JSON object { "preference-name": "value", ... }, the format of "Dump User Preferences" in DanteBackup.
# They are imported by restorePreferences.php of DanteBackup, which validates the values, skips preferences unknown to
# the wiki, and prints only names of preferences and never their values, since these are credentials.

source /home/dante/dantescript/common-defs.sh

printf "${GREEN}*** THIS IS set-user-preferences-from-json.sh ***** ${RESET}\n"

loadSecrets
export MYSQL_PWD="${MYSQL_ROOT_PASSWORD}"

trap 'failed "command failed: $BASH_COMMAND"' ERR

# directory where private/LIB-JS is mounted
PREFERENCES_DIR=/run/secrets/user-preferences

# same marker as in set-user-preferences.sh, so a database initialized by that script is not changed again
MARKER="user-preferences-have-been-set-by-dante"


##
## Check everything before changing anything
##
declare -p USER_PREFERENCES_ARRAY > /dev/null 2>&1 || failed "USER_PREFERENCES_ARRAY is not set in configuration"

for FILE in "${USER_PREFERENCES_ARRAY[@]}"; do
  # same rule as for IMPORT in bin/make-config.sh: at most one directory, no ..
  [[ "${FILE}" =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)?$ && "${FILE}" != *..* ]] || failed "USER_PREFERENCES_ARRAY: illegal file name ${FILE}"
  [ -f "${PREFERENCES_DIR}/${FILE}" ] && [ -r "${PREFERENCES_DIR}/${FILE}" ]   || failed "cannot read ${PREFERENCES_DIR}/${FILE}"
  php -r 'exit ( is_object ( json_decode ( stream_get_contents ( STDIN ) ) ) ? 0 : 1 );' < "${PREFERENCES_DIR}/${FILE}" \
                                                                               || failed "${PREFERENCES_DIR}/${FILE} does not contain a JSON object"
done

for LOCAL_TARGET in "${TARGET_ARRAY[@]}"; do
  [ -f "${MOUNT}/${LOCAL_TARGET}/extensions/DanteBackup/restorePreferences.php" ] || failed "restorePreferences.php is missing in extension DanteBackup of ${LOCAL_TARGET}"
done


##
## Set the preferences, wiki by wiki
##
for I in "${!TARGET_ARRAY[@]}"; do
  LOCAL_TARGET="${TARGET_ARRAY[$I]}"
  LOCAL_DB_NAME="${MY_DB_NAME_ARRAY[$I]}"

  # skip this wiki if its preferences have already been set in an earlier run; status 1 only means that the marker is not set
  STATUS=0
  PREFS_DONE=$(getUserPreference "${MY_DB_HOST}" "${LOCAL_DB_NAME}" "${WK_ADMIN_USER}" "${MARKER}") || STATUS=$?
  [ "${STATUS}" -le 1 ] || failed "could not read preference ${MARKER} in ${LOCAL_DB_NAME}"
  if [ "${PREFS_DONE}" = "TRUE" ]; then
    printf "${GREEN}*** ${LOCAL_TARGET}: preferences have already been set by dante, skipping${RESET}\n"
    continue
  fi

  for FILE in "${USER_PREFERENCES_ARRAY[@]}"; do
    printf "\n*** ${LOCAL_TARGET}: setting preferences of ${WK_ADMIN_USER} from ${FILE}\n"
    php "${MOUNT}/${LOCAL_TARGET}/extensions/DanteBackup/restorePreferences.php" --user="${WK_ADMIN_USER}" < "${PREFERENCES_DIR}/${FILE}" \
      || failed "could not set the preferences from ${FILE} in ${LOCAL_TARGET}"
  done

  # only after all files succeeded, so an aborted run is repeated at the next start
  # setUserPreference does not report errors by its exit status, so we read the marker back
  setUserPreference "${MY_DB_HOST}" "${LOCAL_DB_NAME}" "${WK_ADMIN_USER}" "${MARKER}" "TRUE"
  PREFS_DONE=$(getUserPreference "${MY_DB_HOST}" "${LOCAL_DB_NAME}" "${WK_ADMIN_USER}" "${MARKER}") || true
  [ "${PREFS_DONE}" = "TRUE" ] || failed "could not set preference ${MARKER} in ${LOCAL_DB_NAME}"
  printf "${GREEN}*** ${LOCAL_TARGET}: DONE setting preferences${RESET}\n"
done

printf "\n${GREEN}*** set-user-preferences-from-json.sh completed${RESET}\n"
