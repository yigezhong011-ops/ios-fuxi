# 同一下标的 F(等GPU) 与 L(上屏间隔)/V(提交间隔) 的关系。用法: grep -aoE "fuxi seq [VFL][0-2] \S+" 日志 | awk -f i17-fcorr.awk
function v(c){return c=="+"?36:index("0123456789abcdefghijklmnopqrstuvwxyz",c)-1}
function flush(  k,i,f,l,w,b,p){for(k=0;k<3;k++){if(!(("F" k) in S)||!(("L" k) in S)||!(("V" k) in S))continue;p=-1
 for(i=1;i<=length(S["F" k]);i++){f=substr(S["F" k],i,1);l=substr(S["L" k],i,1);w=substr(S["V" k],i,1);if(f=="."||w=="."){p=-1;continue}
  f=v(f);w=v(w);if(w>=28){p=f;idle++;continue}
  b=f<3?0:f<5?1:f<7?2:3;N[b]++;if(w>=13)VL[b]++;if(l!="."&&v(l)<28){LN[b]++;if(v(l)>=13){LL[b]++;if(w<13)GP[b]++}}p=f}}delete S}
{if($3=="V0"&&("V0" in S))flush();S[$3]=$4}
END{flush();split("0-2 3-4 5-6 7+",n," ");for(b=0;b<4;b++)if(N[b])printf "F %-4s ms: %5d 帧 | 提交晚 %5.1f%% | 上屏晚 %5.1f%% (其中提交不晚 %d 帧)\n",n[b+1],N[b],100*VL[b]/N[b],LN[b]?100*LL[b]/LN[b]:0,GP[b]}
