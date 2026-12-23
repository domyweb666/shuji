// 帶東西出門的節奏試算（docs/史萊姆-帶東西出門-規格.md）。用法：node tools/slime/trip-sim.mjs，每次數字都一樣
let a=20261223;const rnd=()=>{a=(a+0x6d2b79f5)>>>0;let t=a;t=Math.imul(t^(t>>>15),t|1);t^=t+Math.imul(t^(t>>>7),t|61);return((t^(t>>>14))>>>0)/4294967296};
const med=l=>{l=[...l].sort((x,y)=>x-y);return l[Math.floor((l.length-1)/2)]};
const people={每天都做:()=>1,做七成:()=>.7,週末不做:d=>d%7>=5?0:1};
function run(p,hit,rest){
  const items=new Set(),told=[new Set(),new Set()],gift=[false,false];let trip=null,back=-99,trips=0,firstItem=null,firstTrip=null,allTold=null,choice=[],away=0,last=0,m3=0,cards=0;
  const open0=Math.floor(rnd()*7);
  for(let d=open0;d<open0+365;d++){
    const fed=rnd()<p(d);if(!fed)continue;
    const w=Math.floor(d/7)%10;/* 2 山城、8 鯨魚：這兩扇不給東西 */const plain=w!==2&&w!==8;
    if(trip){away++;
      const can=[...items].filter(i=>!told[trip.to].has(i)&&i!=='g'+trip.to);choice.push(can.length);
      if(can.length){told[trip.to].add(can[Math.floor(rnd()*can.length)]);cards++}
      if(++trip.n===2){if(!gift[trip.to]){gift[trip.to]=true;items.add('g'+trip.to)}back=d+1;trip=null;trips++;last=d-open0+1;if(last<=90)m3++;
        if(allTold===null&&told[0].size+told[1].size===18)allTold=d-open0+1}
      continue}
    const left=k=>(k===0&&w===8||k===1&&w===2)?0:[...items].filter(i=>!told[k].has(i)&&i!=='g'+k).length;
    const to=left(0)>=left(1)?0:1;
    if(d-back>=rest&&items.size>=2&&left(to)>=1){trip={to,n:0};firstTrip??=d-open0+1;away++;continue}
    if(plain&&!items.has(w)&&rnd()<hit){items.add(w);firstItem??=d-open0+1}
  }
  return{last,m3,trips,firstItem,firstTrip,allTold,items:items.size,wks:1,choice:choice.length?choice.reduce((x,y)=>x+y,0)/choice.length:0,only1:choice.filter(x=>x<=1).length/(choice.length||1),cards}}
for(const rest of[7,14])for(const hit of[.4]){console.log(`歇 ${rest} 天，瞄準一次中 ${hit}`);
 console.table(Object.fromEntries(Object.entries(people).map(([k,p])=>{const r=Array.from({length:200},()=>run(p,hit,rest));const m=f=>med(r.map(f).map(x=>x??999));
 return[k,{第一樣東西:m(x=>x.firstItem),第一趟:m(x=>x.firstTrip),一年幾趟:m(x=>x.trips),一年收到幾樣:m(x=>x.items),平均幾樣可選:m(x=>x.choice).toFixed(1),'沒得選或只有1樣':Math.round(100*med(r.map(x=>x.only1)))+'%',講完故事在第幾天:m(x=>x.allTold),前90天幾趟:m(x=>x.m3)}]})))}
