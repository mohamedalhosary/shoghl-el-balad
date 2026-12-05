#!/bin/bash
# usage: mkjs2.sh <sql-file> <marker> <out.js>
set -e
f="$1"; marker="$2"; out="$3"
cp "$f" /tmp/_q.sql
printf "\nselect '%s' as marker;\n" "$marker" >> /tmp/_q.sql
b64=$(base64 -w0 /tmp/_q.sql)
cat > "$out" <<JS
const body=()=>document.body.innerText;
for(let i=0;i<40;i++){ if(!body().includes('Running...')) break; await new Promise(r=>setTimeout(r,1000)); }
const bin=atob("$b64"); const bytes=Uint8Array.from(bin,c=>c.charCodeAt(0)); const sql=new TextDecoder("utf-8").decode(bytes); monaco.editor.getModels()[0].setValue(sql);
await new Promise(r=>setTimeout(r,900));
const btn=Array.from(document.querySelectorAll("button")).find(x=>x.innerText.trim().startsWith("Run"));
if(!btn) throw new Error("no run button");
btn.click();
await new Promise(r=>setTimeout(r,1600));
const cs=Array.from(document.querySelectorAll("button"));
const dlg=cs.find(x=>x.innerText.trim()==="Run and enable RLS")||cs.find(x=>x.innerText.trim()==="Run without RLS")||cs.find(x=>x.innerText.trim()==="Run query");
if(dlg) dlg.click();
let res="";
for(let i=0;i<70;i++){
  await new Promise(r=>setTimeout(r,1000));
  const t=body(); const j=t.lastIndexOf("Chart"); const seg=j>=0?t.slice(j):"";
  if(seg.includes("$marker")){ res="OK"; break; }
  if(seg.includes("Failed to run sql query")){ const k=seg.indexOf("Failed to run sql query"); res="FAIL: "+seg.slice(k, k+700); break; }
}
if(res==="") res="TIMEOUT";
return res;
JS
echo "$out"
