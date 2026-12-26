vec3 hnBlockNormal(float id) {
    int axis=int(id*6.0+0.5);
    return axis==1 ? vec3(1,0,0) : axis==2 ? vec3(-1,0,0)
         : axis==3 ? vec3(0,1,0) : axis==4 ? vec3(0,-1,0)
         : axis==5 ? vec3(0,0,1) : vec3(0,0,-1);
}
