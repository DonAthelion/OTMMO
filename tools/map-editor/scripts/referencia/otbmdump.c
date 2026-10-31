// Vuelca un OTBM (Canary) a registros fijos: tiles.bin + extra.tsv + towns.tsv
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#define NMAX 14
typedef struct __attribute__((packed)) { uint16_t x, y; uint8_t z, n; uint16_t ntot; uint32_t flags, house; uint16_t it[NMAX]; } Rec;
static uint8_t *d; static size_t L, p;
static FILE *ft, *fe, *fw;
static int peek(){ return p<L? d[p] : -1; }
static int u8(){ int b=d[p++]; if(b==0xFD) b=d[p++]; return b; }
static uint16_t u16(){ int a=u8(), b=u8(); return a|(b<<8); }
static uint32_t u32(){ uint32_t a=u16(), b=u16(); return a|(b<<16); }
static int atdata(){ int c=peek(); return c!=0xFE && c!=0xFF && c!=-1; }
static void skipdata(){ while(atdata()) u8(); }
static void readstr(char*buf,int max){ int n=u16(); int i; for(i=0;i<n;i++){ int c=u8(); if(i<max-1){ buf[i]=(c=='\t'||c=='\n'||c=='\r')?' ':c; } } buf[n<max-1?n:max-1]=0; }
static void skipnode(){ // at FE
  p++; // FE
  if(peek()==0xFD) p++; p++; // type
  skipdata();
  while(peek()==0xFE) skipnode();
  if(peek()!=0xFF){ fprintf(stderr,"bad end at %zu\n",p); exit(1);} p++;
}
static void item(int x,int y,int z,int idx, uint16_t *id){ // after type byte of item node
  *id=u16();
  int aid=0,uid=0,dep=0,door=0,tx=0,ty=0,tz=0,cnt=0; char text[512]; text[0]=0; char desc[256]; desc[0]=0; int has=0;
  while(atdata()){ size_t g=p; int a=u8();
    if(a==10){dep=u16();has=1;} else if(a==14){door=u8();has=1;} else if(a==8){tx=u16();ty=u16();tz=u8();has=1;}
    else if(a==15){cnt=u8();} else if(a==22){cnt=u16();} else if(a==4){aid=u16();has=1;} else if(a==5){uid=u16();has=1;}
    else if(a==6){readstr(text,512);has=1;} else if(a==7){readstr(desc,256);has=1;}
    else { p=g; skipdata(); break; } }
  int nch=0; while(peek()==0xFE){ skipnode(); nch++; }
  if(has || nch) fprintf(fe,"%d\t%d\t%d\t%d\t%u\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%s\t%s\n",x,y,z,idx,*id,aid,uid,dep,door,tx,ty,tz,cnt,nch,text,desc);
}
int main(int argc,char**argv){
  FILE*f=fopen(argv[1],"rb"); fseek(f,0,SEEK_END); L=ftell(f); fseek(f,0,SEEK_SET); d=malloc(L); fread(d,1,L,f); fclose(f);
  char fn[1024]; sprintf(fn,"%s/tiles.bin",argv[2]); ft=fopen(fn,"wb"); sprintf(fn,"%s/extra.tsv",argv[2]); fe=fopen(fn,"w"); sprintf(fn,"%s/towns.tsv",argv[2]); fw=fopen(fn,"w");
  p=4; if(d[p]!=0xFE) return 1; p++; u8(); uint32_t ver=u32(); int w=u16(), h=u16(); u32(); u32(); fprintf(stderr,"ver %u %dx%d\n",ver,w,h);
  if(d[p]!=0xFE) return 2; p++; int t=u8(); if(t!=2) return 3; // MAP_DATA
  while(atdata()){ int a=u8(); char s[512]; readstr(s,512); fprintf(fw,"#attr %d %s\n",a,s); }
  long ntiles=0;
  while(peek()==0xFE){ p++; int nt=u8();
    if(nt==4){ int bx=u16(), by=u16(), bz=u8(); skipdata();
      while(peek()==0xFE){ p++; int tt=u8();
        if(tt!=5 && tt!=14){ fprintf(stderr,"tile type %d\n",tt); exit(1);} 
        Rec r; memset(&r,0,sizeof r); r.x=bx+u8(); r.y=by+u8(); r.z=bz; if(tt==14) r.house=u32();
        while(atdata()){ size_t g=p; int a=u8(); if(a==3) r.flags=u32(); else if(a==9){ uint16_t id=u16(); if(r.ntot<NMAX) r.it[r.n++]=id; r.ntot++; } else { p=g; skipdata(); break; } }
        while(peek()==0xFE){ p++; int it=u8();
          if(it==6){ uint16_t id; item(r.x,r.y,r.z,r.ntot,&id); if(r.n<NMAX) r.it[r.n++]=id; r.ntot++; }
          else if(it==19){ int nz=u16(); fprintf(fe,"%d\t%d\t%d\t-1\tZONE",r.x,r.y,r.z); for(int k=0;k<nz;k++) fprintf(fe,"\t%d",u16()); fprintf(fe,"\n"); skipdata(); }
          else { skipdata(); while(peek()==0xFE) skipnode(); }
          if(peek()!=0xFF){fprintf(stderr,"bad item end %zu\n",p); exit(1);} p++; }
        if(peek()!=0xFF){fprintf(stderr,"bad tile end %zu\n",p); exit(1);} p++;
        fwrite(&r,sizeof r,1,ft); ntiles++; }
      if(peek()!=0xFF){fprintf(stderr,"bad area end %zu\n",p); exit(1);} p++; }
    else if(nt==12){ while(peek()==0xFE){ p++; u8(); uint32_t id=u32(); char s[256]; readstr(s,256); int x=u16(),y=u16(),z=u8(); fprintf(fw,"town\t%u\t%s\t%d\t%d\t%d\n",id,s,x,y,z); skipdata(); p++; } p++; }
    else if(nt==15){ while(peek()==0xFE){ p++; u8(); char s[256]; readstr(s,256); int x=u16(),y=u16(),z=u8(); fprintf(fw,"wp\t%s\t%d\t%d\t%d\n",s,x,y,z); skipdata(); p++; } p++; }
    else { fprintf(stderr,"node %d skipped\n",nt); skipdata(); while(peek()==0xFE) skipnode(); p++; }
  }
  fprintf(stderr,"tiles %ld, end at %zu of %zu\n",ntiles,p,L);
  fclose(ft); fclose(fe); fclose(fw); return 0; }
