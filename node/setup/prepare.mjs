import {execFileSync} from "node:child_process";
import {cpSync, existsSync, mkdirSync, rmSync} from "node:fs";

import {readFileSync,readdirSync,writeFileSync} from "node:fs";
const pins=JSON.parse(readFileSync(".github/upstream.json"));
const repos = [
  ...Object.entries(pins).map(([name,sha])=>[name,"abap-documents/"+name,sha]),
  ["core", "open-abap/open-abap-core", "b76f0dd483b250152f13ee047311e08a1d290a7a"],
  ["sap", "abapedia/steampunk-2305-api-intersect-702", "cf8ca6123601e503d6aa040e6f4dfe2d374904d6"]
];
rmSync("node/downport", {recursive: true, force: true});
cpSync("src", "node/downport", {recursive:true});
for (const [name, repo, sha] of repos) {
  const cwd = "deps/" + name;
  mkdirSync(cwd, {recursive:true});
  const git = (...args) => execFileSync("git", args, {cwd, encoding:"utf8"}).trim();
  if (!existsSync(cwd + "/.git")) git("init","-q");
  if ((!existsSync(cwd + "/src") ? "" : git("rev-parse","HEAD")) !== sha) {
    git("fetch","--depth=1","https://github.com/" + repo,sha);
    git("checkout","--detach",sha);
  }
}

for(const key of Object.keys(pins)){
 const root="deps/"+key+"/src/";
 for(const path of readdirSync(root,{recursive:true})){
  const name=path.split("/").pop();
  if(!/^z.*\.(abap|xml)$/.test(name)||name.endsWith(".testclasses.abap")) continue;
  const target="node/downport/"+name;
  if(existsSync(target))throw Error("Duplicate "+name);
  writeFileSync(target,readFileSync(root+path,"utf8").replace(/<WITH_UNIT_TESTS>X<\/WITH_UNIT_TESTS>/g,""));
 }
}
