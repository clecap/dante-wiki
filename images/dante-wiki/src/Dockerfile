##
## Dante Wiki Dockerfile
##
#
#  We work in two stages.
#  Stage 1: Build a system containing the required flavor of TeX. It should not be changed often due to runtime.
#  Stage 2: Copy in TeX system from stage 1
#
#  NOTE 1:  Building TeX and copying it in can be cached better. It is more robust and minimal
#           then the alternative of building and deleting the build chain.
#  NOTE 2:  We attempto to install TeX not through the network installer but through the ISO image.
#           ISO image requires only one large file transfer instead of thousands of downloads (slow).
#           ISO image is more robust (only one network call may fail instead of many over a long period of time).
#           ISO image can be pulled fast, especially when building at dockerhub.

#  NOTE: ARGs do NOT carry over automagically to later stages but may be defined in global scope and then taken in 
#  NOTE: ARGs cannot be combined to reduce the number of layers
#
#  TL_YEAR: TeX Live year (used in paths and ISO name)
#  TEXLIVE_FPR: Expected fingerprint of the GPG public signing key
#                Key will be downloaded and checked against this fingerprint
#                So this amounts to some form of key pinning as well

##
## PART TO CONFIGURE
##

# Versions of TeXLive
ARG TL_YEAR=2026
ARG TEXLIVE_FPR=C78B82D8C79512F79CC0D7C80D5E5D9106BAB6BC

# Versions of Mediawiki:  MAJOR.MINOR.PATCH
ARG MEDIAWIKI_MAJOR=1
ARG MEDIAWIKI_MINOR=43
ARG MEDIAWIKI_PATCH=11

# Versions for picking up the typical extension version from its github distribution
ARG MEDIAWIKI_EXTENSION_TAG=REL1_43

# The mediawiki languages we keep in the docker image of mediawiki
ARG MEDIAWIKI_KEEP_LANGUAGES="en en-gb de de-at de-ch de-formal"


##
## Internal variables
##
ARG RED_BOLD='\033[1;31m' 
ARG GREEN_BOLD='\033[1;32m'
ARG RESET='\033[0m'


# ==========================
#  Stage 1: TeX Live builder
# ==========================
FROM debian:stable-20261123-slim@sha256:a64d9dbf633e2a2503afac76be521dc25d9b5765150b30d31a3914d4ae969cab AS texlive-ready

##
## Take in parameters defined in global scope
##
ARG TL_YEAR
ARG TEXLIVE_FPR
ARG RED_BOLD
ARG GREEN_BOLD
ARG RESET

# We should derive subsequent argument values from here in ARG, since ENV values can be used only
# after the entire ENV command has been executed.
ARG  TL_FILE_NAME="texlive${TL_YEAR}.iso" 
# Fixed mirror instead of mirror.ctan.org: the redirector picks a random mirror per request, which sometimes
# has a broken TLS certificate, and ISO, .sha512 and .sha512.asc could come from mirrors at different states.
# Safe, since the ISO is verified against the GPG-signed sha512 hash below.
ARG  TL_ISO_URL="https://ftp.rrze.uni-erlangen.de/ctan/systems/texlive/Images/${TL_FILE_NAME}"

ENV  DEBIAN_FRONTEND=noninteractive   

# NOTE: set -eux; makes build more reliable
#           -e    exit on error, prevent silent failures
#           -u    treat unset variables as error; catches typos and missing variables
#           -x    print each command into the log before executing it
# NOTE: Each run starts a fresh shell, so need this at the beginning of every RUN

##
## ENV Section
##
#   Use only one ENV command, as this reduces the number of layers
ENV \
  # URL of the TeX Live signing key (ISO + hash URLs: see TL_ISO_URL above)
  # URL of the GPG key (silence hadolint, since this is a public key)
  # hadolint ignore=SC2154
  GPG_PUBKEY_URL="https://www.tug.org/texlive/files/texlive.asc" \
  TEXLIVE_PUBKEY_ID="TeX Live Distribution <tex-live@tug.org>" 

##
## ARGs provided by the build system
##
# These are automatically set by buildx for each platform
ARG TARGETOS
ARG TARGETARCH
ARG TARGETVARIANT
ARG TARGETPLATFORM

# pin shell to a bash and sensure that we do a pipefail
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Install required tools and do some small minimal cleanup
# - downloading (curl)
# - signature verification (gnupg, ca-certificates)
# - installer runtime (perl, xz-utils for compressed archives)
# - extracting ISO (libarchive-tools -> bsdtar)
 
RUN                                                                               \ 
  set -eux                                                                     && \
  apt-get update                                                               && \
  apt-get install -y --no-install-recommends ca-certificates=20250419+deb13u1  && \
  apt-get install -y --no-install-recommends curl=8.14.1-2+deb13u7             && \
  apt-get install -y --no-install-recommends gnupg=2.4.7-21+deb13u1            && \
  apt-get install -y --no-install-recommends perl=5.40.1-6+deb13u1             && \
  apt-get install -y --no-install-recommends xz-utils=5.8.1-1+deb13u2          && \
  apt-get install -y --no-install-recommends libarchive-tools=3.7.4-4+deb13u1  && \
  rm -rf /var/lib/apt/lists/*                                                  && \
                                                                                  \ 
  printf '%b%s%b\n' "${GREEN_BOLD}" "*** Downloading TeXlive GPG key from ${GPG_PUBKEY_URL}" "${RESET}"     && \
  curl -fsSL --retry 5 --retry-delay 10 --retry-all-errors "${GPG_PUBKEY_URL}" -o /tmp/key.asc    && \
  printf '%b%s%b\n' "${GREEN_BOLD}" "DONE: Downloading TeXlive GPG key  from ${GPG_PUBKEY_URL}" "${RESET}"  && \
                                                                                  \
  printf '%b%s%b\n' "${GREEN_BOLD}" "*** Importing GPG key" "${RESET}"                                      && \
  gpg --batch --import /tmp/key.asc                                                               && \
  printf '%b%s%b\n' "${GREEN_BOLD}" "DONE: Importing the GPG key into the keyring" "${RESET}"               && \
                                                                                                     \
  printf '%b%s%b\n' "${GREEN_BOLD}" "*** Listing all keyring keys " "${RESET}"                              && \
  gpg --list-keys --fingerprint                                                                   && \
  echo "*** Listing the key we need"                                                              && \
  gpg --list-keys "${TEXLIVE_PUBKEY_ID}"                                                          && \
                                                                                  \
  echo "*** Obtaining the current fingerprint "                                && \
  ACTUAL_FPR="$(gpg --batch --with-colons --fingerprint "${TEXLIVE_PUBKEY_ID}" | awk -F: '/^fpr:/ {print $10; exit}')"  && \
  echo "DONE: Obtained current fingerprint:   $ACTUAL_FPR"                     && \
                                                                                  \
  echo "*** Comparing with expected fingerprint: $TEXLIVE_FPR"                 && \
  if [ "${TEXLIVE_FPR}" != "${ACTUAL_FPR}" ]; then   \
    echo "ERROR: Fingerprint of proposed texlive key (${ACTUAL_FPR}) does not match expected fingerprint (${TEXLIVE_FPR})" >&2 ; \
    exit 1 ;   \
  fi  &&       \
  echo "DONE: Fingerprint matches expected value."

# The TeX Live ISO (about 6 GB) is kept in a BuildKit cache mount: a directory of the local builder which survives
# from build to build (also --no-cache builds) and is shared by all platforms, but never ends up in the image.
# The ISO is downloaded only if the cached file does not match the GPG-signed sha512 hash, i.e. if it is missing,
# damaged, from another TeX Live year or reissued upstream.
#
#   sharing=locked: parallel builds (amd64 + arm64) wait for each other, so the ISO is downloaded only once
#
#   Clear the cache with: docker builder prune --filter type=exec.cachemount
#
RUN --mount=type=cache,id=texlive-iso,target=/cache,sharing=locked                        \
  set -eux                                                                              && \
  # Dynamically obtain information on the architecture for which we re building
  #   Keep this in one RUN to have access to the dynamically created environment variables
  #   Another RUN opens up another shell  
  printf '%b%s%b\n' "${GREEN_BOLD}" "*** Building for TARGETOS=${TARGETOS} TARGETARCH=${TARGETARCH} TARGETVARIANT=${TARGETVARIANT} TARGETPLATFORM=${TARGETPLATFORM}" "${RESET}" && \
  \
  if [ "$TARGETOS" != "linux" ]; then                                  \
    echo "ERROR: This dockerfile only supports TARGETOS=linux"; \
    exit 1;                                                     \
  fi;                                                           \
                                                                \
  case "${TARGETARCH}/${TARGETVARIANT}" in                      \
    amd64/* | amd64/"" )  TL_PLATFORM='x86_64-linux'  ;;        \
    386/* | 386/"" )      TL_PLATFORM='i386-linux'    ;;        \
    arm64/* | arm64/"" )  TL_PLATFORM='aarch64-linux' ;;                                                    \
    arm/v7 )              TL_PLATFORM='armhf-linux'   ;;                                                    \
    arm/v6 ) echo "No supported TeX Live binaries for linux/arm/v6 (armel)"; exit 1 ;;                      \
    * )      echo "No matching TeX Live platform for ${TARGETOS}/${TARGETARCH}/${TARGETVARIANT}"; exit 1 ;; \
  esac;                                         \
  echo  "*** Using TL_PLATFORM=${TL_PLATFORM}"       && \
  echo  "*** Found TL_FILE_NAME=${TL_FILE_NAME}"     && \
  echo  "*** Found TL_YEAR=${TL_YEAR}"               && \
  echo  "*** Found TL_ISO_URL=${TL_ISO_URL}"         && \
  # work in the cache directory; sha512sum -c expects the ISO in the current directory
  cd /cache                                                                                                   && \
  echo "*** Downloading hash value for TeX Live ISO from ${TL_ISO_URL}.sha512"                                && \
  curl -fL --retry 5 --retry-delay 10 --retry-all-errors "${TL_ISO_URL}.sha512" -o "${TL_FILE_NAME}.sha512"   && \
  echo "DONE: Downloaded TeX Live ISO hash ${TL_ISO_URL}.sha512"                                              && \
                                                                                                                 \
  echo "*** File contents of /cache/${TL_FILE_NAME}.sha512 is as follows: "                                           && \
  cat "${TL_FILE_NAME}.sha512"                                                                                        && \
                                                                                                                         \
  echo "*** Downloading signature on hash of TeX Live ISO from ${TL_ISO_URL}.sha512.asc"                               && \
  curl -fL --retry 5 --retry-delay 10 --retry-all-errors "${TL_ISO_URL}.sha512.asc" -o "${TL_FILE_NAME}.sha512.asc"   && \
  echo "DONE: Downloaded signature on hash of TeX Live ISO ${TL_ISO_URL}.sha512.asc"                                  && \
                                                                                                                         \
  echo "*** Verifying signature on the hash value "                                                                   && \
  gpg --verify "${TL_FILE_NAME}.sha512.asc" "${TL_FILE_NAME}.sha512"                                                  && \
  echo "DONE: Verified signature on hash value"                                                                       && \
                                                                                                                         \
  echo "*** Checking for a cached ISO matching the hash value "                                                       && \
  EXPECTED_HASH="$(awk '{print $1; exit}' "${TL_FILE_NAME}.sha512")"                                                  && \
  if [ ! -f "${TL_FILE_NAME}" ]; then                                                      \
    printf '%b%s%b\n' "${RED_BOLD}" "*** No cached ISO file found at /cache/${TL_FILE_NAME} found, downloading TeX Live ${TL_ISO_URL}" "${RESET}"; \
    NEED_DOWNLOAD=yes;                                                                     \
  else                                                                                     \
    echo "*** Found cached ISO file at /cache/${TL_FILE_NAME}";                            \
    echo "*** Computing hash value of cached ISO /cache/${TL_FILE_NAME}";                  \
    FOUND_HASH="$(sha512sum "${TL_FILE_NAME}" | awk '{print $1}')";                        \
    echo "    Expected hash: ${EXPECTED_HASH}";                                            \
    echo "    Found hash:    ${FOUND_HASH}";                                               \
    if [ "${FOUND_HASH}" = "${EXPECTED_HASH}" ]; then                                      \
      echo "DONE: Hash values match, using cached ISO /cache/${TL_FILE_NAME}";             \
      NEED_DOWNLOAD=no;                                                                    \
    else                                                                                   \
      printf '%b%s%b\n' "${RED_BOLD}" "*** Cached ISO /cache/${TL_FILE_NAME} has a different hash value, downloading TeX Live ${TL_ISO_URL}" "${RESET}"; \
      NEED_DOWNLOAD=yes;                                                                   \
    fi;                                                                                    \
  fi;                                                                                      \
  if [ "${NEED_DOWNLOAD}" = yes ]; then                                                    \
    # download to a temporary name, so an interrupted download never looks like a complete ISO
    curl -fL --retry 5 --retry-delay 10 --retry-all-errors "${TL_ISO_URL}" -o "${TL_FILE_NAME}.part"; \
    mv "${TL_FILE_NAME}.part" "${TL_FILE_NAME}";                                           \
    echo "*** Verifying hash value of the downloaded ISO";                                 \
    sha512sum -c "${TL_FILE_NAME}.sha512";                                                 \
    echo "DONE: Downloaded and verified TeX Live ISO";                                     \
  fi                                                                                    && \
  # remove files of other TeX Live years, which would otherwise pile up in the cache
  find /cache -maxdepth 1 -type f ! -name "${TL_FILE_NAME}*" -print -delete             && \
  ls -l /cache                                                                          && \
                                                                                           \
  echo "*** Extracting from ISO "                                                       && \
  mkdir -p /tmp/install-tl                                                              && \
  bsdtar -xf "/cache/${TL_FILE_NAME}" -C /tmp/install-tl                                && \
  echo "DONE: Extracted from ISO"                                                       && \
                                                                                           \
  echo "*** Creating TeX Live install profile"                                          && \
  echo "selected_scheme scheme-full" > /tmp/install-tl/install.profile                  && \
  # Reduce disk usage: do NOT install docs or source trees
  echo "tlpdbopt_install_docfiles 0" >> /tmp/install-tl/install.profile                 && \
  echo "tlpdbopt_install_srcfiles 0" >> /tmp/install-tl/install.profile                 && \
  # Disable automatic backups (common practice in container images)
  echo "tlpdbopt_autobackup 0" >> /tmp/install-tl/install.profile                       && \
  # Put TeX Live into a standard prefix that matches TL_YEAR
  echo "TEXDIR /usr/local/texlive/${TL_YEAR}" >> /tmp/install-tl/install.profile        && \
  # Request system-wide symlinks under /usr/bin (as in your snippet).
  # These will be re-created in the final stage via 'tlmgr path add'.
  echo "tlpdbopt_sys_bin /usr/bin" >> /tmp/install-tl/install.profile                   && \
  echo "DONE: Creating install profile "                                                && \
                                                                                           \
  echo "*** Installing TeX Live (non-interactive, profile-driven)"                      && \
  /tmp/install-tl/install-tl -profile /tmp/install-tl/install.profile                   && \
  ls -l /usr                                                                            && \
  ls -l /usr/local                                                                      && \
  ls -l /usr/local/texlive                                                              && \
  echo "DONE: Installing TeX Live "                                                     && \
  # tlcockpit is a GUI for tlmgr (Java, needs a display): useless in a container. The profile can only
  # exclude whole collections, and its collection-binextra is needed, so remove the single package here.
  # --force: collection-binextra depends on tlcockpit, tlmgr would otherwise refuse
  # We also remove it due to CVE-2020-9546 in maven / com.fasterxml.jackson.core/jackson-databind / 2.9.4
  # which is pulled in as dependency in tlcockpit
  /usr/local/texlive/${TL_YEAR}/bin/${TL_PLATFORM}/tlmgr remove --force tlcockpit       && \
  echo "*** Writing file to transport important parameters to next level "              && \
  printf "export TL_YEAR=\"%s\"\n"       "$TL_YEAR"          >> /usr/local/texlive/texlive-environment.sh  && \
  printf "export TL_PLATFORM=\"%s\"\n"   "$TL_PLATFORM"      >> /usr/local/texlive/texlive-environment.sh  && \    
  printf "export PATH=\"/usr/local/texlive/%s/bin/%s:%s\""   "${TL_YEAR}"  "${TL_PLATFORM}" "${PATH}"    >> /usr/local/texlive/texlive-environment.sh  && \
  echo "*** Cleaning up some files"                                                     && \
  rm -rf /tmp/install-tl                                                                && \
  echo "DONE: Cleaning up some files"



# =============================
#  Stage 2: Final runtime image
# =============================
FROM debian:stable-20261123-slim@sha256:a64d9dbf633e2a2503afac76be521dc25d9b5765150b30d31a3914d4ae969cab AS dante

# Copy only the installed TeX Live tree from the builder stage
COPY --from=texlive-ready /usr/local/texlive /usr/local/texlive

# for lean minted we need xelatex and xelatex needs additional unicode based fonts
# these fonts are installed as system fonts outside of texlive, hence we need to install them as separate layer
# if we ever build a separate tex image, this should be included there as well
RUN \
  apt-get update                                                       && \
  apt-get install -y --no-install-recommends fontconfig                && \
  apt-get install -y --no-install-recommends fonts-freefont-otf        && \
  apt-get install -y --no-install-recommends fonts-liberation          && \
 fc-cache -f                                                           && \
 rm -rf /var/lib/apt/lists/*

##
## Take in parameters defined in global scope
##
ARG TL_YEAR
ARG MEDIAWIKI_MAJOR
ARG MEDIAWIKI_MINOR
ARG MEDIAWIKI_PATCH
ARG MEDIAWIKI_EXTENSION_TAG
ARG MEDIAWIKI_KEEP_LANGUAGES
ARG RED_BOLD
ARG GREEN_BOLD
ARG RESET

ARG MEDIAWIKI_TARBALL=mediawiki-$MEDIAWIKI_MAJOR.$MEDIAWIKI_MINOR.$MEDIAWIKI_PATCH.tar.gz

ARG MEDIAWIKI_URL=https://releases.wikimedia.org/mediawiki/$MEDIAWIKI_MAJOR.$MEDIAWIKI_MINOR/$MEDIAWIKI_TARBALL

# TODO: change from /wiki-dir to only wiki-dir  with consequences all the line down
ARG TARGET=/wiki-dir

ARG TOP_PATH=/var/www/html${TARGET}

##
## ARGs provided by the build system
##
# These are automatically set by buildx for each platform
# We here pick them up to 
#   (1) set proper LABELs in the docker image
#   (2) set proper paths (TODO: MAYBE NOT NEEDED in PHP)
ARG TARGETOS
ARG TARGETARCH
ARG TARGETVARIANT
ARG TARGETPLATFORM

ENV DEBIAN_FRONTEND=noninteractive

RUN \
  set -eux                                                                             && \ 
  apt-get update                                                                       && \
  apt-get install -y --no-install-recommends perl=5.40.1-6+deb13u1                     && \
  apt-get install -y --no-install-recommends ca-certificates=20250419+deb13u1          && \
  apt-get install -y --no-install-recommends curl=8.14.1-2+deb13u7                     && \
                                                                                          \
  # recreate required environment
  echo "*** Checking environment file "                                                && \
  ls -l /usr/local     && \
  chmod 755 /usr/local/texlive/texlive-environment.sh                                  && \
  # Dynamically obtain information on the architecture for which we re building.sh
  . /usr/local/texlive/texlive-environment.sh                                          && \
  # Recreate system-wide symlinks into /usr/bin in THIS final image.
  # This respects 'tlpdbopt_sys_bin /usr/bin' stored in the TL database.
  echo "*** Creating TeX Live symlinks under /usr/bin via tlmgr path add"              && \
  tlmgr path add                                                                       && \
  rm -rf /var/lib/apt/lists/* 
##
## LABEL 
##
#  NOTE: Only use ONE LABEL command, as this keep sthe number of layers down
# 
LABEL maintainer="Clemens H. Cap"                                                      \
  copyright="(C) 2022-2026 Clemens H. Cap"                                             \
  description="Dockerfile for Dantewiki"                                               \
  dockerhub-url="https://hub.docker.com/repository/docker/clecap/dante-wiki/general"   \
  git-url="https://github.com/clecap/dante-wiki"                                       \
  vcs-url="https://github.com/clecap/dante-wiki"                                       \
  license="AGPL 3"                                                                     \
  targetos="${TARGETOS}"                                                               \
  targetarch="${TARGETARCH}"                                                           \
  targetvariant="${TARGETVARIANT}"                                                     \  
  targetplatform="${TARGETPLATFORM}"                                                   \
  # define metadata on vs code - here: include all those extensions the remote container should install automagically upon an attachment
  devcontainer.metadata='[{                                    \    
    "customizations": {                                        \
       "vscode": {                                             \ 
          "extensions": [                                      \
           "anthropic.claude-code",                            \
           "bmewburn.vscode-intelephense-client",              \
           "dbaeumer.vscode-eslint",                           \
           "gruntfuggly.todo-tree",                            \
           "shd101wyy.markdown-preview-enhanced",              \
           "zainchen.json"                                     \
          ],                                                   \
          "settings": {                                        \
           "todo-tree.ripgrep.ripgrep": "/usr/bin/rg"          \
          }                                                    \
        }                                                      \
    }                                                          \
  }]'       


##
## ENV section
##
#
#
ENV LANG=C.UTF-8      \
    LC_ALL=C.UTF-8    \
    # ConTeXt cache can be created on runtime and does not need to increase image size  
    TEXLIVE_INSTALL_NO_CONTEXT_CACHE=1 \ 
    # As we will not install regular documentation why would we want to install perl docs…
    NOPERLDOC=1 \ 
    # 
    # the following environment variables are needed for TeX operations, for PARSIFAL and DANTEWIKI
    # 
    # main TeX directory
    TEXDIR=/usr/local/texlive/$TL_YEAR  \
    # director for site-wide local files
    TEXMFLOCAL=/usr/local/texlive/texmf-local  \
    # directory for variable and automatically generated data
    TEXMFSYSVAR=/usr/local/texlive/$TL_YEAR/texmf-var  \
    # directory for local configuration
    TEXMFSYSCONFIG=/usr/local/texlive/$TL_YEAR/texmf-config \
    # personal directory for variable and automatically generated data
    TEXMFVAR=/var/www/.texlive$TL_YEAR/texmf-var         \           
    # personal directory for local config
    TEXMFCONFIG=/var/www/.texlive$TL_YEAR/texmf-config   \
    # directory for user specific files
    TEXMFHOME=/var/www/texmf       \
    # TEXINPUTS might be amended outside of the container as part of Parsifal etc.
    TEXINPUTS=/var/www/texinputs   

WORKDIR /tmp

# independently of what we find as shell setting in the base, we enforce /bin/bash
# this is necessary for some of the commands we use
SHELL ["/bin/bash", "-o", "pipefail", "-c"]


# Stuff we may clean at the end of each layer
ARG CLEAN_DOCKER_LAYER="          \
      /usr/share/doc              \
      /usr/share/man              \
      /usr/share/locale/*         \
      /usr/share/info             \
      /var/cache/debconf/*-old    \
      /var/lib/apt/lists/*        \
      /var/lib/dpkg/*-old         \
      /var/cache/apt/*            \
      /var/cache/man/*            \
      /tmp/* "


## Install necessary packages
#   git                       get proper hashes in Special:Version and in other places
#   imagemagick               THUMBNAIL support in mediawiki
#   default-mysql-client      make dumps and restores via webserver interaction and via mediawiki special pages
#   msmtp                     write simple mails to inform about backup job completion and more
#   php-curl:                 must include this for the composer to run faster

# hadolint ignore=DL4005
RUN \
    set -eux                                                                                                               && \
    apt-get update                                                                                                         && \
    echo "*** *** *** Ensure docker desktop tab opens with a bash allowing command line editing  "                         && \
    rm /bin/sh                                                                                                             && \
    ln -sf /bin/bash /bin/sh                                                                                               && \
    echo "*** *** *** Generate target directories for the COPY operation below "                                           && \
    apt-get install -y   --no-install-recommends adduser                                                                   && \
    useradd -m dante                                                                                                       && \
    chown -R dante:dante /home/dante                                                                                       && \
    echo "*** *** *** Installations "                                                                                      && \
    apt-get update                                                                                                         && \
    apt-get install -y   --no-install-recommends  apache2                                                                  && \
    apt-get install -y   --no-install-recommends  apache2-utils                                                            && \
    apt-get install -y   --no-install-recommends  openssl                                                                  && \
    apt-get install -y   --no-install-recommends  php                                                                      && \
    apt-get install -y   --no-install-recommends  php-common                                                               && \
    apt-get install -y   --no-install-recommends  php-mysqli                                                               && \
    apt-get install -y   --no-install-recommends  php-intl                                                                 && \
    apt-get install -y   --no-install-recommends  php-apcu                                                                 && \
    apt-get install -y   --no-install-recommends  php-mbstring                                                             && \ 
    apt-get install -y   --no-install-recommends  php-gd                                                                   && \
    apt-get install -y   --no-install-recommends  php-json                                                                 && \
    apt-get install -y   --no-install-recommends  php-xml                                                                  && \
    apt-get install -y   --no-install-recommends  php-bcmath                                                               && \
    apt-get install -y   --no-install-recommends  php-tokenizer                                                            && \
    apt-get install -y   --no-install-recommends  php-igbinary                                                             && \
    apt-get install -y   --no-install-recommends  php-opcache                                                              && \                
    apt-get install -y   --no-install-recommends  php-pear php-curl                                                        && \
    apt-get install -y   --no-install-recommends  php-fpm                                                                  && \
    # PHP2Shell (CVE-2026-109618, CVE-2026-109619) is fixed in PHP 8.4.27 (Debian 8.4.27-1~deb13u1).
    # Fail the build if an older, vulnerable PHP got installed (e.g. from a stale build cache).
    { php -r 'exit(version_compare(PHP_VERSION, "8.4.27", ">=") ? 0 : 1);'                                                   \
      || { echo "*** ERROR: PHP $(php -r 'echo PHP_VERSION;') is vulnerable to PHP2Shell, need >= 8.4.27"; exit 1; }; }   && \
    apt-get install -y   --no-install-recommends  default-mysql-client                                                     && \
    apt-get install -y   --no-install-recommends  curl                                                                     && \
    apt-get install -y   --no-install-recommends  unzip                                                                    && \
    apt-get install -y   --no-install-recommends  git                                                                      && \
    apt-get install -y   --no-install-recommends  diffutils                                                                && \
    apt-get install -y   --no-install-recommends  logrotate                                                                && \
    #   vim:        it is very convenient to have a vi editor in place for development inside of the container
    apt-get install -y   --no-install-recommends vim                                                                       && \
    #   ripgrep:    provides /usr/bin/rg for the vscode extension todo-tree, see its setting in LABEL devcontainer.metadata
    apt-get install -y   --no-install-recommends ripgrep                                                                   && \
    #   configure git: prevent hints about the default branch master
    git config --global init.defaultBranch master                                                                          && \
    #
    #
    apt-get install -y   --no-install-recommends   imagemagick                                                             && \
    apt-get install -y   --no-install-recommends   netpbm                                                                  && \
    apt-get install -y   --no-install-recommends   djvulibre-bin                                                           && \
    apt-get install -y   --no-install-recommends   librsvg2-bin                                                            && \
    apt-get install -y   --no-install-recommends   xpdf                                                                    && \
    apt-get install -y   --no-install-recommends   gnuplot-nox                                                             && \
                                                                                                                              \
    # graphviz, mscgen, plantum required for: https://www.mediawiki.org/wiki/Extension:Diagrams
    apt-get install -y   --no-install-recommends   graphviz                                                                && \
    apt-get install -y   --no-install-recommends   mscgen                                                                  && \
    # PlantUML: NOT the Debian package "plantuml" (trixie ships the outdated 1.2020.2 from 2020).
    #   Instead: official jar from https://github.com/plantuml/plantuml/releases, pinned by version and sha256.
    #   To update: change version and sha256 (the sha256 is shown as "digest" of plantuml-<version>.jar on the release page).
    #   The Debian package used to pull in Java; we now install the JRE explicitly (graphviz is installed above).
    #   The wrapper /usr/local/bin/plantuml keeps the "plantuml" command available for the Diagrams extension.
    apt-get install -y   --no-install-recommends   default-jre-headless                                                    && \
    mkdir -p /opt/plantuml                                                                                                 && \
    curl -fsSL --retry 5 --retry-delay 10 --retry-all-errors -o /opt/plantuml/plantuml.jar \
      https://github.com/plantuml/plantuml/releases/download/v1.2026.10/plantuml-1.2026.10.jar                             && \
    echo "e9bc9e6b2eb715e8c0c929f3dcb5fc1923be13f37599b09c293c66d354e88686  /opt/plantuml/plantuml.jar" | sha256sum -c -  && \
    printf '#!/bin/sh\nexec java -Djava.awt.headless=true -jar /opt/plantuml/plantuml.jar "$@"\n' > /usr/local/bin/plantuml  && \
    chmod 755 /usr/local/bin/plantuml                                                                                      && \
    apt-get install -y   --no-install-recommends   msmtp                                                                   && \
    echo "*** *** *** Installing composer "                                                                                && \
    # Composer >= 2.9 blocks packages with security advisories; see the audit.ignore exception before "composer update" below
    curl -fsS --retry 5 --retry-delay 10 --retry-all-errors https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer --version=2.11.2  && \
    echo "*** *** *** Installing ds (needed for Parsifal cleanup code), which needs pecl, which needs php-dev and make "                                      && \
    apt-get install -y --no-install-recommends  php-dev  make                                                              && \
    pecl channel-update pecl.php.net                                                                                       && \
    pecl install ds                                                                                                        && \
    apt-get purge -y  php-dev  make                                                                                        && \
    echo "*** *** *** Install python and pip for supporting TeX (minted) and Parsifal "                                    && \
    apt-get install -y --no-install-recommends  python3                                                                    && \
    apt-get install -y --no-install-recommends  python3-pip                                                                && \    
    ln -sf python3 /usr/bin/python                                                                                         && \
    apt-get install -y --no-install-recommends  python3-setuptools                                                         && \
    echo "*** *** *** ldap utilities, required for apache ldap access "                                                    && \
    apt-get install -y --no-install-recommends  ldap-utils                                                                 && \
    echo "*** *** *** Configuring apache modules and environment "                                                         
 
RUN \
    #   select intended operating mode for Apache 
    # the php modules of apache depend on mpm_prefork and must be disabled first 
    # since we do not know which exact php module variant is installed with this apache, remove it a bit more broadly
    # since a2dismod does not allow shell expansion, do it as follows:
    # 1. Find enabled PHP module files (*.load)
    ls -l /etc/apache2/mods-enabled  && \
    mods_files=$(find /etc/apache2/mods-enabled -maxdepth 1 -name 'php*.load' -printf '%f\n')  && \
    echo "Found module files: $mods_files"       && \
    # 2. Strip the .load ending to get actual module names
    mods="${mods_files//.load/}"  && \
    echo "Module names to disable: $mods"   && \
    # 3. Disable them (only if something was found)
    [ -n "$mods" ] && echo "$mods" | xargs a2dismod  && \
    a2dismod mpm_prefork                                                                                                   && \
    a2enmod proxy                                                                                                          && \ 
    a2enmod proxy_fcgi                                                                                                     && \
    a2enmod setenvif                                                                                                       && \
    a2enmod mpm_event                                                                                                      && \
# remove default apache sites
    a2dissite 000-default.conf                                                                                             && \
    a2dissite default-ssl.conf                                                                                             && \
# remove some apache modules
    a2dismod userdir                                                                                                       && \
# configure apache for security
    a2enmod ssl                                                                                                            && \
    a2enmod auth_basic                                                                                                     && \
    a2enmod auth_digest                                                                                                    && \
# configure apache for speed
    a2enmod cache                                                                                                          && \
    a2enmod cache_disk                                                                                                     && \
    a2enmod headers                                                                                                        && \
    a2enmod expires                                                                                                        && \
    a2enmod deflate                                                                                                        && \
    a2enmod http2                                                                                                          && \
# configure apache for 
    a2enmod rewrite                                                                                                        && \
    a2enmod alias                                                                                                          && \
    a2enmod include                                                                                                        && \
    a2enmod authnz_ldap                                                                                                    && \
# remove unwanted apache configuration files
    a2disconf charset.conf                                                                                                 && \
    a2disconf localized-error-pages.conf                                                                                   && \
    a2disconf security.conf                                                                                                && \
    a2disconf serve-cgi-bin.conf                                                                                           && \
                                                                                                                              \
#   ssh client and rsync needed for doing backups           
    apt-get install -y --no-install-recommends openssh-client                                                              && \
    apt-get install -y --no-install-recommends rsync                                                                       && \
## Install pymupdf
#
#    1) Installations with pip should use a virtual python environment or a --break-system-package (which is not recommended)
#    2) For some reason the active shell has no source command and we need to switch to bash
#    3) This also is an issue when the install triggers for python3.11-venv are activated
    echo "*** installing python stuff in virtual environment "                                                             && \
    apt-get install -y --no-install-recommends python3-venv                                                                && \
    python3 -m venv /opt/myenv                                                                                             && \
    source /opt/myenv/bin/activate                                                                                         && \
##
## Install pymupdf and aws command line (backups), pinned by version and sha256 hash
##   - inline requirements via bash process substitution, so no separate requirements.txt is needed
##   - --require-hashes: every installed package must be listed with a matching hash
##   - hashes cover only the wheels for Python 3.13 (Debian stable) on linux amd64 and arm64
##
## pymupdf: installed with --no-deps on purpose. Since 2.x pymupdf requires onnxruntime, numpy, networkx,
##   pymupdf-layout, pymupdf4llm, ... (~170 MB) for AI layout analysis / LLM markdown export, which we do
##   not use. The plain PDF functions (open, text extraction, rendering) work without them.
##   Note: "pip check" will therefore report missing dependencies for pymupdf; this is expected.
##
    /opt/myenv/bin/pip3 install --no-cache-dir --require-hashes --only-binary :all: --no-deps -r <(printf "%s\n" \
      'pymupdf==2.1 --hash=sha256:5a1a1fee36d5598013614e06eef25aaa68819d828f5401170dbcaf6f2714d1dd --hash=sha256:a9efa2e9e5f469d3b5749199329739cfef1ff1d1846538ced4885c544eecbcd9' \
    )                                                                                                                      && \
##
## awscli with all its dependencies
##   regenerate: pip-compile --generate-hashes on "awscli" inside the base image,
##   then keep the hashes of the cp313/abi3/none-any manylinux x86_64+aarch64 wheels
##
    /opt/myenv/bin/pip3 install --no-cache-dir --require-hashes --only-binary :all: -r <(printf "%s\n" \
      'awscli==1.46.3 --hash=sha256:94c561c1b1b2cf0978ec8d87d956c26c807555438593eec29ea90602b9518cfb' \
      'colorama==0.4.6 --hash=sha256:4f1d9991f5acc0ca119f9d443620b77f9d6b33703e51011c16baf57afb285fc6' \
      'docutils==0.19 --hash=sha256:5e1de4d849fee02c63b040a4a3fd567f4ab104defd8a5511fbbc24a8a017efbc' \
      'jmespath==1.1.0 --hash=sha256:a5663118de4908c91729bea0acadca56526eb2698e83de10cd116ae0f4e97c64' \
      'pyasn1==0.6.5 --hash=sha256:4017b0fce125096b8573b39c989fdb1a4b19cf761e683398184550fea0e66587' \
      'python-dateutil==2.9.0.post0 --hash=sha256:a8b2bc7bffae282281c8140a97d3aa9c14da0b136dfe83f850eea9a5f7470427' \
      'pyyaml==6.0.3 --hash=sha256:ee2922902c45ae8ccada2c5b501ab86c36525b883eff4255313a253a3160861c --hash=sha256:0f29edc409a6392443abf94b9cf89ce99889a1dd5376d94316ae5145dfedd5d6' \
      'rsa==4.7.2 --hash=sha256:78f9a9bf4e7be0c5ded4583326e7461e3a3c5aae24073648b4bdfa797d78c9d2' \
      'six==1.17.0 --hash=sha256:4721f391ed90541fddacab5acf947aa0d3dc7d27b2e1e8eda2be8970586c3274' \
      'urllib3==2.8.0 --hash=sha256:0cf3cae568d36aa9576b28dfb35f11328f1cb974ca7647d9475ebb86c75ac6e3' \
    )                                                                                                                      && \
    echo "*** Deactivating virtual python environment"                                                                     && \
    deactivate                                                                                                             && \
    echo "*** Preventing autoupdates of the image"                                                                         && \
    rm -f /etc/cron.daily/apt-compat                                                                                       && \
    echo "*** injecting the correct shell for www-data to enable a su to www-data "                                        && \
    chsh -s "/bin/bash" "www-data"                                                                                         && \
#   The image runs as www-data, and the startup scripts (run-apache.sh, install-webserver-certificate.sh, ...)
#   need sudo for configuring and starting apache. TODO: restrict this to a single root-owned script.
    echo "*** Installing and configuring sudo "                                                                            && \
    apt-get install -y --no-install-recommends sudo                                                                        && \
    echo "www-data ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers                                                                 && \
    chown -R www-data:www-data /var/www                                                                                    && \
    # mount points of the volumes in compose.yaml: a new, empty volume inherits the owner of these directories
    install -d -o www-data -g www-data -m 750 /var/backups/dantewiki /var/www/files                                        && \
    echo "*** *** *** Final cleanup "                                                                                      && \
    apt-get purge -y php-dev                                                                                               && \
    apt-get autoremove -y                                                                                                  && \
    apt-get clean                                                                                                          && \
    rm -rf ${CLEAN_DOCKER_LAYER}

# We do not want to have to chown files, as this is a very time consuming operation when many files are involved
# Thus we switch to a different user for the following operations
USER www-data

###
### MEDIAWIKI LAYER:  This installs mediawiki
###
# Important: To keep the layer small: remove all those native extensions we do not need in the same RUN command
#
RUN curl -fL --retry 5 --retry-delay 10 --retry-all-errors -o "/tmp/$MEDIAWIKI_TARBALL" "$MEDIAWIKI_URL"                      && \
    mkdir -p "/var/www/html/${TARGET}"                                                                                        && \
    tar -xzf "/tmp/$MEDIAWIKI_TARBALL" -C "/var/www/html/${TARGET}" --strip-components=1                                      && \
    rm "/tmp/$MEDIAWIKI_TARBALL"                                                                                              && \
    echo "*** Removing i18n json files (incl. subdirectories) of languages not in MEDIAWIKI_KEEP_LANGUAGES"                   && \
    find "${TOP_PATH}/languages/i18n" -type f -name '*.json' -print0 | while IFS= read -r -d '' FILE; do                 \
      NAME="$(basename "${FILE}" .json)";                                                                                \
      if [[ " ${MEDIAWIKI_KEEP_LANGUAGES} " != *" ${NAME} "* ]]; then rm "${FILE}"; fi;                                  \
    done                                                                                                                      && \
    echo "*** Removing messages files of languages not in MEDIAWIKI_KEEP_LANGUAGES"                                           && \
    for FILE in "${TOP_PATH}/languages/messages/"*; do                                                                   \
      NAME="$(basename "${FILE}")"; NAME="${NAME#Messages}"; NAME="${NAME%.php}"; NAME="${NAME,}"; NAME="${NAME//_/-}";  \
      if [[ " ${MEDIAWIKI_KEEP_LANGUAGES} " != *" ${NAME} "* ]]; then rm "${FILE}"; fi;                                  \
    done                                                                                                                      && \
    rm -Rf "/var/www/html/${TARGET}/skins/Refreshed/.git"           && \                             
    rm -Rf "/var/www/html/${TARGET}/extensions/Math"                && \
    rm -Rf "/var/www/html/${TARGET}/extensions/VisualEditor"        && \
    rm -Rf "/var/www/html/${TARGET}/extensions/CodeEditor"          && \
    rm -Rf "/var/www/html/${TARGET}/extensions/AbuseFilter"

#   we need to open composer or we get problems with composer permission details
ENV COMPOSER_ALLOW_SUPERUSER=1

#  We must adjust the global configuration file of composer and the loca configuration file of composer to permit the use of certain plugins.

# The skins autoregister in the installation routine, however Bootstrap does not. But then, Bootstrap must be loaded before some skins.
# Therefore we must FIRST do the installation THEN install Bootstrap and inject that into the settings and only then install the skins and inject them (as they will now no longer autoregister)

############################################ phpinfo.php rausnehmen !!!!!

WORKDIR ${TOP_PATH}


##
## COMPOSER LAYER
##

RUN composer config --no-plugins allow-plugins.wikimedia/composer-merge-plugin true              && \
    composer config --no-plugins allow-plugins.composer/package-versions-deprecated true         && \
    composer config --no-plugins allow-plugins.composer/installers true                          && \
    echo "*** *** *** Need the file to exist before being able to configure"                     && \
    echo '{}' > ${TOP_PATH}/composer.local.json                                                  && \
#   Composer dependencies of extensions: MediaWiki's composer.json merges composer.local.json (merge plugin).
#   The wildcard include below makes every "composer update" also merge extensions/*/composer.json, so the
#   dependencies of all extensions present at that moment end up in the shared vendor/ directory.
#   Example: DrawioEditor REL1_43 needs mwstake/* packages (its extension.json callback mwsInitComponents
#   is defined there); without this, every page dies with "callback 'mwsInitComponents' is not callable".
#   merge-dev=false: do not install the development tools (codesniffer, phpunit, ...) listed in require-dev.
#   NOTE: extensions added later (e.g. in the running container) need another "composer update" in ${TOP_PATH}.
    COMPOSER=${TOP_PATH}/composer.local.json  composer config --json extra.merge-plugin '{"include":["extensions/*/composer.json"],"merge-dev":false}'  && \
    composer config --global allow-plugins true                                                  && \
#   Composer >= 2.9 refuses to install packages with known security advisories. Without the exceptions below
#   "composer update" (also run implicitly by "composer require") cannot resolve anything. They are limited to
#   these advisory IDs; any other advisory still blocks. Must be --global: the "composer require" calls below use
#   COMPOSER=composer.local.json as root file and would not see a setting in ${TOP_PATH}/composer.json.
#   The global setting also holds for the later "composer update" in the extension layer.
#   - symfony/yaml: MediaWiki 1.43 core pins it to exactly 5.4.52 (core composer.json), which has two advisories
#     (fixed in 5.4.54 / 5.4.56). Risk is low: MediaWiki parses only its own config/schema YAML files with it, not user content.
#   - composer/installers: MediaWiki 1.43 core requires 1.*, all of which are affected by PKSA-34nn-8jjm-w4x3
#     (path traversal through package install names). Risk is low: only packages we choose are installed, at build time.
#   REMOVE each exception once a MediaWiki 1.43 point release raises the respective constraint.
    composer config --global --json audit.ignore '{"CVE-2026-109413": "symfony/yaml 5.4.52 pinned by MediaWiki 1.43 core", "GHSA-hwfg-qwvh-2wfx": "symfony/yaml 5.4.52 pinned by MediaWiki 1.43 core", "PKSA-34nn-8jjm-w4x3": "composer/installers 1.* required by MediaWiki 1.43 core"}'  && \
    printf '%b%s%b\n' "${RED_BOLD}" "Installing Semantic Mediawiki" "${RESET}"                             && \
    COMPOSER=${TOP_PATH}/composer.local.json  composer require --no-update mediawiki/semantic-media-wiki  && \
    echo "<?php " > ${TOP_PATH}/DanteDynamicInstalls.php                                         && \
#   The next 2 are required for openai / chatgpt integration
    COMPOSER=${TOP_PATH}/composer.local.json  composer require php-http/discovery                && \
    COMPOSER=${TOP_PATH}/composer.local.json  composer require openai-php/client                 && \
#   Install requirements for deepl integration in DantePresentations
    COMPOSER=${TOP_PATH}/composer.local.json  composer require  deeplcom/deepl-php               && \
    COMPOSER=${TOP_PATH}/composer.local.json  composer require  mediawiki/sub-page-list:~3.0


##
## COPY in docker context  as late as possible (for cacheing) as early as the files are needed
##

COPY . /

# branch of dante-wiki the image is built from; passed in by build / buildNoCache in bin/library.sh
# declared as late as possible since a change of its value invalidates the cache from here on
ARG CURRENT_DANTE_BRANCH

# the below ARGs get their value as number of the last commit and trigger a rebuild starting from here if one of repositories have changed
ARG GIT_COMMIT_DANTE_DELTA
ARG GIT_COMMIT_PARSIFAL

#### TODO: split this more clearly:  mediawiki extensions and dantewiki installation - also: probably have only one composer layer at the very end and not several places for composer

##
## EXTENSION LAYER: Install additional extensions of MediaWiki
##

RUN  \
    test -n "${CURRENT_DANTE_BRANCH}" || { echo "*** ERROR: CURRENT_DANTE_BRANCH not set, pass it with --build-arg"; exit 1; }                                    && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-MobileFrontend                MobileFrontend               ${MEDIAWIKI_EXTENSION_TAG}    && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-RandomSelection               RandomSelection              ${MEDIAWIKI_EXTENSION_TAG}    && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-LabeledSectionTransclusion    LabeledSectionTransclusion   ${MEDIAWIKI_EXTENSION_TAG}    && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-RevisionSlider                RevisionSlider               ${MEDIAWIKI_EXTENSION_TAG}    && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-NativeSvgHandler              NativeSvgHandler             ${MEDIAWIKI_EXTENSION_TAG}    && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-WikiCategoryTagCloud          WikiCategoryTagCloud         ${MEDIAWIKI_EXTENSION_TAG}    && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-PageProperties                PageProperties               ${MEDIAWIKI_EXTENSION_TAG}    && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-JsonForms                     JsonForms                    master                        && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/Open-CSP/WSSlots           WSSlots           master    && \
#
#
  /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/ProfessionalWiki/NativeMarkdown          NativeMarkdown        master    && \
   ##
   ## Diagrams had a problem which I fixed in my own fork, but my pull request has not yet been honored by upstream.
   ## /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"   https://github.com/samwilson/diagrams-extension                                 Diagrams                     master     && \
   /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"   https://github.com/clecap/diagrams-extension                                    Diagrams                     mermaid-12  DEV     && \  
#   
#
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-ReplaceText                   ReplaceText                   ${MEDIAWIKI_EXTENSION_TAG}    && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/ProfessionalWiki/Network                                     Network                       master     && \
    /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-SubPageList3                  SubPageList3                  ${MEDIAWIKI_EXTENSION_TAG}    && \
#  installExtensionGithub  https://github.com/labster/HideSection/                                         HideSection master
#
# 
   /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/wikimedia/mediawiki-extensions-DrawioEditor         DrawioEditor         ${MEDIAWIKI_EXTENSION_TAG}    && \
##
  echo "*** Installing drawio external service into target=${TARGET}\n"                                                                                         && \
  mkdir -p ${TOP_PATH}/external-services/draw-io/                                                                                                               && \
  git clone --depth 1 --branch dev --single-branch https://github.com/jgraph/drawio.git ${TOP_PATH}/external-services/draw-io/drawio-dev                        && \
  rm -Rf ${TOP_PATH}/external-services/draw-io/drawio-dev/.git                                                                                                  && \
#
   /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/Universal-Omega/DynamicPageList4                             DynamicPageList4             ${MEDIAWIKI_EXTENSION_TAG}    && \
  printf '*** Installing CodeMirror 5.65.3 into %s/vendor/codemirror\n' "${TOP_PATH}"     && \
#  sha512 = npm registry dist.integrity of codemirror@5.65.3, converted from base64 to hex
  mkdir -p ${TOP_PATH}/vendor/codemirror                                                                                                                                                   && \
  curl -fsSL --retry 5 --retry-delay 10 --retry-all-errors -o /tmp/codemirror-5.65.3.tgz https://registry.npmjs.org/codemirror/-/codemirror-5.65.3.tgz                                     && \
  echo "9020b48b01993956571c4296dcd0d339bbccee94c8ca8c23b72e0152a79111139cff723a6d66e06430377c60f0940fab6e0463be74677eab3d49f5f29de97501  /tmp/codemirror-5.65.3.tgz" | sha512sum -c -     && \
  tar -xzf /tmp/codemirror-5.65.3.tgz -C ${TOP_PATH}/vendor/codemirror --strip-components=1                                                                                                && \
  rm -f /tmp/codemirror-5.65.3.tgz                                                                                                                                                         && \
  #
  echo "*** Moving Mediawiki Readme out of our way \n"                                                                                                              && \
  cp ${TOP_PATH}/README.md ${TOP_PATH}/README-mediawiki-md  || true                                                                                                 && \
  # Picking up the currently used branch name from the dante-wiki repository for use in dante-delta and in Parsifal                                                                                                && \
  echo "*** We detected that we are running on dante-wiki branch ${CURRENT_DANTE_BRANCH}\n"                                                                         && \
  printf '%s\n' "${CURRENT_DANTE_BRANCH}" > "${TOP_PATH}/DANTE-BRANCH-${CURRENT_DANTE_BRANCH}.md"                                                                   && \
  # Dante-Delta installation 
  # TOP_PATH is not an empty directory, so "git clone" into it would fail; initialise a repo in place and overlay dante-delta.
  #  "checkout -f" overwrites local files which are tracked by dante-delta; all other files in TOP_PATH stay untouched, which is what we want here
  echo "*** Installing dante-delta, branch ${CURRENT_DANTE_BRANCH} \n"                                                                                               && \
  git -C "${TOP_PATH}" init -q                                                                                                                                      && \
  git -C "${TOP_PATH}" remote add origin https://github.com/clecap/dante-delta                                                                                      && \
  git -C "${TOP_PATH}" fetch origin "${CURRENT_DANTE_BRANCH}"                                                                                                       && \
  git -C "${TOP_PATH}" checkout -f -b "${CURRENT_DANTE_BRANCH}" --track "origin/${CURRENT_DANTE_BRANCH}"                                                                                                  && \
  printf "\n*** Will startup in development mode\n"     && \
  cp "${TOP_PATH}/DanteSettings-development.php" "${TOP_PATH}/DanteSettings-used.php"                                                                               && \
  #
  printf '\n*** Installing Parsifal, branch %s\n' "${CURRENT_DANTE_BRANCH}"                                                                                                   && \
  /home/dante/dantescript/install-extension-github.sh  "${TOP_PATH}"  https://github.com/clecap/parsifal          Parsifal        "${CURRENT_DANTE_BRANCH}"   DEV   && \
  #
  #  the advisory exceptions (audit.ignore) for this update are configured in the COMPOSER LAYER above
   composer update  && \
   printf "\n*** Move files out of the way\n"  && \
   mkdir -p "${TOP_PATH}/docs/mw-docs"   && \
   mv -n "${TOP_PATH}/INSTALL" "${TOP_PATH}/FAQ" "${TOP_PATH}/CREDITS" "${TOP_PATH}/HISTORY" "${TOP_PATH}/COPYING" "${TOP_PATH}/CODE_OF_CONDUCT.md" \
         "${TOP_PATH}/SECURITY" "${TOP_PATH}/UPGRADE" "${TOP_PATH}"/RELEASE-NOTES-1.* "${TOP_PATH}/docs/mw-docs"


# ARG cannot hold a bash array, so it is a space-separated string, turned into a bash array in the RUN 
# Element 0 is the wiki built above (TARGET without leading slash); every further element gets a copy of it
ARG TARGET_ARRAY="wiki-dir wiki-dir-private wiki-dir-stage"

RUN set -eu; \
    read -ra TARGET_ARRAY <<< "${TARGET_ARRAY}"; \
    for I in "${!TARGET_ARRAY[@]}"; do \
      if [ "${I}" -eq 0 ]; then continue; fi; \
      cp -a "/var/www/html/${TARGET_ARRAY[0]}" "/var/www/html/${TARGET_ARRAY[$I]}"; \
    done

##  TODO: we should switch to produciton mode from dev mode soon after the start - in which wikis?? in all wikis? wo do this earlier 

## 
## Adhere to default non-root user policy promoted by dockerhub
##
#  Create a non-root user and add to the sudo group
#  Set the home directory and working directory for the new user
#  Copy your application code to the container
#  Give non-root user ownership of the application files
#  Set the default user ## TODO: do we want this? is it compatible with the deletion strategies we need ???

# TODO: this versionng should probably be local to the specific wiki as well and not global to the entire docker file

##
## Version of DanteWiki, passed in by the build: --build-arg DANTE_VERSION=$(git describe ...)
##
#  NOTE: Keep this at the END of the Dockerfile. A changed ARG value invalidates the cache of every later step,
#        so near the top every new version would rebuild everything, including the TeX Live installation.
#  Three ways to read it:
#    ENV:   $DANTE_VERSION in shell scripts in the container
#    file:  /etc/dante-version, for PHP: php-fpm clears the environment of its workers (clear_env), so getenv may not see the ENV
#    LABEL: from outside, docker inspect --format '{{index .Config.Labels "org.opencontainers.image.version"}}' IMAGE
ARG DANTE_VERSION=unknown
ENV DANTE_VERSION=${DANTE_VERSION}
LABEL org.opencontainers.image.version="${DANTE_VERSION}"
#  /etc is writable only by root, the build runs as www-data from above
USER root
RUN echo "${DANTE_VERSION}" > /etc/dante-version && chmod 644 /etc/dante-version
USER www-data

##
## Default parameters for the entrypoint script below
##
CMD ["run-apache.sh"]

##
## Specify entrypoint, which will itself execute scripts provided as parameter
##
ENTRYPOINT ["/lap-entrypoint.sh"]