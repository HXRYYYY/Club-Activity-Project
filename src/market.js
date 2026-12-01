export const instruments=[{symbol:'RELIANCE',name:'Reliance Industries',price:1428.35,change:1.42,sector:'Energy'},{symbol:'TCS',name:'Tata Consultancy Services',price:3921.8,change:.86,sector:'Technology'},{symbol:'HDFCBANK',name:'HDFC Bank',price:1724.5,change:-.38,sector:'Banking'},{symbol:'INFY',name:'Infosys Limited',price:1846.2,change:2.16,sector:'Technology'},{symbol:'ICICIBANK',name:'ICICI Bank',price:1280.75,change:.73,sector:'Banking'},{symbol:'TATAMOTORS',name:'Tata Motors',price:962.3,change:-1.12,sector:'Automotive'},{symbol:'ITC',name:'ITC Limited',price:438.65,change:.24,sector:'Consumer'},{symbol:'SBIN',name:'State Bank of India',price:821.4,change:1.05,sector:'Banking'},{symbol:'BHARTIARTL',name:'Bharti Airtel',price:1682.9,change:.58,sector:'Telecom'},{symbol:'LT',name:'Larsen & Toubro',price:3486,change:-.22,sector:'Infrastructure'},{symbol:'NIFTYBEES',name:'Nippon India ETF Nifty 50',price:286.35,change:.67,sector:'ETF'},{symbol:'GOLDBEES',name:'Nippon India ETF Gold BeES',price:64.72,change:.31,sector:'ETF'}];

export const simulatedYearSeconds=240;
export const competitionSeconds=45*60;
const tau=Math.PI*2;
const category=symbol=>symbol==='GOLDBEES'?'gold':['HDFCBANK','ICICIBANK','SBIN'].includes(symbol)?'banking':['ITC','TATAMOTORS'].includes(symbol)?'consumer':symbol==='LT'?'infrastructure':symbol==='RELIANCE'?'energy':['TCS','INFY'].includes(symbol)?'technology':symbol==='BHARTIARTL'?'telecom':'broad';
const circularDistance=(phase,center)=>{const d=Math.abs(phase-center);return Math.min(d,1-d)};
const gaussian=(phase,center,width=.04)=>Math.exp(-.5*(circularDistance(phase,center)/width)**2);
const wave=(symbol,phase)=>{
 const chars=[...symbol].reduce((sum,ch)=>sum+ch.charCodeAt(0),0),offset=(chars*.017453292519943295)%tau,group=category(symbol);
 const volatility=group==='gold'?.075:group==='banking'?.05:group==='consumer'?.052:group==='technology'?.058:group==='infrastructure'?.045:group==='energy'?.052:group==='telecom'?.038:.035;
 const budget=gaussian(phase,.10),monsoon=gaussian(phase,.29),rateCut=gaussian(phase,.52),oilShock=gaussian(phase,.72),festival=gaussian(phase,.90);
 const macro=.010*Math.sin(tau*phase+offset)+.004*Math.sin(2*tau*phase+offset*.5);
 const budgetEffect=budget*(group==='infrastructure'?.020:group==='banking'?.009:.003);
 const monsoonEffect=monsoon*(group==='consumer'?.014:group==='energy'?.006:group==='banking'?.004:.002);
 const rateEffect=rateCut*(group==='banking'?.014:group==='gold'?.004:group==='technology'?.003:.001);
 const riskEffect=oilShock*(group==='gold'?.023:group==='energy'?.006:group==='banking'?- .013:group==='technology'?- .014:-.010);
 const festivalEffect=festival*(group==='consumer'?.016:group==='banking'?.004:.002);
 return volatility*(.65*Math.sin(tau*phase+offset)+.35*Math.sin(2*tau*phase+offset*.5))+macro+budgetEffect+monsoonEffect+rateEffect+riskEffect+festivalEffect;
};
export const simulatedPrice=(stock,phase)=>{
 const p=((phase%1)+1)%1,base=wave(stock.symbol,0),current=wave(stock.symbol,p);
 return Number((stock.price*Math.exp(current-base)).toFixed(4));
};
export const marketAtPhase=(stocks,phase)=>stocks.map(stock=>{
 const price=simulatedPrice(stock,phase),prior=simulatedPrice(stock,phase-1/365);
 return {...stock,price,change:Number(((price/prior-1)*100).toFixed(3))};
});
export const scenarioAtPhase=phase=>{
 const p=((phase%1)+1)%1;
 if(p<.19)return 'Union Budget & infrastructure orders';
 if(p<.39)return 'Monsoon outlook & rural demand';
 if(p<.61)return 'RBI policy and interest-rate outlook';
 if(p<.82)return 'Global risk-off and oil-price pressure';
 return 'Festive demand and quarterly earnings';
};
export const history=Array.from({length:28},(_,i)=>({day:`${i+1}`,value:Math.round((1220+i*5.4+Math.sin(i*.62)*34+Math.cos(i*.21)*19)*100)/100}));
export const money=n=>new Intl.NumberFormat('en-IN',{style:'currency',currency:'INR',maximumFractionDigits:2}).format(n);

