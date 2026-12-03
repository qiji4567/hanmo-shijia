// Node.js + curl. The optional cache directory stores only vetted, gridded rows.
// node tools/sample_gbif.cjs <cache-directory> <output.json>
const fs = require("node:fs/promises");
const path = require("node:path");
const { execFile } = require("node:child_process");
const { promisify } = require("node:util");
const run = promisify(execFile);
const [cache, output] = process.argv.slice(2);
if (!cache || !output) throw Error("Provide a cache directory and an output JSON path.");
const api = "https://api.gbif.org/v1/";
const regions = [
  [74,85,35,42],[79,91,42,49],[86,99,36,42],[80,94,27,35],[94,103,28,37],
  [97,102,21,28],[102,108,22,29],[102,109,29,34],[98,110,34,42],
  [105,119,41,50],[109,117,34,41],[116,124,36,43],[117,127,43,52],
  [124,133,41,53.5],[106,114,24,30],[109,117,29,35],[114,123,28,36],
  [113,121,23,29],[106,117,21,24]
];
// Use GBIF backbone class keys. Kingdom sampling covers ferns and conifers
// outside the two principal flowering-plant strata.
const strata = [
  ["plants",6,0,"kingdomKey"],["broadleaf",220,0],["monocot",196,0],
  ["birds",212,1],["insects",216,1],["mammals",359,1],
  ["other_animals",1,1,"kingdomKey"],["mushrooms",186,2],
  ["fungal_specimens",186,2,"classKey","PRESERVED_SPECIMEN"],["fungal_sightings",186,2,"classKey","HUMAN_OBSERVATION"]
];
const kingdoms = ["Plantae","Animalia","Fungi"];
const mushrooms = new Set(("Russula Lactarius Lactifluus Boletus Suillus Leccinum Craterellus Cantharellus "
  +"Laccaria Xerocomellus Xerocomus Hydnum Trametes Stereum Daedaleopsis Clavulina Auricularia "
  +"Marasmius Mycena Coprinellus Amanitopsis Hymenopellis Macrolepiota Ganoderma Amanita Grifola "
  +"Pleurotus Hericium Fomes Fomitopsis Laetiporus Ramaria Artomyces Sparassis Geastrum Cyathus "
  +"Bovista Lycoperdon Calvatia Phallus Mutinus Chlorophyllum Volvariella Volvopluteus Calocybe "
  +"Crucibulum Cyathus Lepista Hygrophorus Hygrocybe Cuphophyllus Clitocybe Gomphus Protostropharia "
  +"Pisolithus Lentinula Lentinus Neolentinus Plicaturopsis Dacryopinax Clavariadelphus").split(" "));
const basis = new Set(["HUMAN_OBSERVATION","OBSERVATION","MACHINE_OBSERVATION","PRESERVED_SPECIMEN","MATERIAL_SAMPLE"]);
const badIssues = new Set(["COORDINATE_INVALID","COUNTRY_COORDINATE_MISMATCH","ZERO_COORDINATE",
  "TAXON_MATCH_HIGHERRANK","TAXON_MATCH_FUZZY","PRESUMED_NEGATED_LATITUDE","PRESUMED_NEGATED_LONGITUDE"]);
const validUuid = value => typeof value === "string" && /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(value);
const chinese = value => typeof value === "string" && /^[\p{Script=Han}·（）() -]{2,28}$/u.test(value) ? value.trim() : "";
async function fetchJson(url) {
  const {stdout} = await run("curl",["-fsSL","--retry","2","--connect-timeout","7","--max-time","28",
    "-A","HanAtlas biodiversity sampler (offline educational atlas)",url],{maxBuffer:24*1024*1024,windowsHide:true});
  return JSON.parse(stdout);
}
function screen(r,region,group) {
  const [west,east,south,north] = region;
  const [label,key,kingdom,rank="classKey"] = group;
  if (r.countryCode!=="CN" || r.kingdom!==kingdoms[kingdom] || r[rank]!==key ||
    !/^https?:\/\/creativecommons\.org\/publicdomain\/zero\/1\.0\/(?:legalcode\/?)?$/.test(r.license) ||
    !basis.has(r.basisOfRecord) || !["DETECTED","PRESENT"].includes(r.occurrenceStatus) ||
    !(r.year>=1950 && r.year<=2026) || !Number.isSafeInteger(r.key) || r.key<=0 ||
    !Number.isSafeInteger(r.speciesKey) || r.speciesKey<=0 || !validUuid(r.datasetKey) ||
    typeof r.species!=="string" || !/^[A-Z][a-z-]+ [a-z-]+$/.test(r.species) ||
    (r.issues??[]).some(x=>badIssues.has(x)) || r.coordinateUncertaintyInMeters>50000 ||
    ["EX","EW","CR","EN","VU"].includes(r.iucnRedListCategory)) return null;
  if (kingdom===1 && (r.iucnRedListCategory!=="LC" ||
    !["Aves","Mammalia","Insecta","Amphibia","Reptilia"].includes(r.class) ||
    ["Cetacea","Sirenia"].includes(r.order))) return null;
  if (kingdom===2 && !mushrooms.has(r.genus)) return null;
  const lon=r.decimalLongitude,lat=r.decimalLatitude;
  if (!Number.isFinite(lon)||!Number.isFinite(lat)||lon<west||lon>east||lat<south||lat>north) return null;
  if (Math.floor(lon)+0.5>133 || Math.floor(lat)+0.5>54) return null;
  return [Math.floor(lon)+0.5,Math.floor(lat)+0.5,r.speciesKey,r.species,chinese(r.vernacularName),kingdom,r.key,r.datasetKey];
}
async function sample(regionIndex,stratumIndex,offset=0) {
  const region=regions[regionIndex],group=strata[stratumIndex];
  const filterVersion=group[2]===2?"_macro2":"";
  const filename=path.join(cache,`r${regionIndex}_${group[0]}${filterVersion}_${offset}.json`);
  try { return JSON.parse(await fs.readFile(filename,"utf8")); } catch(e) {if(e.code!=="ENOENT") throw e;}
  const [w,e,s,n]=region;
  const query = new URLSearchParams({country:"CN",hasCoordinate:"true",hasGeospatialIssue:"false",
    license:"CC0_1_0",year:"1950,2026",decimalLongitude:w+","+e,decimalLatitude:s+","+n,
    limit:"180",offset:String(offset),[group[3]??"classKey"]:String(group[1])});
  if(group[2]===1) query.set("iucnRedListCategory","LC");
  if(group[4]) query.set("basisOfRecord",group[4]);
  const response=await fetchJson(api+"occurrence/search?"+query);
  const rows=response.results.map(r=>screen(r,region,group)).filter(Boolean);
  await fs.writeFile(filename,JSON.stringify(rows));
  return rows;
}
async function fillChineseNames(species) {
  const filename=path.join(cache,"chinese-names.jsonl");
  const names=new Map();
  try {
    for(const line of (await fs.readFile(filename,"utf8")).trim().split("\n").filter(Boolean)){
      const [key,value]=JSON.parse(line);names.set(key,value);
    }
  } catch(e) {if(e.code!=="ENOENT") throw e;}
  let cursor=0,completed=0;
  async function worker() {
    while(cursor<species.length) {
      const row=species[cursor++],key=row[0];
      if(row[2]) continue;
      if(!names.has(key)) {
        for(let attempt=0;attempt<2;attempt++) {
          try {
            const response=await fetch(api+"species/"+key+"?language=zh",
              {headers:{"accept-language":"zh-CN,zh;q=0.9"},signal:AbortSignal.timeout(10000)});
            if(response.status===429) {
              await new Promise(resolve=>setTimeout(resolve,1000*(Number(response.headers.get("retry-after"))||3)));
              continue;
            }
            if(!response.ok) throw Error("HTTP "+response.status);
            const entry=await response.json();
            if(entry.key!==key || entry.rank!=="SPECIES") break;
            names.set(key,chinese(entry.vernacularName));
            await fs.appendFile(filename,JSON.stringify([key,names.get(key)])+"\n");
            break;
          } catch(e) {if(attempt===1) console.warn("Name query deferred",key);}
        }
      }
      row[2]=names.get(key)??"";
      if(++completed%400===0) console.log("Checked Chinese common names",completed,"/",species.length);
    }
  }
  await Promise.all(Array.from({length:5},worker));
}
async function main(){
  await fs.mkdir(cache,{recursive:true});
  const jobs=regions.flatMap((_,r)=>strata.slice(0,8).map((group,i)=>[r,i,group[0]==="broadleaf"?180:0]));
  for(const r of regions.keys()) jobs.push([r,8,0],[r,9,0]);
  const results=Array(jobs.length);
  let index=0,done=0;
  async function worker(){
    while(index<jobs.length){
      const i=index++;
      try { results[i]=await sample(...jobs[i]); }
      catch(e){console.error("Query failed",jobs[i],String(e.message).slice(0,120));results[i]=[];}
      if(++done%12===0) console.log(`Fetched ${done}/${jobs.length} regional strata`);
    }
  }
  await Promise.all(Array.from({length:5},worker));
  const records=[],species=[],datasets=[],ids=new Set(),cells=new Map(),counts=new Map(),taxa=new Map(),sources=new Map();
  for(const row of results.flat()){
    const [lon,lat,key,name,cn,kingdom,id,source]=row;
    const area=lon+","+lat+","+key;
    if(ids.has(id) || (cells.get(area)??0)>=2 || (counts.get(key)??0)>=24) continue;
    ids.add(id);cells.set(area,(cells.get(area)??0)+1);counts.set(key,(counts.get(key)??0)+1);
    if(!taxa.has(key)){taxa.set(key,species.length);species.push([key,name,cn,kingdom]);}
    if(cn && !species[taxa.get(key)][2]) species[taxa.get(key)][2]=cn;
    if(!sources.has(source)){sources.set(source,datasets.length);datasets.push(source);}
    records.push([lon,lat,taxa.get(key),id,sources.get(source)]);
  }
  if(species.length<1000 || records.length<3000) throw Error("Sample below target; existing output was preserved.");
  await fillChineseNames(species);
  const confidence=species.reduce((a,s)=>(a[s[3]]++,a),[0,0,0]);
  console.log(JSON.stringify({species:species.length,records:records.length,datasets:datasets.length,kingdomSpecies:confidence,
    chineseNames:species.filter(s=>s[2]).length}));
  const pending=output+"."+process.pid+".tmp";
  await fs.writeFile(pending,JSON.stringify({version:1,grid_degrees:1,species,datasets,records})+"\n");
  await fs.rename(pending,output);
}
main().catch(e=>{console.error(e);process.exitCode=1;});
