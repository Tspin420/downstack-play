(() => {
 "use strict";
 const allowed = {
   sprint:{best_ms:[1,1e11],best_pieces:[1,1e8]},
   handling:{das_level:[0,10],arr_level:[0,10],das:[0,1000],arr:[0,1000]},
   player:{name:"string"}, audio:{sfx:[0,1],music:[0,1]}, display:{fullscreen:"boolean"}
 };
 function normalize(text) {
   if (text.length > 262144) throw Error("Save exceeds 256 KB.");
   const sections=new Map(); let section="", key="", lines=[];
   function finish() {
     if (!key) return;
     const value=JSON.parse(lines.join("\n"));
     if (section==="input_profiles") {
       if (!/^(keyboard_[12]|pad_[0-9a-f]{20}_\d+)$/.test(key) || !value || !Array.isArray(value.bindings) || value.bindings.length!==8) throw Error("Invalid input profile.");
       for(const pair of value.bindings) {
         if(!Array.isArray(pair) || pair.length!==2) throw Error("Invalid input bindings.");
         for(const b of pair) if(!b || typeof b!=="object" || Array.isArray(b) || (Object.keys(b).length && (!["key","keycode","axis","button"].includes(b.kind) || !Number.isInteger(b.code)))) throw Error("Invalid input binding.");
       }
     } else {
       const range=allowed[section]?.[key];
       if(!range) {key="";lines=[];return;}
       if(Array.isArray(range) ? (!Number.isFinite(value)||value<range[0]||value>range[1]) : typeof value!==range) throw Error("Invalid "+key+".");
     }
     if(!sections.has(section)) sections.set(section,new Map());
     sections.get(section).set(key,JSON.stringify(value));
     key="";lines=[];
   }
   for(const raw of text.replace(/^\uFEFF/,"").split(/\r?\n/)) {
     const line=raw.trim(); if (!line || line.startsWith(";") || line.startsWith("#")) continue;
     const hdr=/^\[([a-z_]+)\]$/.exec(line), field=/^([a-z0-9_]+)=(.*)$/.exec(line);
     if(hdr){finish();section=hdr[1];continue;}
     if(!(Object.hasOwn(allowed,section)||section==="input_profiles")) continue;
     if(field){finish();key=field[1];lines=[field[2]];} else if(key)lines.push(line);
   }
   finish();if(!sections.size)throw Error("No Downstack records or settings found.");
   return [...sections].map(([s,values])=>"["+s+"]\n"+[...values].map(([k,v])=>k+"="+v).join("\n")).join("\n\n");
 }
 window.DownstackFiles={
   pick(callback){
     const input=document.createElement("input"); input.type="file";input.accept=".cfg";input.hidden=true;document.body.append(input);
     input.oncancel=()=>input.remove();
     input.onchange=async()=>{try{
       const file=input.files[0];if(!file)return;
       if(file.size>262144)throw Error("Save exceeds 256 KB.");
       callback(true,normalize(await file.text()));
     }catch(e){callback(false,e.message);}finally{input.remove();}};
     input.click();
   }
 };
})();
