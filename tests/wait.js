// Attese basate su una condizione, al posto dei tempi fissi. Usata dai test Playwright e dagli helper di setup.
const until=(p,fn,arg,t)=>{
  if(typeof arg==='number'){t=arg;arg=undefined}
  return p.waitForFunction(fn,arg,{timeout:t||8000});
};
const seen=(p,sel,t=8000)=>p.waitForSelector(sel,{timeout:t,state:'attached'});
module.exports={until,seen};
