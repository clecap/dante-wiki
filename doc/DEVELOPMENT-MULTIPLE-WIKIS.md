# Multiple Wikis

We open up the possibility to generate several wiki instances in one container.

They are placed into different subdirectories of $TARGET



  wiki-dir
  wiki-dir-private
  wiki-dir-stage

The standard setup consists of three wikis.
This is how the specific wiki may hav knowledge about this:

The specific wiki is identified by the variable  $wgWikiIndex 
The specific class used is identified by $wgWikiIndexClass
The specific name suffix is given by $wgWikiIndexSuffix

