#!/bin/bash

# DISABLED: install.sh does not yet pass CURRENT_DANTE_BRANCH to build; everything below is dead code until fixed
printf "\e[1;31m*** ERROR: install.sh is currently disabled (does not yet pass CURRENT_DANTE_BRANCH to build)\e[0m\n" >&2
exit 1



export PROJECT="dante-PRODUCTION"


##
## FREQUENTLY CHANGED PARAMETERS 
##

VERSION=1.59                   # Version number, just for identification purposes

TAG="latest"

usage()
{
  cat <<EOF
Usage: $(basename $0) <method> <configuration>

  First parameter:  Method how to get the docker image. Choices:
    build           Build locally
    pull-local      Pull from local docker cache
    pull-dh         Pull from docker hub
    pull-gh         Pull from github

  Second parameter: Configuration to be used. Choices:
    iuk-stage       iuk-stage.informatik.uni-rostock.de
    iuk-dante       iuk-dante.informatik.uni-rostock.de
    local           use the local configuration file configuration.sh

  Version of the command: ${VERSION}

EOF
}


##    
## CONFIGURABLE PARAMETERS
##

## LOCAL configuration
MAIN_DIR="."    # Main directory on the machine INTO which we install, relative to the current working directory

## GITHUB configuration
GIT_OWNER="clecap"             # Owner name of the github repository for the installation
GIT_REPO="dante-wiki"          # Github repository from which we will install
GIT_BRANCH="master"            # Branch which we will install

## DOCKER configuration
LC_SPEC="dante-wiki:${TAG}"                     # specification to be used for a locally built docker image
GH_SPEC="ghcr.io/clecap/dantewiki:${TAG}"       # specification to be used for a docker pull from github
DH_SPEC="docker.io/clecap/dante-wiki:${TAG}"    # specification to be used for a docker pull from docker hub


##
## CALCULATED PARAMETERS
##
INSTALL_DIR="${PWD}/${MAIN_DIR}"


source "$(dirname "${BASH_SOURCE[0]}")/library.sh" || { echo "ERROR: could not read $(dirname "${BASH_SOURCE[0]}")/library.sh"; exit 1; }    # load shell library; also sets DIR and TOP_DIR

##
## PARAMETER PICKUP and HANDLING
##

if [ $# -lt 2 ]; then
  usage
  exit 1
fi

METHOD="$1"             # Method to obtain a docker image.
CONFIGURATION="$2"      # Configuration to be used

case "$METHOD" in
  build)   SPEC="$LC_SPEC";;
  pull-dh) SPEC="$DH_SPEC" ;;
  pull-gh) SPEC="$GH_SPEC" ;;
  *)       printf "${ERROR}*** Unknown method: $METHOD ${RESET}\n"; exit 1 ;;
esac

# We want to prevent this scenario: The remote ssh has shut down and we nevertheless continue installation
# Different from original intention we install a configuration on a machine for which it was not meant
if [ "$(hostname)" != "$CONFIGURATION" ]; then
  printf "${ERROR}*** WARNING: current hostname '$(hostname)' does not match configuration '${CONFIGURATION}'${RESET}\n"
  CONFIRMED=$(askChoiceDefault " *** Hostname mismatch — are you sure you want to continue? [y/n]" n  y yes  n no)
  [ "$CONFIRMED" = "yes" ] || abort "user did not confirm installing despite hostname mismatch"
fi



set -e
trap 'abort "command failed in line ${LINENO}: ${BASH_COMMAND}"' ERR

##
## MAIN function
##

printBanner

## pull or build docker file
if [ "$METHOD" = "build" ]; then
  build
else
  start "Doing a docker pull for ${SPEC}"
    docker pull ${SPEC}
  ok "Pulled"
fi

start "Providing information on the specified image ${SPEC}"
  getImageInfo "${SPEC}"
ok "Provided information on ${SPEC}"



if [ "$CONFIGURATION" != "local" ]; then
  start "Downloading and decrypting configuration file for ${CONFIGURATION}"
    mkdir -p private && chmod 755 private
    export CONFIG_ENCRYPTED_URL="https://iuk.one/configuration-${CONFIGURATION}.sh.enc"
    read -s -p "Password for decrypting configuration file: " CONFIG_DECRYPTION_KEY && export CONFIG_DECRYPTION_KEY
    docker compose -f "$TOP_DIR/compose/docker-compose-configure.yaml" run --rm get-configuration
  ok "Downloading and decrypting configuration"
fi



start "Reading in the active configuration"
  source "${TOP_DIR}/private/configuration.sh"
ok "Read the active configuration"

start "Removing all docker services for a clean restart (allowing for user abort)"
  listServices
  CONFIRMED=$(askChoiceDefault "Did you *** SAVE *** the  (1) GIT files and (2) the SYSTEM files and (3) the USER content - we will now down all services an status will no longer be recoverable !! [y/n]" n  y yes  n no)
  [ "$CONFIRMED" = "yes" ] || abort "user did not confirm saving before taking down all services"
  downAllServices $TOP_DIR/compose.yaml
ok "Removed all services"


#tlmgr remove --force tlcockpit && rm -f /usr/bin/tlcockpit

# TODO: research if we can also do this with -d for detached mode and make better use of the health check dependency in the yaml file
#  docker compose -f $TOP_DIR/composer/docker-compose-development.yaml up -d

DOCKER_SERVICES="database webserver phpmyadmin"

start  "Starting docker services"
  upServices $TOP_DIR/compose.yaml ${DOCKER_SERVICES}
  waitForWebserverServicing
ok "Docker services are running"

openChrome