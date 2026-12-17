# V(提交间隔) 的结构：连续>=4 个 15-18ms = 60Hz 节奏段；短+长成对(和约16-17或24-26) = 步调抖动；其余 13-31 = 单独掉帧
function v(c){return c=="+"?36:index("0123456789abcdefghijklmnopqrstuvwxyz",c)-1}
{n=0;for(i=1;i<=length($4);i++){c=substr($4,i,1);if(c!=".")a[++n]=v(c)}
 for(i=1;i<=n;i++)u[i]=0
 for(i=1;i<=n;i++){j=i;while(j<=n&&a[j]>=15&&a[j]<=18)j++;if(j-i>=4){for(k=i;k<j;k++)u[k]=1;i=j}}
 for(i=1;i<=n;i++){if(a[i]>=28){idle++;continue}T++;ms+=a[i];if(u[i]){c60++;continue}if(a[i]>=13){p=(i>1?a[i-1]:99);q=(i<n?a[i+1]:99);if((p+a[i]<=18&&p<7)||(q+a[i]<=18&&q<7))pair++;else if(a[i]<=18)one++;else two++}}}
END{printf "有效 %d 帧；60Hz 整段 %.1f%%；抖动(短长成对) %.1f%%；单独晚一拍 %.1f%%；晚两拍以上 %.1f%%；空闲/30帧 %d\n",T,100*c60/T,100*pair/T,100*one/T,100*two/T,idle}
