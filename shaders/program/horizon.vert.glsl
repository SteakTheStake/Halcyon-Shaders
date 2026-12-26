#include "/lib/settings.glsl"
uniform mat4 gbufferModelViewInverse;
out vec3 distantPoint;
out vec3 distantNormal;
out vec4 distantColor;
out vec2 distantLight;
flat out int distantKind;
void main() {
    vec4 view=gl_ModelViewMatrix*gl_Vertex;
    distantPoint=(gbufferModelViewInverse*view).xyz;
    distantNormal=mat3(gbufferModelViewInverse)*(gl_NormalMatrix*gl_Normal);
    distantColor=gl_Color;
    vec2 lm=gl_MultiTexCoord2.xy;
    distantLight=clamp((lm*(max(lm.x,lm.y)>1.0 ? 1.0/16.0 : 16.0)-0.5)/15.0,0.0,1.0);
    distantKind=0;
    #ifdef DISTANT_HORIZONS
        if(dhMaterialId==DH_BLOCK_WATER) distantKind=101;
        if(dhMaterialId==DH_BLOCK_LEAVES) distantKind=105;
        if(dhMaterialId==DH_BLOCK_METAL) distantKind=107;
        if(dhMaterialId==DH_BLOCK_ILLUMINATED) distantKind=104;
        if(dhMaterialId==DH_BLOCK_LAVA) distantKind=102;
    #endif
    gl_Position=gl_ProjectionMatrix*view;
}
