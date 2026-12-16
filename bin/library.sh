#!/bin/bash

#
# Library functions for composing Docker constellation for DanteWiki
#

# bash color codes
export RESET="\e[0m"; 
export ERROR="\e[1;31m"; 
export GREEN="\e[1;92m";
export BOLD="\e[1m";





printBanner()
{
  printf "\n"
  printf "****************************\n"
  printf "*** QUICK INSTALLER ${VERSION} ***\n"
  printf "****************************\n\n" 
  printf "\n"
  printf "* Running from current working directory ${PWD} \n"
  printf "* Will be installing into ${INSTALL_DIR} \n"
  printf "\n"
  read -p "Proceed ? [y/N] " -n 1 -r
  echo
  [[ $REPLY =~ ^[Yy]$ ]] || { echo "Aborted."; exit 1; }
}



# abort the calling script; also works from inside a subshell such as VAR=$(askChoice ...)
#   - message to stderr, so that it is visible also from inside $(...)
#   - in a subshell, $$ is still the PID of the main script: terminate it with SIGTERM (exit status 143)
abort()
{
  printf "%b" "\n\n$ERROR *** *** *** ABORTED *** *** *** $RESET\n" >&2
  if [ "${BASH_SUBSHELL:-0}" -gt 0 ]; then
    kill -TERM $$
  fi
  exit 1
}


# ask the user to pick one of several options; there is no default, any other answer aborts the calling script
# usage:   VAR=$(askChoice <message> <key> <value> [<key> <value> ...])
# keys are single letters or words, compared case-sensitively; the value of the chosen key is printed on stdout
# the prompt goes to stderr, so that it is shown and not captured by $(...)
# example: BUILD_MODE=$(askChoice "Build using the [c]ache or from [s]cratch ?" c cache s scratch)
askChoice()
{
  local message=$1
  shift
  local reply
  printf "%b" "\n${ERROR}${message}${RESET} " >&2
  read -r reply
  while [ $# -ge 2 ]; do
    if [ -n "$reply" ] && [ "$reply" = "$1" ]; then
      printf '%s' "$2"
      return 0
    fi
    shift 2
  done
  abort
}


# Declare a global variable to store the start time
TIMER_START=0

startTimer() {
  TIMER_START=$(date +%s)
}


start() {
  printf "${GREEN}$1${RESET}\n"
  TIMER_START=$(date +%s)
}


ok() {
  local end_time=$(date +%s)
  local elapsed_time=$((end_time - TIMER_START))
  printf "${GREEN}$1  ${RESET}  Time spent: ${elapsed_time} [sec] \n\n"
}

error() {
  local end_time=$(date +%s%N)
  local elapsed_time=$((end_time - TIMER_START))
  printf "${ERROR}$1  ${RESET} Time spent: ${elapsed_time} [sec]"
}


demoTime()
{
  startTimer
  sleep 3  # Simulate some processing time
  stopTimer
}



doInstallWithGIT()
{
  printf "*** install.sh: Will clone branch $GIT_BRANCH from https://github.com/$GIT_OWNER/$GIT_REPO.git to ${INSTALL_DIR}\n\n"
  read -p "Proceed with cloning? [y/N] " -n 1 -r
  echo
  [[ $REPLY =~ ^[Yy]$ ]] || { echo "Aborted."; exit 1; }
  git clone --depth 1 --branch $GIT_BRANCH https://github.com/$GIT_OWNER/$GIT_REPO.git ${INSTALL_DIR}
}






# wait until webserver is servicing requests
waitForWebserverServicing()
{
  local url=${MW_SITE_SERVER}
  local timeout=240
  local interval=10
  
  local start_time=$(date +%s)

  while true; do
    if curl --output /dev/null --silent --head --insecure --fail "$url"; then
      printf "${GREEN}*** Webservice is serving requests at $url $RESET \n"
      break
    else
      printf "${GREEN}*** Waiting for the webservice to become ready at $url $RESET \n"
    fi
    current_time=$(date +%s)
    elapsed_time=$(( current_time - start_time ))
    if [ $elapsed_time -ge $timeout ]; then
      echo "Timed out waiting for the server."
      exit 1
    fi

    sleep $interval

    # show what the services are doing meanwhile: the last 10 log lines of each service of the compose project
    docker compose logs --tail 10
  done
}


# wait until container $1 is running
waitForContainerRunning()
{
  local SERVICE_CONTAINER=$1
  local interval=10

  local SERVER_STATUS="Down"
  while [ "$SERVER_STATUS" != "true" ]; do
    printf "\n*** Will check if container ${SERVICE_CONTAINER} is running \n"
    SERVER_STATUS=$(docker inspect --format='{{.State.Running}}' $SERVICE_CONTAINER)
    printf "\n Received on .State.Running: $SERVER_STATUS\n"
    sleep $interval
  done
}


# wait until container $1 is healthy
#
# NOTE: not used since for some reason the conatiner shows unhealthy for a while before becoming healthy again
waitForContainerHealthy()
{
  local SERVICE_CONTAINER=$1

  local interval=5
  local SERVER_STATUS="Down"
  while [ "$SERVER_STATUS" != "healthy" ]; do
    printf "\n*** Will check if container $SERVICE_CONTAINER is healthy \n"
    SERVER_STATUS=$(docker inspect --format='{{.State.Health.Status}}' $SERVICE_CONTAINER)
    printf "\n Received on .State.Health.Status: $SERVER_STATUS\n"
    if [ "$SERVER_STATUS" == "unhealthy" ]; then
      printf "${ERROR}*** Container $SERVICE_CONTAINER considered unhealthy. Good bye. ${RESET}\n"
      exit -1
    fi
    printf "Still waiting for container $SERVICE_CONTAINER to come up...\n"
    sleep $interval
  done
  printf "${GREEN}*** Webserver is healthy!${RESET}\n"
}


# if running darwin, open a fresh local chrome browser instance on the newly generated service
openChrome()
{
  if [ `uname` == "Darwin" ]; then 
    printf "\n*** openChrome: Attempting to start a local Chrome browser at ${MW_SITE_SERVER}\n";
    open -na "Google Chrome" --args --new-window ${MW_SITE_SERVER}
  fi
}


# deprecate in library
# take down all services of composer file $1
# NOTE: does not ask the user; callers must call askConfirmation themselves before (see build-run-raw.sh)
#downAllServices()
#{
#  listServices
#  printf "\n$GREEN---Taking down services...$RESET\n"
#  docker compose -f $1 down
#  printf "\n"
#  listServices
#  printf "$GREEN---DONE$RESET\n" ;
#}



listServices()
{
  printf "\n"
  printf "Currently running docker processes are:\n"
  docker ps
  printf "\n\n"
}


listVolumes()
{
  printf "\n"
  printf "Currently existing docker volumes are:\n"
  docker volume ls
  printf "\n\n"
}




showCurrentBranch()
{
  local branch
  branch=$(git branch --show-current)
  printf "${ERROR}Current branch is %s${RESET}\n" "$branch"
}


# fire up in composer file $1 the services $2 $3 ...
upServices()
{
  local compose_file=$1
  shift
  printf "DOING: docker compose -f \"$compose_file\" up -d \"$@\"  \n\n"
  docker compose -f "$compose_file" up -d "$@"
}



# version of the checked out source, as built into the image (see doc/DEVELOPMENT-CI.md):
# v1.2.3 on a version tag, v1.2.3-4-gabc1234 after it, only the commit hash before the first version tag,
# "unknown" outside of a git repository (e.g. a copy of this library on a remote machine)
gitVersion()
{
  git -C "$TOP_DIR" describe --tags --always --match 'v[0-9]*.[0-9]*.[0-9]*' 2>/dev/null || echo "unknown"
}

# filter making the output of docker build readable: squeezes blanks and breaks the RUN commands after each &&
# only changes the lines showing a command or an error, not the output of the commands themselves
# usage: ( set -o pipefail; docker build ... 2>&1 | formatBuildOutput ) || return 1
# pipefail and return are needed to have a failed build stop the calling script
formatBuildOutput()
{
  awk '/^#[0-9]+ (\[|ERROR)|^ > \[|^ERROR/ { gsub(/ +/, " "); gsub(/ && /, " \\&\\&\n        ") } { print; fflush() }'
}



# build the docker image
build()
{
  startTimer
  local version=$(gitVersion)
  local branch=${1:?build: branch name required as first argument}
  # last commit on branch in the upstream repositories; a new commit invalidates the docker cache where these ARGs are declared
  local GIT_COMMIT_DANTE_DELTA="$(git ls-remote https://github.com/clecap/dante-delta.git "refs/heads/${branch}" | cut -f1)"
  local GIT_COMMIT_PARSIFAL="$(git ls-remote https://github.com/clecap/parsifal.git       "refs/heads/${branch}" | cut -f1)"
  printf "\n$GREEN---Building image dante-wiki version $version, branch $branch if necessary...$RESET\n" ;
  ( set -o pipefail
    docker build --progress=plain                  \
        --build-arg DANTE_VERSION="$version"       \
        --build-arg CURRENT_DANTE_BRANCH="$branch" \
        --build-arg GIT_COMMIT_DANTE_DELTA="${GIT_COMMIT_DANTE_DELTA}"     \
        --build-arg GIT_COMMIT_PARSIFAL="${GIT_COMMIT_PARSIFAL}"          \
     -t dante-wiki:latest $TOP_DIR/images/dante-wiki/src 2>&1 | formatBuildOutput
  ) || return 1
  ok "$GREEN---DONE$RESET"
}

# build the docker image from scratch without using cache
buildNoCache()
{
  startTimer
  local version=$(gitVersion)
  local branch=${1:?buildNoCache: branch name required as first argument}
  printf "\n$GREEN---Building image dante-wiki version $version, branch $branch from scratch $RESET\n" ;
  ( set -o pipefail
    docker build --progress=plain \
           --no-cache --build-arg DANTE_VERSION="$version" --build-arg CURRENT_DANTE_BRANCH="$branch" \
           --build-arg GIT_COMMIT_DANTE_DELTA="${GIT_COMMIT_DANTE_DELTA}"     \
           --build-arg GIT_COMMIT_PARSIFAL="${GIT_COMMIT_PARSIFAL}"          \
           -t dante-wiki:latest $TOP_DIR/images/dante-wiki/src 2>&1 | formatBuildOutput
  ) || return 1
  ok "$GREEN---DONE$RESET"
}




cook()
{
 local container_name=$1
  # Use docker ps -aqf to get the container ID based on the name
  local container_id=$(docker ps -aqf "name=^${container_name}$")

  if [ -n "$container_id" ]; then
    printf "Container ID: $container_id"
  else
    printf "${ERROR}*** No container found with name: ${container_name} \n"
  exit -1
  fi

  docker commit $container_id dante-wiki:cooked

  printf "Tagging to cooked\n"
    docker tag dante-wiki:cooked clecap/dante-wiki:cooked
  printf "DONE tagging to cooked"


}




# cookImage dante-wiki-container 
cooked_to_DockerHub()
{
  # TODO
  # Docker Hub credentials
  DOCKER_USERNAME="your_dockerhub_username"
  DOCKER_TOKEN="your_dockerhub_token"

  # Login to Docker Hub using the token
  echo "$DOCKER_TOKEN" | docker login --username "$DOCKER_USERNAME" --password-stdin

####docker login ##### TODO
#  docker push clecap/dante-wiki:cooked 
  docker logout

}

# needs a classic token with   write:packages, read:packages, and delete:packages scopes

# NOT WORKING: contents: read and write   meta-data read only    package: read and write

cooked_to_GitHub()
{

  local USERNAME=clecap
  local GITHUB_TOKEN=$TOKEN_FOR_GITHUB_REGISTRY

  echo $GITHUB_TOKEN | docker login ghcr.io -u $USERNAME --password-stdin

  # put this to dante-wiki or to dante-wiki-contents ??  or production????
  printf "Tagging cooked to github cooked\n"
    docker tag dante-wiki:cooked ghcr.io/clecap/dante-wiki:cooked
  printf "DONE tagging to github cooked\n"

  printf "Pushing to github registry\n"
    docker push ghcr.io/clecap/dante-wiki:cooked
  printf "DONE pushing to github\n"

  docker logout
}


# obtains information of the image $1, prints it and exports it into the shell
getImageInfo()
{
  local IMAGE="$1"
  export IMAGE_ID=$(docker image inspect "${IMAGE}" --format "{{.ID}}")
  export IMAGE_CREATED_AT=$(docker image inspect "${IMAGE}" --format "{{.Created}}")
  export IMAGE_SIZE=$(docker image inspect "${IMAGE}" --format "{{.Size}}")
  export IMAGE_REPO_TAG=$(docker image inspect "${IMAGE}" --format "{{index .RepoTags 0}}")
  export IMAGE_REPOSITORY=$(echo "${IMAGE_REPO_TAG}" | cut -d: -f1)
  export IMAGE_TAG=$(echo "${IMAGE_REPO_TAG}" | cut -d: -f2)
  # RepoDigests is empty for an image which was built locally and never pushed or pulled; IMAGE_DIGEST is then empty
  export IMAGE_DIGEST=$(docker image inspect "${IMAGE}" --format "{{if .RepoDigests}}{{index .RepoDigests 0}}{{end}}")
  export IMAGE_ARCH=$(docker image inspect "${IMAGE}" --format "{{.Architecture}}")
  export IMAGE_OS=$(docker image inspect "${IMAGE}" --format "{{.Os}}")
  export IMAGE_LAYERS=$(docker image inspect "${IMAGE}" --format "{{len .RootFS.Layers}}")
  export IMAGE_LABELS=$(docker image inspect "${IMAGE}" --format "{{json .Config.Labels}}")
  export IMAGE_LAST_TAGGED=$(docker image inspect "${IMAGE}" --format "{{.Metadata.LastTagTime}}")

  printf "\n"
  printf "IMAGE            = $IMAGE\n"
  printf "IMAGE_ID         = $IMAGE_ID\n"
  printf "IMAGE_REPO_TAG   = $IMAGE_REPO_TAG\n"
  printf "IMAGE_REPOSITORY = $IMAGE_REPOSITORY\n"
  printf "IMAGE_TAG        = $IMAGE_TAG\n"
  printf "IMAGE_DIGEST     = $IMAGE_DIGEST\n"
  printf "IMAGE_CREATED_AT = $IMAGE_CREATED_AT\n"
  printf "IMAGE_SIZE       = $IMAGE_SIZE\n"
  printf "IMAGE_ARCH       = $IMAGE_ARCH\n"
  printf "IMAGE_OS         = $IMAGE_OS\n"
  printf "IMAGE_LAYERS     = $IMAGE_LAYERS\n"
  printf "IMAGE_LABELS:\n"
  docker image inspect "${IMAGE}" --format '{{range $k, $v := .Config.Labels}}{{if ne $k "devcontainer.metadata"}}  {{$k}} = {{$v}}
{{end}}{{end}}'
  # this label contains JSON: print it formatted; if jq is missing or the JSON is invalid, print it with blanks squeezed
  local METADATA=$(docker image inspect "${IMAGE}" --format '{{index .Config.Labels "devcontainer.metadata"}}')
  if [ -n "$METADATA" ]; then
    local FORMATTED
    if FORMATTED=$(printf '%s' "$METADATA" | jq . 2>/dev/null); then
      printf "  devcontainer.metadata =\n"
    else
      FORMATTED=$(printf '%s' "$METADATA" | tr -s ' ')
      printf "  devcontainer.metadata (not formatted: invalid JSON or jq not installed) =\n"
    fi
    printf '%s\n\n' "$FORMATTED" | sed 's/^/    /'
  fi
  printf "IMAGE_LAST_TAGGED= $IMAGE_LAST_TAGGED\n"
  printf "\n\n"
}



# check if still needed, probably deprecated
checkOldInstallation() 
{
  if [ -d ${INSTALL_DIR} ]; then
    echo "*** quick-install.sh: Found an old installation directory at ${INSTALL_DIR} "
    echo "    k     Keep configuration and keys, delete remaining installation at ${INSTALL_DIR} [DEFAULT: press return]"
    echo "    d     Delete configuration, delete installation, keep keys "
    echo "    x     Exit shell script "
    read -p " Enter one of  k  d  x    or press return:  " -n 1 -r
    echo    # (optional) move to a new line
    if [[ $REPLY =~ ^[kK]$ || "$REPLY" == "" ]]; then
      echo " *** install.sh: Keeping configuation and deleting old installation at ${INSTALL_DIR} "
      ls -l
      rm -Rf ${INSTALL_DIR}/${GIT_BRANCH}.zip
      rm -Rf ${INSTALL_DIR}/${GIT_BRANCH}.zip.*
      rm -Rf ${INSTALL_DIR}/${GIT_REPO}-${GIT_BRANCH}
    fi
    if [[ $REPLY =~ ^[dD]$ ]]; then
      echo " *** install.sh: Deleting configuration and installation at ${INSTALL_DIR} "
      ls -l
      rm -Rf ${INSTALL_DIR}/${GIT_BRANCH}.zip
      rm -Rf ${INSTALL_DIR}/${GIT_BRANCH}.zip.*
      rm -Rf ${INSTALL_DIR}/${GIT_REPO}-${GIT_BRANCH}
      rm -Rf ${INSTALL_DIR}/generated-conf-file.sh
    fi
    if [[ $REPLY =~ ^[xX]$ ]]; then
      echo " *** install.sh: Exiting script "
      exit
    fi
  else
    echo "*** install.sh: I want to make new installation directory at ${INSTALL_DIR} "
    read -p "Proceed with creating a new installation directory at ${INSTALL_DIR}? [y/N] " -n 1 -r
    echo
    [[ $REPLY =~ ^[Yy]$ ]] || { echo "Aborted."; exit 1; }
    mkdir -p ${INSTALL_DIR}
  fi
}



### todo: check concepts, probably deprecated partially
### check for what we can reuse
doInstallWithWGET()
{
  echo ""
  echo "*** install.sh: I am in directory ${PWD} and want to start downloading ${GIT_BRANCH}.zip ..."
  read -p "Proceed with downloading ${GIT_BRANCH}.zip ? [y/N] " -n 1 -r
  echo
  [[ $REPLY =~ ^[Yy]$ ]] || { echo "Aborted."; exit 1; }
  wget --directory-prefix=${MAIN_DIR} https://github.com/{$GIT_OWNER}/${GIT_REPO}/archive/refs/heads/${GIT_BRANCH}.zip
  unzip -d ${MAIN_DIR} ${MAIN_DIR}/${GIT_BRANCH}.zip
  echo ""
  echo "DONE downloading ${GIT_BRANCH}.zip "

  # ensure presence of a configuration file
  if [ -f ${MAIN_DIR}/generated-conf-file.sh ]; then
    echo "*** quick-install.sh: Found an existing configuration file at ${MAIN_DIR}/generated-conf-file.sh"
    echo "    Shall I recreate a configuration from interactive questions ?"
    echo "    k     Keep configuration [DEFAULT: press return]"
    echo "    r     recreate configuration from interactive questions "
    read -p "Enter one of  k  r    or press return:  " -n 1 -r
    echo    # (optional) move to a new line
    if [[ $REPLY =~ ^[Kk]$ || "$REPLY" == "" ]]; then
      echo "*** install.sh: Reusing existing configuration file ${MAIN_DIR}/generated-conf-file.sh"
    fi
    if [[ $REPLY =~ ^[Rr]$ ]]; then
      echo "*** install: Recreating a new configuration file at ${MAIN_DIR}/generated-conf-file.sh"
      source ${MAIN_DIR}/${GIT_REPO}-${GIT_BRANCH}/bin/make-conf.sh
    fi
  else
    # did not find a configuration file: generate one
    echo "*** install.sh: Did not find a configuration file at ${MAIN_DIR}/generated-conf-file.sh and is creating one"
    source ${MAIN_DIR}/${GIT_REPO}-${GIT_BRANCH}/bin/make-conf.sh
  fi

  printf "*** install.sh: Generating throw-away secrets for the new installation..."
  mkdir ${MAIN_DIR}/${GIT_REPO}-${GIT_BRANCH}/private
  openssl rand -base64 16 > ${MAIN_DIR}/${GIT_REPO}-${GIT_BRANCH}/private/mysql-root-password.txt
  openssl rand -base64 16 > ${MAIN_DIR}/${GIT_REPO}-${GIT_BRANCH}/private/mysql-backup-password.txt
  chmod 700 ${MAIN_DIR}/${GIT_REPO}-${GIT_BRANCH}/private
  chmod 700 ${MAIN_DIR}/${GIT_REPO}-${GIT_BRANCH}/private/mysql-root-password.txt
  chmod 700 ${MAIN_DIR}/${GIT_REPO}-${GIT_BRANCH}/private/mysql-backup-password.txt
  printf "DONE\n\n"

  printf "*** install.sh: Preparing local directory for certificates..."
  mkdir -p ${MAIN_DIR}/KEYS-AND-CERTIFICATES
  chmod 700 ${MAIN_DIR}/KEYS-AND-CERTIFICATES
  printf "DONE\n\n"

  #### THIS NOT YEt !!!!!
  # now kick-off installation routine
  # printf "*** install.sh: Now starting installation routine install-dante.sh..."
  # source ${MAIN_DIR}/${GIT_REPO}-${GIT_BRANCH}/install-dante.sh
}