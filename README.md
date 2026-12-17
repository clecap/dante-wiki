## Description

Content management for note taking, exchanging ideas, publishing, presenting and peer reviewing.
Developed by a scientist for scientists and students.

Dante-Wiki is based on [Mediawiki](https://www.mediawiki.org/), [LaTeX](https://www.latex-project.org/) and [other](#components) [open source](https://opensource.com/resources/what-open-source) components. It is deployed using Docker.
It provides data, process and workflow ownership (''sovereignty''), 
privacy and a full control over the flow of your ideas.

<b style="color:red;">The current status of the system is experimental and there is no stable release yet. Use at your own risk.</b>

<details><summary><b>Shields and Badges</b></summary>

<table border=0 style="border-collapse: collapse;">
  <tr>
    <td><b>License</b></td>
      <td>
        <a href=""><img alt="AGPL V3 license" src="https://img.shields.io/badge/License-AGPL%20v3-blue.svg"></a>
        <a href="https://scorecard.dev/viewer/?uri=github.com/clecap/dante-wiki" title="Read detailed score report"><img src="https://img.shields.io/badge/Openssf%20Scorecard-Click_to_View-Green.svg"/></a>
      </td>
  </tr>
  <tr>
    <td><b>Github</b></td>
    <td>
      <a href=""><img alt="GitHub issues" src="https://img.shields.io/github/issues/clecap/dante-wiki"></a>&nbsp;
      <a href=""><img alt="GitHub closed issues" src="https://img.shields.io/github/issues-closed/clecap/dante-wiki?color=lightgreen"></a>&nbsp;
      <img alt="" src="https://img.shields.io/github/issues-pr/clecap/dante-wiki">
      <img alt="" src="https://img.shields.io/github/issues-pr-closed/clecap/dante-wiki?color=lightgreen"><br>
      <a href="https://github.com/clecap/dante-wiki/tags"><img alt="Version" src="https://img.shields.io/github/v/tag/clecap/dante-wiki?filter=v*&sort=semver&label=version"></a>&nbsp;
      <a href=""><img alt="GitHub last commit" src="https://img.shields.io/github/last-commit/clecap/dante-wiki"></a>&nbsp;
      <a href=""><img alt="GitHub commit activity" src="https://img.shields.io/github/commit-activity/m/clecap/dante-wiki"></a>&nbsp;
      <a href=""><img alt="GitHub all releases" src="https://img.shields.io/github/downloads/clecap/dante-wiki/total"></a></td>
  </tr>
  <tr>
    <td><b><a href="https://github.com/clecap/dante-wiki/blob/cloc-results/cloc_results.md" title="Show detailed line counts!">Size</a></b></td>
    <td>
      <a href="https://github.com/clecap/dante-wiki/blob/cloc-results/cloc_results.md" title="Show detailed line counts!">
        <img alt="Repository code size" src="https://img.shields.io/github/languages/code-size/clecap/dante-wiki?color=lightgreen"></a>&nbsp;
      <a href="https://github.com/clecap/dante-wiki/blob/cloc-results/cloc_results.md" title="Show detailed line counts!">
        <img src="https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com/clecap/dante-wiki/refs/heads/cloc-results/cloc_results.json&label=Files&query=%24.header.n_files&color=lightgreen"></a>&nbsp;
      <a href="https://github.com/clecap/dante-wiki/blob/cloc-results/cloc_results.md" title="Show detailed line counts!">
        <img src="https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fraw.githubusercontent.com/clecap/dante-wiki/refs/heads/cloc-results/cloc_results.json&label=Lines&query=%24.header.n_lines&color=lightgreen"></a>
</td>
  </tr>
  <tr>
    <td><b><a href="https://hub.docker.com/u/clecap/dante-wiki" title="Go to dockerhub repository of dante-wiki">Docker</a></b></td>
    <td>
      <a href="https://hub.docker.com/r/clecap/dante-wiki/tags"><img alt="Docker Image Version" src="https://img.shields.io/docker/v/clecap/dante-wiki?sort=semver&label=docker"></a>&nbsp;
      <a href=""><img alt="Docker Image Pulls"   src="https://img.shields.io/docker/pulls/clecap/dante-wiki"></a>&nbsp;
      <a href=""><img alt="Docker Image Size"    src="https://img.shields.io/docker/image-size/clecap/dante-wiki?sort=date&label=Size"></a>&nbsp;
      <a href=""><img alt="Docker Image Stars"   src="https://img.shields.io/docker/stars/clecap/dante-wiki"></a>&nbsp;
      <a href=""><img alt="Docker Image Build"   src="https://img.shields.io/docker/automated/clecap/dante-wiki"></a>
    </td>
  </tr>
  <tr>
    <td><b>Security</b></td>
    <td>
      <a href="https://clecap.github.io/dante-wiki/sbom-dante-wiki-docker.txt"><img src="https://img.shields.io/badge/SBOM-available-brightgreen?label=SBOM%20of%20docker"></a>
      <a href="https://clecap.github.io/dante-wiki/sbom-dante-wiki-repo.txt"><img src="https://img.shields.io/badge/SBOM-available-brightgreen?label=SBOM%20of%20repo"></a>
      <a href=""><img src="https://github.com/clecap/dante-wiki/actions/workflows/github-code-scanning/codeql/badge.svg"></a>
      <img src="https://github.com/clecap/dante-wiki/actions/workflows/docker-scan.yml/badge.svg">
      <img src="https://github.com/clecap/dante-wiki/actions/workflows/scorecard.yml/badge.svg">
      <a href="https://scorecard.dev/viewer/?uri=github.com/clecap/dante-wiki" title="Read detailed score report"><img src="https://img.shields.io/ossf-scorecard/github.com/clecap/dante-wiki"></a>
      <a href="https://www.bestpractices.dev/projects/9840" title="Read detailed score report"><img src="https://www.bestpractices.dev/projects/9840/badge"></a>
    </td>
  </tr>
</table>
</details>


### Installation

<details><summary>Requirements</summary>

<table>
<tr><td><b>Ecosystem</b></td><td><b>Recommended:</b> Linux, MacOS<br>Windows (Win 10 and 11 with WSL Windows Subsystem for Linux)</td></tr>
<tr><td><b>Deployment<br> Environment</b></td><td>Docker<br>
  <a href="doc/README-docker.md">Preparing docker on a Debian VM</a><br>
  <a href="https://docs.docker.com/engine/install/">Preparing docker desktop on an arbitrary machine</a>
</td></tr>
<tr><td><b>Software</b></td><td>
 Installed <code>/bin/bash</code> and <code>curl</code></td></tr>
<tr><td><b>CPU</b></td><td>minimum 2 vCPUs, recommended 4 vCPUs</td></tr>
<tr><td><b>RAM</b></td><td>minimum 6GB, recommended 8 GB</td></tr>
<tr><td><b>DISC</b></td><td>20-30 GB recommended</td></tr>
</table>
</details>


### <a name="components"></a>Software Supply Chain

<details><summary><b>Repositories</b></summary>
<ol>
<li> <a href="https://github.com/clecap/dante-wiki">https://github.com/clecap/dante-wiki</a> contains the installation scripts and the Docker files.
<li> <a href="https://github.com/clecap/dante-delta">https://github.com/clecap/dante-delta</a> contains the functions we add or patch to MediaWiki.
<li> <a href="https://github.com/clecap/Parsifal">https://github.com/clecap/Parsifal</a> contains the LaTeX extension. 
<li> <a href="https://github.com/clecap/dante-wiki-contents">https://github.com/clecap/dante-wiki-contents</a> stores the initial contents of system, test and help pages for the DanteWiki.
</ol>
</details>

<details><summary><b>Software Bill of Material (SBOM)</b></summary>
Software bills of material (SBOMs) are available here:
<ol>
<li>For the Docker image:
  <ul>
    <li><a href="https://clecap.github.io/dante-wiki/sbom-dante-wiki-docker.json">JSON</a></li>
    <li><a href="https://clecap.github.io/dante-wiki/sbom-dante-wiki-docker.txt">Table (human-readable)</a></li>
    <li><a href="https://clecap.github.io/dante-wiki/sbom-dante-wiki-docker.spdx">SPDX tag-value</a></li>
  </ul>
</li>
<li>For this repository:
  <ul>
    <li><a href="https://clecap.github.io/dante-wiki/sbom-dante-wiki-repo.json">JSON</a></li>
    <li><a href="https://clecap.github.io/dante-wiki/sbom-dante-wiki-repo.txt">Table (human-readable)</a></li>
    <li><a href="https://clecap.github.io/dante-wiki/sbom-dante-wiki-repo.spdx">SPDX tag-value</a></li>
  </ul>
</li>
</ol>
</details>

<details><summary><b>Compliance</b></summary>
* <b>GDPR / DSGVO </b> This software is intended for one user only. It uses only cookies and local status where it is technically necessary. It does not store personal data.
</details>






