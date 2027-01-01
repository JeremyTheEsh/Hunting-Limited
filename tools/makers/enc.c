#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define QOA_IMPLEMENTATION
#define QOA_NO_STDIO
#include "qoa.h"
#ifdef _WIN32          // Windows would otherwise change line-end bytes inside the sounds
#include <io.h>
#include <fcntl.h>
#endif
// stdin: repeated [int32 frames][int16 stereo...] ; stdout: repeated [int32 bytes][qoa]
int main(){ int n;
#ifdef _WIN32
 _setmode(_fileno(stdin),_O_BINARY); _setmode(_fileno(stdout),_O_BINARY);
#endif
 while(fread(&n,4,1,stdin)==1){ short*b=malloc(n*4); fread(b,4,n,stdin); qoa_desc q; memset(&q,0,sizeof q); q.samplerate=32000;q.channels=2;q.samples=n; unsigned len; void*o=qoa_encode(b,&q,&len); fwrite(&len,4,1,stdout); fwrite(o,1,len,stdout); free(o); free(b);} }
