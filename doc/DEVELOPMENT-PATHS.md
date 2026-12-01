We are using these paths:


$IP/dump     for local dumping, in DanteCommon






Runtime code (these break if the wiki moves or is renamed):


showEndpoint.js:9: LOADER_URL = '/wiki-dir/load.php?...' is a URL path. It could come from mw.config.get('wgScriptPath') or be injected server-side.
fancytree.js:376: https://localhost:4443/wiki-dir/index.php?... hardcodes the host, port and path. mw.util.getUrl(...) would avoid all three.
Not a problem:

dantelinks.js:152: the URL is only in a comment.
.gitignore:2: comment.
.claude/CLAUDE.md:17, .vscode/tasks.json:9 and .vscode/project.code-workspace: dev environment config, where a fixed path is expected.
My first recursive search found only .gitignore and missed all of these. Searching git-tracked files (git ls-files) found the full list. So untracked files outside git, such as LocalSettings.php, may still contain the path. I haven't checked those yet and can if you want.



