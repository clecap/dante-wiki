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
## AWS S3 Backup System Configuration
##
setPref "aws-accesskey"                "${AWS_ACCESS_KEY_ID}"
setPref "aws-secretaccesskey"          "${AWS_SECRET_ACCESS_KEY}"
setPref "aws-region"                   "${AWS_DEFAULT_REGION}"
setPref "aws-bucketname"               "${AWS_BUCKETNAME}"
setPref "aws-encpw"                    "${MY_AWS_CRYPTO_PASSWORD}"

##
## SSH Based Backup System Configuration
##
setPref 'ssh-host'              "${SSH_HOST}"
setPref 'ssh-host-pubsha256'    "${SSH_HOST_PUBSHA256}"
setPref 'ssh-dump-user'         "${SSH_DUMP_USER}"
setPref 'ssh-dump-pw'           "${SSH_DUMP_PW}"
setPref 'ssh-restore-user'      "${SSH_RESTORE_USER}"
setPref 'ssh-restore-pw'        "${SSH_RESTORE_PW}"
setPref 'ssh-encpw'             "${SSH_ENCPW}"

##
## GITHUB repository 
##
setPref 'git-repository'              "${GIT_REPOSITORY}"
setPref 'git-branch'                  "${GIT_BRANCH}"
setPref 'git-write-token'             "$GIT_WRITE_TOKEN"
setPref 'git-read-token'              "$GIT_READ_TOKEN"

##
## GITHUB repository containing initial system contents 
##
setPref 'git-dante-system-repository'              "${GIT_DANTE_SYSTEM_REPOSITORY}"
setPref 'git-dante-system-repository-branch'       "${GIT_DANTE_SYSTEM_BRANCH}"
setPref 'git-dante-system-read-token'              "$GIT_DANTE_SYSTEM_WRITE_TOKEN"
setPref 'git-dante-system-write-token'             "$GIT_DANTE_SYSTEM_READ_TOKEN"

##
## Passwords for local backup encryption
##
setPref 'ssh-encpw'          "${SSH_ENCPW}"


##
## Other API keys
##
setPref "pref-deepl-api-key"             "${DEEPL_API_KEY}"
setPref "pref-openai-organization-key"   "${OPENAI_ORGANIZATION_KEY}"
setPref "pref-openai-api-key"            "${OPENAI_API_KEY}"

#  TODO: this is not longer compatible to the family concept AND it is 
#
#printf "*** Editing \$danteConfigurationHash to $DANTE_CONFIG_HASH\n"
#  sed -i.bak "s/\(\$danteConfigurationHash\s*=\s*\).*\$/\1\"$DANTE_CONFIG_HASH\";/" "${MOUNT}${TARGET}/DanteSettings.php"
#  if [ $? -eq 0 ]; then
#    printf "*** \$danteConfigurationHash successfully changed to '$DANTE_CONFIG_HASH'."
#    printf "A backup of the original DanteSettings.php has been saved as DanteSettings.php.bak\n"
#  else
#    printf "${ERROR}Error: Failed to change \$danteConfigurationHash\n\n${RESET}"
#    exit 1
#  fi
#



setPref "user-preferences-have-been-set-by-dante"    "TRUE"


# clear mysql root password again
export MYSQL_PWD=""
