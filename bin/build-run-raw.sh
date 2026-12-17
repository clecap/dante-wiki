#!/bin/bash

source "$(dirname "${BASH_SOURCE[0]}")/library.sh"      

set -e
trap 'abort "command failed in line ${LINENO}: ${BASH_COMMAND}"' ERR

# read in the active configuration
source "${TOP_DIR}/private/configuration.sh"

# docker compose project name; also part of the volume names in compose.yaml
export PROJECT="dante-dev"

# name of the docker volume holding the database of service database (must match volumes: in compose.yaml)
export DB_VOLUME_NAME="${PROJECT}-database"
export DANTE_IMAGE="dante-wiki:latest"



##
## PHASE 1: all user interaction - the user answers all questions first, then the script runs unattended
##

CURRENT_DANTE_BRANCH="$(git branch --show-current)"   

showCurrentBranch
listServices


## ASK user if we have saved
CONFIRMED=$(askChoiceDefault "Did you *** SAVE *** the  (1) GIT files and (2) the SYSTEM files and (3) the USER content [y/n]" n  y yes  n no)
[ "$CONFIRMED" = "yes" ] || abort "user did not confirm saving"

# ASK user how to build the docker image
BUILD_MODE=$(askChoiceDefault "Build docker image using the cache or build from scratch [c]ache / [s]cratch ?" c  c cache  s scratch)

# IF database file exists ask user what to do
REMOVE_DB_VOLUME=no
if docker volume inspect "$DB_VOLUME_NAME" > /dev/null 2>&1; then
  listVolumes
  REMOVE_DB_VOLUME=$(askChoiceDefault "Database volume ${DB_VOLUME_NAME} exists. Do you want to [k]eep the database or [r]emove it and start with an empty database ?" k  k no  r yes)
  if [ "$REMOVE_DB_VOLUME" = "yes" ]; then
    CONFIRMED=$(askChoice "Type delete to confirm deleting the database" delete yes)
  fi
fi

##
## PHASE 2: unattended execution
##


docker compose --project-name "${PROJECT}" down

# if we remove the database volume do this only AFTER the down, since a volume in use by a container cannot be removed
if [ "$REMOVE_DB_VOLUME" = "yes" ]; then
  printf "\n${GREEN}---Removing database volume ${DB_VOLUME_NAME}...${RESET}\n"
  docker volume rm "$DB_VOLUME_NAME"
  listVolumes  
  printf "${GREEN}---DONE${RESET}\n"
fi

if [ "$BUILD_MODE" = "cache" ]; then
  build "$CURRENT_DANTE_BRANCH"
else
  buildNoCache "$CURRENT_DANTE_BRANCH"
fi

# only AFTER the build, so that the IMAGE_* variables passed on by compose.yaml describe the image just built
getImageInfo "${DANTE_IMAGE}"

# TODO: research if we can also do this with -d for detached mode and make better use of the health check dependency in the yaml file
#  docker compose -f $TOP_DIR/composer/docker-compose-development.yaml up -d

##  upServices $TOP_DIR/compose/docker-compose-development.yaml database webserver-raw-https phpmyadmin


docker compose --project-name "${PROJECT}"  up -d database webserver phpmyadmin


waitForWebserverServicing
openChrome

# attach a VS Code window to the running container (needs the "code" command and the Dev Containers extension)
# the URI contains the container name in hex; the folder after it is opened inside the container
# "code" from the PATH, otherwise the copy inside the VS Code app (if the shell command was never installed into the PATH)
# "|| true": under set -e a failing "command -v" would otherwise abort the scripty
CODE_CMD="$(command -v code || true)"
VSCODE_APP_CODE="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
if [ -z "$CODE_CMD" ] && [ -x "$VSCODE_APP_CODE" ]; then
  CODE_CMD="$VSCODE_APP_CODE"
fi
if [ -n "$CODE_CMD" ]; then
  "$CODE_CMD" --folder-uri "vscode-remote://attached-container+$(printf '%s' dante-wiki-container | xxd -p | tr -d '\n')/var/www/html/wiki-dir"
else
  printf "${ERROR}*** VS Code command 'code' not found - not attaching to dante-wiki-container${RESET}\n"
fi