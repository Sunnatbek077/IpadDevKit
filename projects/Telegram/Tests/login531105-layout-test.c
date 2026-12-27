#include "../App/TG105LoginLayout.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    double widths[]={320,390,600,768,1024},heights[]={258,400,704,948};
    for(unsigned i=0;i<5;i++)for(unsigned j=0;j<4;j++)for(int both=0;both<2;both++){
        double w=widths[i],h=heights[j];TG105LoginGeometry g=TG105LoginMeasure(w,h,both);
        assert(g.x>=16&&g.width>=288&&g.x+g.width<=w-16&&g.y>=18);
        assert(g.contentHeight>=h&&g.contentHeight>=g.y+398+18);
        if(both){assert(g.qx>=16&&g.qx+g.width<=w-16);
            if(g.wide){assert(g.qx>=g.x+g.width+18&&g.qy==g.y);}
            else{assert(g.qx==g.x&&g.qy>=g.y+398+18);}
            assert(g.contentHeight>=g.qy+398+18);}
    }
    puts("login531105-layout-test PASS (40 viewport/mode cases)");return 0;
}
