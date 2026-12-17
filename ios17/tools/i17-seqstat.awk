{k=substr($3,1,1); s=$4; for(i=1;i<=length(s);i++){c=substr(s,i,1); if(c=="."||c=="+")continue; v=index("0123456789abcdefghijklmnopqrstuvwxyz",c)-1; if(v>28)continue; n[k]++; t[k]+=v; if(v>13)late[k]++}}
END{for(k in n)printf "%s frames %d mean %.2f ms -> %.1f fps, over 13 ms %d (%.1f%%)\n",k,n[k],t[k]/n[k],1000*n[k]/t[k],late[k],100*late[k]/n[k]}
