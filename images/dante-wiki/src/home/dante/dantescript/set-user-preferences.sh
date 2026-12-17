#!/bin/bash

# This entrypoint initializes the database, generates LocalSettings.php and runs update.php

source /home/dante/dantescript/common-defs.sh

printf "${GREEN}*** THIS IS set-user-preferences.sh ***** ${RESET}\n"

loadSecrets
export MYSQL_PWD="${MYSQL_ROOT_PASSWORD}"

trap 'failed "command failed: $BASH_COMMAND"' ERR



##### TODO: SOME of the preferences might still depend on the family member of our wiki family.

##
## Define a shorthand for setting preferences
##
setPref()
{
  local key=$1
  local value=$2
  local LOCAL_DB_NAME
  for LOCAL_DB_NAME in "${MY_DB_NAME_ARRAY[@]}"; do
    setUserPreference "${MY_DB_HOST}" "${LOCAL_DB_NAME}" "${WK_ADMIN_USER}" "${key}" "${value}"
  done
}

##
## Skip everything if the preferences have already been set in an earlier run
##
#  the if prevents the ERR trap from firing when the preference is not set (or cannot be read); then we set the preferences
if PREFS_DONE=$(getUserPreference "${MY_DB_HOST}" "${MY_DB_NAME_ARRAY[0]}" "${WK_ADMIN_USER}" "user-preferences-have-been-set-by-dante") && [ "${PREFS_DONE}" = "TRUE" ]; then
  printf "${GREEN}*** set-user-preferences.sh: preferences have already been set by dante, skipping${RESET}\n"
  export MYSQL_PWD=""
  exit 0
fi



##
## GITHUB repository containing initial system contents 
##
#setPref 'git-dante-system-repository'              "${GIT_DANTE_SYSTEM_REPOSITORY}"
#setPref 'git-dante-system-repository-branch'       "${GIT_DANTE_SYSTEM_BRANCH}"
#setPref 'git-dante-system-read-token'              "$GIT_DANTE_SYSTEM_WRITE_TOKEN"
#setPref 'git-dante-system-write-token'             "$GIT_DANTE_SYSTEM_READ_TOKEN"



##### TODO: FIX THIS
setPref "user-preferences-have-been-set-by-dante"    "TRUE"


# clear mysql root password again
export MYSQL_PWD=""
