package halcyon.qa;

import net.fabricmc.fabric.api.client.gametest.v1.FabricClientGameTest;
import net.fabricmc.fabric.api.client.gametest.v1.context.*;
import net.fabricmc.fabric.api.client.gametest.v1.screenshot.TestScreenshotOptions;
import java.nio.file.Path;
import java.util.Arrays;
import net.minecraft.class_9779;
import static org.lwjgl.opengl.GL33.*;

public final class NativeScene implements FabricClientGameTest {
    private static void capture(ClientGameTestContext ctx, String name, int ticks) {
        ctx.waitTicks(ticks);
        System.out.println("NATIVE_FRAME " + ctx.takeScreenshot(TestScreenshotOptions.of(name)
                .withDestinationDir(Path.of("frames")).disableCounterPrefix().withSize(1600,900)));
    }

    // Time a series of complete draws of a stationary world, outside PNG
    // capture. This measures GPU timeline intervals, not player frame rate.
    private static void timeView(ClientGameTestContext ctx, String label) {
        ctx.runOnClient(mc -> {
            var win = mc.method_22683();
            var fb = mc.method_1522();
            int w = win.method_4489(), h = win.method_4506();
            int n = 96;
            int[] times = new int[n+1];
            try {
                win.method_35642(2560);
                win.method_35643(1440);
                fb.method_1234(2560,1440);
                // Count a separate untimed draw to detect a driver silently
                // using the non-tessellated program for a mesh comparison.
                if(label.equals("wildflowers") && org.lwjgl.opengl.GL.getCapabilities().GL_ARB_pipeline_statistics_query) {
                    int target=org.lwjgl.opengl.ARBPipelineStatisticsQuery.GL_TESS_EVALUATION_SHADER_INVOCATIONS_ARB;
                    int query=glGenQueries();
                    try {
                        glBeginQuery(target,query);
                        try { mc.field_1773.method_3192(class_9779.field_51955,true); }
                        finally { glEndQuery(target); }
                        System.out.println("NATIVE_TESS_EVALUATIONS "+glGetQueryObjectui64(query,GL_QUERY_RESULT));
                    } finally { glDeleteQueries(query); }
                }
                for (int i=0;i<=n;i++) times[i]=glGenQueries();
                for (int i=-24;i<=n;i++) {
                    if (i>=0) glQueryCounter(times[i],GL_TIMESTAMP);
                    if (i<n) mc.field_1773.method_3192(class_9779.field_51955,true);
                }
                long[] ns = new long[n];
                long prev = glGetQueryObjectui64(times[0],GL_QUERY_RESULT);
                for (int i=1;i<=n;i++) {
                    long end = glGetQueryObjectui64(times[i],GL_QUERY_RESULT);
                    ns[i-1]=end-prev;
                    prev=end;
                }
                Arrays.sort(ns);
                System.out.printf(java.util.Locale.ROOT,
                    "NATIVE_TIMING %s %dx%d chunks=%d n=%d p50=%.3fms p95=%.3fms p99=%.3fms%n",
                    label,fb.field_1482,fb.field_1481,mc.field_1690.method_38521(),n,
                    (ns[47]+ns[48])/2e6,ns[91]/1e6,ns[95]/1e6);
            } finally {
                for (int q : times) if (q!=0) glDeleteQueries(q);
                win.method_35642(w);
                win.method_35643(h);
                fb.method_1234(w,h);
            }
        });
    }

    // The Fabric helper checks a square, including distant corner chunks
    // outside the server's circular delivery area. Require the inner disk.
    private static void ready(ClientGameTestContext ctx,int cx,int cz) {
        int elapsed=ctx.waitFor(mc -> {
            if (mc.field_1687 == null) return false;
            int r=mc.field_1690.method_38521()-1;
            for(int z=-r; z<=r; z++) for(int x=-r; x<=r; x++) {
                if(x*x+z*z>r*r) continue;
                if(mc.field_1687.method_8402(cx+x,cz+z,
                        net.minecraft.class_2806.field_12803,false)==null) return false;
            }
            return true;
        },2400);
        System.out.println("NATIVE loaded inner disk after "+elapsed+" ticks");
    }

    // Place the pier only after all the timed views have finished. The three
    // stills hold framing fixed while the sky and the lighting change.
    private static void pier(ClientGameTestContext ctx, TestServerContext server) {
        String[] shore = {
            "fill 3 136 3 12 136 5 spruce_planks",
            "fill 3 133 3 3 137 3 spruce_log",
            "fill 3 133 5 3 137 5 spruce_log",
            "setblock 3 138 3 lantern",
            "fill -6 136 1 -3 136 2 moss_block",
            "fill -9 136 1 -7 136 1 moss_block",
            "fill -5 137 0 -5 143 0 oak_log",
            "fill -7 140 -2 -3 142 2 oak_leaves[persistent=true] replace air",
            "fill -6 143 -1 -4 144 1 oak_leaves[persistent=true] replace air",
            "fill -7 137 0 -6 137 1 oak_leaves[persistent=true]",
            "setblock -4 137 1 short_grass",
            "setblock -5 137 2 fern",
            "setblock -6 137 2 lantern",
            "setblock -8 138 8 lantern",
            "setblock -9 138 8 fern",
            "setblock -10 138 8 poppy",
            "fill -11 137 12 -8 137 13 oak_leaves[persistent=true]",
            "fill -12 137 12 -10 138 14 oak_leaves[persistent=true]",
            "setblock -3 137 8 lily_pad",
            "setblock -2 137 7 lily_pad",
            "setblock -3 137 3 lily_pad"
        };
        for (String cmd : shore) server.runCommand(cmd);
        server.runCommand("tp @a 6.5 137.3 4.5 91 8");
        server.runCommand("time set 11100");
        capture(ctx,"golden",60);
        server.runCommand("time set 6000");
        server.runCommand("weather rain");
        capture(ctx,"rain",125);
        server.runCommand("weather clear");
        server.runCommand("time set 18000");
        capture(ctx,"night",125);
        server.runCommand("time set 6000");
    }


    // Move the isolated spectator, synchronizing both ends of interpolation.
    // Each keyframe gives the tick, player XYZ, yaw and pitch in degrees.
    private static final double[][] ROUTE = {
        {   0, 10.5,137.30,4.50,  90, 24},
        { 160,  4.5,137.20,4.55, 104, 11},
        { 300, -1.0,137.55,4.25, 126, -7},
        { 410, -2.3,136.95,6.40,  68,  7},
        { 500,  1.4,135.36,7.70,   8,  2},
        { 600,  2.8,134.10,10.5, -33, 13},
        { 750,  7.1,133.85,12.5,  48,-25},
        { 860,  7.5,135.15,10.5,  96,-11},
        { 970,  7.8,137.75,8.50, 112, 20},
        {1100,  6.5,137.30,4.50,  91,  8},
        {1200,  6.5,137.30,4.50,  91,  8}
    };

    private static double[] pose(int tick) {
        int i=1;
        while (tick>ROUTE[i][0]) i++;
        double[] a=ROUTE[i-1], b=ROUTE[i];
        double t=(tick-a[0])/(b[0]-a[0]);
        t=t*t*(3-2*t);
        double[] p=new double[5];
        for (int j=0;j<5;j++) p[j]=a[j+1]+(b[j+1]-a[j+1])*t;
        return p;
    }

    private static void checkCamera(net.minecraft.class_310 mc, double[] p) {
        var camera=mc.field_1773.method_19418();
        var eye=camera.method_71156();
        if (Math.abs(eye.field_1352-p[0])>.001 || Math.abs(eye.field_1351-p[1]-1.62)>.01 ||
            Math.abs(eye.field_1350-p[2])>.001 || Math.abs(Math.IEEEremainder(camera.method_19330()-p[3],360))>.001 ||
            Math.abs(camera.method_19329()-p[4])>.001)
            throw new AssertionError("Spectator left route at "+Arrays.toString(p)+" eye="+eye+
                " yaw="+camera.method_19330()+" pitch="+camera.method_19329());
    }

    private static void motion(ClientGameTestContext ctx, TestServerContext server) {
        server.runCommand("weather rain");
        server.runCommand("tp @a 10.5 137.3 4.5 90 24");
        ctx.waitTicks(140);
        int count=1200;
        int[] stamps=new int[count*2];
        int[] size=ctx.computeOnClient(mc -> {
            var win=mc.method_22683();
            int[] original={win.method_4489(),win.method_4506()};
            for (int i=0;i<stamps.length;i++) stamps[i]=glGenQueries();
            win.method_35642(2560);
            win.method_35643(1440);
            mc.method_1522().method_1234(2560,1440);
            return original;
        });
        try {
            ctx.waitTicks(24);
            System.out.println("NATIVE motion starts");
            for (int i=0;i<count;i++) {
                final int index=2*i;
                double[] p=pose(i);
                ctx.waitTick();
                ctx.runOnClient(mc -> {
                    mc.field_1724.method_5808(p[0],p[1],p[2],(float)p[3],(float)p[4]);
                    var fb=mc.method_1522();
                    if (fb.field_1482!=2560 || fb.field_1481!=1440 || mc.field_1690.method_38521()!=8)
                        throw new AssertionError("Unexpected route framebuffer or view distance");
                    // Time only this draw. Simulation, screenshots and presentation
                    // are outside the timestamp pair. Read the queries after travel.
                    glQueryCounter(stamps[index],GL_TIMESTAMP);
                    mc.field_1773.method_3192(class_9779.field_51955,true);
                    glQueryCounter(stamps[index+1],GL_TIMESTAMP);
                    checkCamera(mc,p);
                });
                String label=switch (i) {
                    case 85 -> "deck";
                    case 300 -> "leaves";
                    case 500 -> "surface";
                    case 640 -> "submerged";
                    case 884 -> "rise";
                    case 1100 -> "stop";
                    case 1199 -> "rest";
                    default -> null;
                };
                if (label!=null) {
                    ctx.takeScreenshot(TestScreenshotOptions.of(label).withDestinationDir(Path.of("motion"))
                        .disableCounterPrefix().withSize(1600,900));
                    ctx.runOnClient(mc -> checkCamera(mc,p));
                    System.out.println("NATIVE_POSE "+i+" "+label+" "+Arrays.toString(p));
                }
            }
            long[] ns=ctx.computeOnClient(mc -> {
                long[] elapsed=new long[count];
                for (int j=0;j<count;j++) {
                    long start=glGetQueryObjectui64(stamps[j*2],GL_QUERY_RESULT);
                    elapsed[j]=glGetQueryObjectui64(stamps[j*2+1],GL_QUERY_RESULT)-start;
                }
                return elapsed;
            });
            System.out.println("NATIVE_MOTION_NS "+Arrays.toString(ns));
        } finally {
            ctx.runOnClient(mc -> {
                for (int stamp : stamps) glDeleteQueries(stamp);
                mc.method_22683().method_35642(size[0]);
                mc.method_22683().method_35643(size[1]);
                mc.method_1522().method_1234(size[0],size[1]);
            });
        }
        server.runCommand("weather clear");
        ctx.waitTicks(125);
    }

    private static void buildPond(TestServerContext server) {
        String[] pond = {
            "fill -16 130 -5 16 136 32 stone",
            "fill -15 136 -4 15 136 31 grass_block",
            "fill -13 133 -3 13 136 25 sand",
            "fill -12 134 -2 12 136 24 water",
            "fill -12 134 -2 -4 135 24 gravel",
            "fill 0 132 0 11 133 23 water",
            "fill -14 136 -3 13 136 0 grass_block",
            "fill -14 136 24 14 136 32 grass_block",
            "fill -14 136 -2 -12 136 23 grass_block",
            "fill 12 136 -2 14 136 23 grass_block",
            "fill 7 137 17 12 142 20 stone",
            "fill 7 143 15 12 143 20 stone",
            "fill -1 137 18 6 142 20 stone",
            "fill 1 142 17 2 142 17 water",
            "fill 9 142 16 10 142 16 water",
            "fill -10 137 8 -8 137 10 grass_block",
            "fill -10 136 8 -8 136 10 dirt",
            "fill -9 138 9 -9 143 9 oak_log",
            "fill -11 141 7 -7 143 11 oak_leaves[persistent=true] replace air",
            "fill -10 144 8 -8 144 10 oak_leaves[persistent=true]",
            "setblock -5 137 7 lily_pad",
            "setblock -7 137 6 lily_pad",
            "fill 5 136 4 6 136 6 ice",
            "fill -6 111 0 6 119 20 stone",
            "fill -5 112 1 5 118 19 air",
            "fill -5 112 1 5 113 19 sand",
            "fill -4 113 4 4 113 18 water",
            "setblock -4 114 3 lantern",
            "setblock 4 114 19 lantern",
            "fill -5 114 10 -5 115 12 lava"
        };
        for(String cmd : pond) server.runCommand(cmd);
    }

    private static void waterStudy(ClientGameTestContext ctx, TestServerContext server) {
        server.runCommand("tp @a 0.5 139 0.5 0 16");
        ctx.waitTicks(60);
        ready(ctx,0,0);
        server.runCommand("weather clear");
        server.runCommand("time set 6000");
        buildPond(server);
        capture(ctx,"pool",125);
        server.runCommand("tp @a -6.5 137.5 1.0 15 34");
        capture(ctx,"shallows",25);
        server.runCommand("tp @a 6.5 137 11.5 0 0");
        capture(ctx,"falls",35);
        server.runCommand("tp @a 2 134 10.5 0 0");
        capture(ctx,"dive",45);
        server.runCommand("weather rain");
        server.runCommand("tp @a 3.5 136.9 13.5 23 29");
        capture(ctx,"spray",115);

        // Separate chambers at negative coordinates. Viewed overhead with
        // north up, the four quadrants flow +Z, -Z, +X, -X in reading order.
        String[] chambers = {
            "weather clear","time set 7800",
            "fill -25 155 -25 -9 157 -9 sandstone",
            "fill -24 156 -24 -18 157 -18 air",
            "fill -16 156 -24 -10 157 -18 air",
            "fill -24 156 -16 -18 157 -10 air",
            "fill -16 156 -16 -10 157 -10 air",
            "fill -24 156 -24 -18 156 -24 water",
            "fill -16 156 -18 -10 156 -18 water",
            "fill -24 156 -16 -24 156 -10 water",
            "fill -10 156 -16 -10 156 -10 water",
            // A still pool below the slopes checks that the map retains Y.
            "fill -25 149 -25 -9 150 -9 sandstone",
            "fill -24 150 -24 -10 150 -10 water",
            "setblock -20 149 -20 soul_sand",
            "setblock -14 149 -20 magma_block",
            "tp @a -16.5 169 -16.5 180 90"
        };
        for (String cmd : chambers) server.runCommand(cmd);
        capture(ctx,"slopes",115);
        server.runCommand("tp @a -16.5 152.5 -14.5 180 47");
        capture(ctx,"isolated",26);
        channel(ctx,server);
    }

    // Independent flume above the timed scenes. Same source, removable obstacle.
    private static void channel(ClientGameTestContext ctx, TestServerContext server) {
        String[] commands = {
            "weather clear","time set 7800",
            "fill -6 155 -1 6 157 10 sandstone hollow",
            "fill -5 156 0 5 157 9 air",
            "fill -5 156 0 5 156 0 water",
            "fill 0 156 3 0 157 4 stripped_spruce_log",
            "setblock 0 158 3 lantern",
            "tp @a 0.5 165 5 0 90"
        };
        for (String cmd : commands) server.runCommand(cmd);
        capture(ctx,"channel",110);
        server.runCommand("tp @a 3.5 157.5 9 155 26");
        capture(ctx,"current",30);
        server.runCommand("tp @a 0.5 165 5 90 90");
        capture(ctx,"channelWest",20);
        server.runCommand("tp @a 0.5 165 5 180 90");
        capture(ctx,"channelNorth",20);
        server.runCommand("tp @a 0.5 165 5 -90 90");
        capture(ctx,"channelEast",20);
        if (Boolean.getBoolean("hn.waterStudy")) {
            server.runCommand("tp @a 2.7 155.95 6.1 136 25");
            capture(ctx,"gap",24);
            server.runCommand("fill 0 156 3 0 158 4 air");
            server.runCommand("tp @a 0.5 165 5 0 90");
            capture(ctx,"postRemoved",85);
        }
        server.runCommand("fill -5 156 3 5 157 3 stone_bricks");
        server.runCommand("tp @a 0.5 165 5 0 90");
        capture(ctx,"dam",110);
    }

    private static void sunlight(ClientGameTestContext ctx, TestServerContext server) {
        String[] commands = {
            "weather clear","time set 8200",
            "fill 16 151 9 37 151 28 light_gray_concrete",
            "fill 21 152 16 21 155 16 stripped_spruce_log",
            "fill 29 152 16 29 159 16 stripped_spruce_log",
            "fill 21 155 14 29 155 18 dark_oak_planks",
            "fill 25 152 23 25 157 23 stone_bricks",
            "fill 23 156 22 27 158 24 oak_leaves[persistent=true]",
            "tp @a 28.5 160 26 177 37"
        };
        for (String cmd : commands) server.runCommand(cmd);
        capture(ctx,"penumbra",90);
        server.runCommand("tp @a 31.5 153.6 25 150 14");
        capture(ctx,"penumbraLow",25);
    }

    private static void lightStudy(ClientGameTestContext ctx, TestServerContext server) {
        server.runCommand("tp @a 8 160 16");
        ctx.waitTicks(65);
        ready(ctx,0,1);
        sunlight(ctx,server);
        server.runCommand("time set 10600");
        server.runCommand("tp @a 27 162 28 178 41");
        capture(ctx,"sunsetShadow",50);
        lamplight(ctx,server);
        // One emitter, six small openings and a solid control in the same room.
        String[] fixture = {
            "fill -7 169 9 7 183 23 light_gray_concrete hollow",
            "fill -2 174 14 2 178 18 deepslate hollow",
            "setblock 0 176 16 glowstone",
            "tp @a 5.5 180 11.5 46 29"
        };
        for (String cmd : fixture) server.runCommand(cmd);
        capture(ctx,"sealedLamp",55);
        for (int axis=0;axis<3;axis++) for(int sign : new int[]{-2,2}) {
            int[] block={0,176,16};
            block[axis]+=sign;
            server.runCommand("setblock "+block[0]+" "+block[1]+" "+block[2]+" air");
        }
        capture(ctx,"apertures",55);
        server.runCommand("tp @a -4.5 172 21.5 -134 -21");
        capture(ctx,"aperturesReverse",35);
    }

    private static void metal(ClientGameTestContext ctx, TestServerContext server) {
        // The full route arrives from the distant coast. Load both sides
        // of the fixture before the first fill crosses x=0.
        server.runCommand("tp @a 0 157 42");
        ctx.waitTicks(65);
        ready(ctx,0,2);
        server.runCommand("weather clear");
        server.runCommand("time set 7600");
        server.runCommand("fill -7 153 35 7 153 48 iron_block");
        server.runCommand("fill -7 153 35 -2 153 48 polished_andesite");
        server.runCommand("fill -1 153 35 1 153 48 gold_block");
        server.runCommand("fill -5 154 46 5 158 46 red_concrete");
        server.runCommand("fill -5 155 45 -3 158 45 ochre_froglight");
        server.runCommand("fill 2 154 41 2 157 41 stripped_spruce_log");
        server.runCommand("tp @a 2.5 155.5 36.5 0 19");
        capture(ctx,"metalReflection",65);
        server.runCommand("tp @a 6.7 154.1 40.5 38 8");
        capture(ctx,"metalGrazing",30);
        server.runCommand("fill -6 153 38 -2 153 44 stone");
        server.runCommand("fill -6 152 38 -2 152 44 stone");
        server.runCommand("fill -5 153 39 -3 153 43 air");
        server.runCommand("weather rain");
        server.runCommand("tp @a -4.4 154.4 36.5 0 13");
        capture(ctx,"wetStone",104);
        server.runCommand("weather clear");
    }

    private static void outlook(ClientGameTestContext ctx, TestServerContext server) {
        server.runCommand("weather clear");
        server.runCommand("time set 11600");
        server.runCommand("tp @a -10.5 137.13 10.5 -90 2");
        capture(ctx,"waterline",50);
        server.runCommand("tp @a 11.5 137.04 8.5 90 0");
        capture(ctx,"waterEdge",38);
        server.runCommand("tp @a 166.5 77.8 157.5 90 0");
        server.runCommand("time set 23200");
        capture(ctx,"coastalDawn",55);
    }

    private static void lamplight(ClientGameTestContext ctx, TestServerContext server) {
        String[] commands = {
            "fill -9 159 14 9 166 30 stone_bricks hollow",
            "fill -8 160 15 8 165 29 air",
            "fill -5 160 21 -5 162 21 polished_andesite",
            "fill 4 160 21 4 162 21 polished_andesite",
            "setblock -5 160 23 lantern",
            "setblock 4 160 23 soul_lantern",
            "time set 18000",
            "tp @a 0.5 165 15.5 0 31"
        };
        for (String cmd : commands) server.runCommand(cmd);
        capture(ctx,"lamps",90);
        server.runCommand("tp @a -6.5 161.5 24.5 -170 13");
        capture(ctx,"lampTurn",25);
        server.runCommand("setblock -5 160 23 air");
        server.runCommand("tp @a 0.5 165 15.5 0 31");
        capture(ctx,"lampRemoved",50);
    }

    private static void ice(ClientGameTestContext ctx, TestServerContext server) {
        // Face south into a shallow snow court. Fixtures sit five blocks
        // behind the clear face, beyond their ice-melting radius.
        String[] blocks={
            "fill -1 136 24 12 136 34 snow_block",
            "fill -1 137 33 12 140 33 spruce_planks",
            "fill 2 137 32 2 140 32 spruce_log",
            "fill 7 137 32 7 140 32 spruce_log",
            "setblock 4 137 32 spruce_planks",
            "setblock 4 138 32 lantern",
            "setblock 8 137 32 lantern",
            "fill 5 137 30 6 139 30 spruce_leaves[persistent=true]",
            "fill 1 137 27 2 140 27 blue_ice",
            "fill 3 137 27 6 140 27 ice",
            "fill 7 137 27 7 140 27 packed_ice",
            "fill 8 137 27 8 140 27 glass",
            "fill 9 137 27 10 140 27 ice",
            "fill 3 137 25 3 138 25 spruce_fence",
            "setblock 7 137 25 spruce_leaves[persistent=true]"
        };
        for (String block : blocks) server.runCommand(block);
        server.runCommand("time set 10900");
        server.runCommand("tp @a 5.5 137.0 22.5 0 1");
        capture(ctx,"ice",70);
        server.runCommand("time set 6000");
    }

    // Keep the same render target across successive frames so time-dependent
    // effects can settle uninterrupted.
    private static void fixedFrame(ClientGameTestContext ctx, String name, int ticks) {
        ctx.waitTicks(ticks);
        System.out.println("NATIVE_FRAME " + ctx.takeScreenshot(TestScreenshotOptions.of(name)
                .withDestinationDir(Path.of("frames")).disableCounterPrefix()));
    }

    private static void oceanFrame(ClientGameTestContext ctx, String name, int ticks) {
        fixedFrame(ctx,name,ticks);
        if (!Boolean.getBoolean("hn.oceanReel")) return;
        int shot = switch (name) {
            case "ocean" -> 0;
            case "oceanTop" -> 1;
            case "storm" -> 2;
            case "stormLow" -> 3;
            default -> -1;
        };
        if (shot < 0) return;
        // PNG compression on the test thread stalls the simulation and
        // advances the wall-clock wave phases by several ticks per image.
        // Read the live color buffer once per tick and encode off-thread.
        try (var writers=java.util.concurrent.Executors.newFixedThreadPool(4)) {
            var saved=new java.util.concurrent.atomic.AtomicInteger();
            var failure=new java.util.concurrent.atomic.AtomicReference<Exception>();
            for (int i=0; i<60; ++i) {
                ctx.waitTick();
                String label=String.format(java.util.Locale.ROOT,"surf%04d",shot*60+i);
                ctx.runOnClient(mc -> {
                    var fb=mc.method_1522();
                    if(fb.field_1482!=1600 || fb.field_1481!=900) throw new AssertionError("Reel target resized");
                    System.out.println("NATIVE_REEL " + label + " " + System.nanoTime());
                    net.minecraft.class_318.method_1663(fb,image -> writers.submit(() -> {
                        try(image) {
                            image.method_4314(Path.of("reel",label+".png"));
                        } catch(Exception ex) {
                            failure.compareAndSet(null,ex);
                        } finally {
                            saved.incrementAndGet();
                        }
                    }));
                });
            }
            for(int i=0; saved.get()<60 && i<180; i++) ctx.waitTick();
            if(failure.get()!=null) throw new AssertionError(failure.get());
            if(saved.get()!=60) throw new AssertionError("Incomplete ocean sequence");
        }
    }

    private static void fixedTarget(ClientGameTestContext ctx) {
        ctx.runOnClient(mc -> {
            var win=mc.method_22683();
            win.method_35642(1600);
            win.method_35643(900);
            mc.method_1522().method_1234(1600,900);
        });
    }

    // Each leg stays inside a preloaded disk. The scenery and the biome
    // boundaries are generated by seed 1, with no terrain or biome edits.
    private static void flightLeg(ClientGameTestContext ctx, TestServerContext server,
                                  String leg, double[] from, double[] to) {
        boolean chart=Boolean.getBoolean("hn.flightChart");
        server.runCommand("tp @a "+from[0]+" "+from[1]+" "+from[2]+" "+from[3]+" "+from[4]);
        ctx.waitTicks(60);
        ready(ctx,(int)Math.floor(from[0]/16),(int)Math.floor(from[2]/16));
        long settle=System.nanoTime();
        ctx.waitFor(mc -> System.nanoTime()-settle>=6_000_000_000L,1200);
        int count=241;
        String[] rows=new String[count];
        var pending=new java.util.concurrent.atomic.AtomicInteger();
        var failure=new java.util.concurrent.atomic.AtomicReference<Exception>();
        try (var writer=java.util.concurrent.Executors.newSingleThreadExecutor()) {
            long start=System.nanoTime();
            for(int i=0;i<count;i++) {
                final int tick=i;
                double t=tick/240.0;
                double u=t*t*(3.0-2.0*t);
                double[] p=new double[5];
                for(int j=0;j<p.length;j++) p[j]=from[j]+u*(to[j]-from[j]);
                ctx.waitTick();
                ctx.runOnClient(mc -> {
                    var fb=mc.method_1522();
                    if(fb.field_1482!=1600 || fb.field_1481!=900 || mc.field_1690.method_38521()!=8)
                        throw new AssertionError("Unexpected flight render target or chunk radius");
                    int x=(int)Math.floor(p[0]), y=(int)Math.floor(p[1]), z=(int)Math.floor(p[2]);
                    var w=mc.field_1687;
                    if(w.method_8402(x>>4,z>>4,net.minecraft.class_2806.field_12803,false)==null ||
                       w.method_8624(net.minecraft.class_2902.class_2903.field_13202,x,z)>y)
                        throw new AssertionError("Unloaded or obstructed flight at "+Arrays.toString(p));
                    var key=w.method_23753(new net.minecraft.class_2338(x,y,z)).method_40230().orElseThrow();
                    String biome=key.method_29177().toString().split(":")[1];
                    mc.field_1724.method_5808(p[0],p[1],p[2],(float)p[3],(float)p[4]);
                    mc.field_1773.method_3192(class_9779.field_51955,true);
                    checkCamera(mc,p);
                    long ms=(System.nanoTime()-start)/1_000_000L;
                    String prefix="NATIVE_FLIGHT "+leg+" "+tick+" "+ms+" "+biome+" ["+Arrays.toString(p)+",";
                    if (!chart && tick%60!=0) {
                        rows[tick]=prefix+"[],[]]";
                        return;
                    }
                    pending.incrementAndGet();
                    net.minecraft.class_318.method_1663(fb,image -> writer.submit(() -> {
                        try(image) {
                            int[] raw=new int[6], eased=new int[6];
                            if(chart) for(int j=0;j<6;j++) {
                                int cx=(2*j+1)*1600/12;
                                raw[j]=image.method_61940(cx,225)&255;
                                eased[j]=image.method_61940(cx,675)&255;
                            }
                            if(tick%60==0) image.method_4314(Path.of("frames",leg+tick+".png"));
                            rows[tick]=prefix+Arrays.toString(raw)+","+Arrays.toString(eased)+"]";
                        } catch(Exception ex) {
                            failure.compareAndSet(null,ex);
                        } finally {
                            pending.decrementAndGet();
                        }
                    }));
                });
            }
            ctx.waitFor(mc -> pending.get()==0,240);
            if(failure.get()!=null) throw new AssertionError(failure.get());
        }
        for(String row:rows) System.out.println(row);
    }

    private static void climateFlight(ClientGameTestContext ctx, TestServerContext server) {
        fixedTarget(ctx);
        for(String cmd:new String[]{"gamerule minecraft:advance_time false",
                "gamerule minecraft:advance_weather false","weather clear","time set 10400"})
            server.runCommand(cmd);
        flightLeg(ctx,server,"ridge",new double[]{-19.5,128,-1869.5,153,12},
                                    new double[]{-15.5,140,-1945.5,103,8});
        flightLeg(ctx,server,"coast",new double[]{-77.5,87,-2017.5,-153,20},
                                    new double[]{-37.5,64.2,-2095.5,-178,4});
    }

    private static void climateClimb(ClientGameTestContext ctx, TestServerContext server) {
        // Keep the centre ray on a vertical gauge at z=80 at every height.
        // Only the biome volume containing the spectator needs to change.
        server.runCommand("tp @a 0.5 66.5 0.5 0 0");
        ctx.waitTicks(60);
        ready(ctx,0,0);
        fixedTarget(ctx);
        for (String cmd : new String[]{
                "gamerule minecraft:advance_time false","gamerule minecraft:advance_weather false",
                "weather clear","time set 6000",
                "fill -49 61 80 50 198 81 stone",
                "fill -40 62 51 -10 148 55 tuff","fill -34 149 52 -15 158 55 andesite",
                "fill -28 159 53 -19 163 55 snow_block",
                "fill 11 62 43 42 114 46 andesite","fill 18 115 44 39 126 46 stone",
                "fill 22 127 45 34 132 46 calcite",
                "fill -23 61 14 -6 65 28 moss_block","fill 5 61 10 22 65 25 moss_block"}) {
            server.runCommand(cmd);
        }
        for (int[] base : new int[][]{{8,13},{-9,16},{-13,22},{10,21},{16,17}}) {
            int x=base[0], z=base[1], top=76+Math.abs(x)%6;
            server.runCommand("fill "+x+" 66 "+z+" "+x+" "+top+" "+z+" spruce_log");
            for(int j=0;j<9;j++) {
                int y=top+1-j, r=(j+1)/4+j%2;
                server.runCommand("fill "+(x-r)+" "+y+" "+(z-r)+" "+(x+r)+" "+y+" "+(z+r)
                        +" spruce_leaves[persistent=true] replace air");
            }
        }
        for(String biome : new String[]{"plains","old_growth_pine_taiga","jagged_peaks"}) {
            server.runCommand("fillbiome -8 52 -4 7 191 7 minecraft:"+biome);
            for(int y : new int[]{68,95,110,128,180}) {
                server.runCommand("tp @a 0.5 "+(y-1.5)+" 0.5 0 0");
                ctx.waitFor(mc -> mc.field_1687.method_23753(new net.minecraft.class_2338(0,y,0))
                        .method_40230().orElseThrow().method_29177().toString().equals("minecraft:"+biome),200);
                if(y==68) {
                    long start=System.nanoTime();
                    ctx.waitFor(mc -> System.nanoTime()-start>=6_000_000_000L,1200);
                }
                ctx.waitTicks(18);
                ctx.runOnClient(mc -> checkCamera(mc,new double[]{0.5,y-1.5,0.5,0,0}));
                fixedFrame(ctx,biome+y,1);
            }
        }
    }

    private static void climateStudy(ClientGameTestContext ctx, TestServerContext server) {
        // Face south over the seed-1 ocean. Keep all edits in the temporary
        // GameTest world. The three headlands overlap at different distances.
        String shore="tp @a 0.5 63.8 0.5 0 4";
        server.runCommand(shore);
        ctx.waitTicks(60);
        ready(ctx,0,0);
        fixedTarget(ctx);
        String[] inlet={
            "gamerule minecraft:advance_time false","gamerule minecraft:advance_weather false",
            "weather clear","time set 6000",
            "fill -10 57 -2 10 58 13 sandstone",
            "fill -9 59 -2 8 59 12 sand",
            "fill 1 60 -1 9 60 9 sandstone","fill 2 61 -1 8 61 6 sand",
            "fill -5 60 4 -2 60 9 gravel","fill -3 60 7 1 60 8 gravel",
            "fill -15 57 2 -6 64 15 andesite","fill -7 60 3 -4 63 8 stone",
            "fill -5 61 8 -3 62 10 tuff","fill -10 65 7 -7 66 12 stone",
            "fill -5 63 10 -4 65 11 spruce_log","setblock -4 66 10 lantern",
            "fill 6 58 7 15 63 18 tuff","fill 4 61 9 7 63 13 stone",
            "fill 7 64 9 14 65 17 andesite","fill 7 66 10 12 66 15 moss_block",
            "fill 9 67 12 9 75 12 spruce_log",
            "fill 7 69 10 11 70 14 spruce_leaves[persistent=true] replace air",
            "fill 8 71 11 10 74 13 spruce_leaves[persistent=true] replace air",
            "fill 9 75 12 9 76 12 spruce_leaves[persistent=true]",
            "fill 4 61 25 34 66 34 stone","fill 9 67 26 33 69 33 tuff",
            "fill 15 70 28 28 72 33 andesite","fill 17 73 29 24 74 32 stone",
            "fill -50 61 48 2 68 56 stone","fill -47 69 50 -3 72 55 tuff",
            "fill -46 73 51 -11 76 55 andesite","fill -32 77 52 -16 80 55 stone",
            "fill -24 81 53 -19 82 55 andesite",
            "fill -43 61 80 52 72 85 stone","fill -36 73 81 48 77 85 tuff",
            "fill -25 78 82 39 82 85 andesite","fill -19 83 83 34 86 85 stone",
            "fill -13 87 84 -4 89 85 stone","fill 3 87 83 27 90 85 andesite",
            "fill 9 91 84 22 93 85 stone","fill 12 94 84 17 95 85 calcite"
        };
        for(String cmd : inlet) server.runCommand(cmd);
        for(String shot : new String[]{"warm_ocean","cold_ocean","desert","swamp","jagged_peaks","coldRain"}) {
            boolean rain=shot.equals("coldRain");
            String biome=rain ? "cold_ocean" : shot;
            // Biome cells are four blocks across. The full volume stays below
            // the command limit and covers the camera and submerged shelves.
            server.runCommand("fillbiome -16 52 -8 15 75 31 minecraft:"+biome);
            ctx.waitFor(mc -> mc.field_1687.method_23753(new net.minecraft.class_2338(0,65,0))
                    .method_40230().orElseThrow().method_29177().toString().equals("minecraft:"+biome),200);
            System.out.println("NATIVE_CLIMATE "+biome);
            long start=System.nanoTime();
            if (rain) {
                server.runCommand("weather rain");
                server.runCommand("time set 11100");
            } else if (biome.equals("cold_ocean")) {
                fixedFrame(ctx,"coldTransition",4);
            }
            // Fabric can run ticks faster than the shader's real-time clock.
            ctx.waitTicks(rain ? 145 : 110);
            ctx.waitFor(mc -> System.nanoTime()-start>=5_500_000_000L,1200);
            ctx.runOnClient(mc -> checkCamera(mc,new double[]{0.5,63.8,0.5,0,4}));
            fixedFrame(ctx,shot,1);
            if (!rain && biome.endsWith("_ocean")) {
                server.runCommand("tp @a 0.5 63.8 0.5 0 48");
                fixedFrame(ctx,biome+"Shelf",20);
                server.runCommand(shore);
                ctx.waitTicks(12);
            }
        }
        timeView(ctx,"climate");
    }

    // One set of camera poses for the old archive, the new one and film bypass.
    // Sweep through a real weather transition without changing the shader clock.
    private static void weatherStudy(ClientGameTestContext ctx, TestServerContext server) {
        String west="tp @a 0.5 64.0 0.5 90 -9";
        String east="tp @a 0.5 66.0 0.5 -90 -13";
        server.runCommand(west);
        ctx.waitTicks(60);
        ready(ctx,0,0);
        fixedTarget(ctx);
        server.runCommand("gamerule minecraft:advance_time false");
        server.runCommand("gamerule minecraft:advance_weather false");
        server.runCommand("weather clear");
        server.runCommand("time set 8900");
        fixedFrame(ctx,"cumulus",105);
        timeView(ctx,"clouds");
        server.runCommand("time set 11000");
        fixedFrame(ctx,"rim",32);
        server.runCommand(east);
        server.runCommand("weather rain");
        fixedFrame(ctx,"firstRain",42);
        fixedFrame(ctx,"downpour",81);
        timeView(ctx,"rain");
        server.runCommand("weather clear");
        fixedFrame(ctx,"lastRain",47);
        server.runCommand(west);
        fixedFrame(ctx,"afterRain",24);
        server.runCommand("time set 12000");
        fixedFrame(ctx,"sunset",55);
        server.runCommand("time set 12800");
        fixedFrame(ctx,"afterglow",28);
        server.runCommand("time set 114000");
        server.runCommand("tp @a 0.5 64.5 0.5 32 -24");
        fixedFrame(ctx,"darkCoast",54);
        timeView(ctx,"night");
        server.runCommand("tp @a 0.5 64.5 0.5 -60 -62");
        fixedFrame(ctx,"starField",25);
        server.runCommand("time set 18000");
        fixedFrame(ctx,"moon",32);
        server.runCommand("tp @a 0.5 65.2 0.5 32 26");
        fixedFrame(ctx,"whitecaps",30);
        // Bright practical lights in a dark silhouette for optical spill.
        for (String command : new String[]{
            "fill -12 57 -6 -8 62 -1 andesite","fill -11 63 -4 -8 64 -1 stone",
            "fill -9 65 -3 -9 68 -3 dark_oak_log","setblock -9 69 -3 lantern",
            "fill -7 58 3 -7 64 3 spruce_log","setblock -7 65 3 lantern",
            "fill -14 58 5 -14 65 5 spruce_log","setblock -14 66 5 lantern",
            "fill -28 58 7 -28 66 7 spruce_log","setblock -28 67 7 lantern"})
            server.runCommand(command);
        server.runCommand(west);
        fixedFrame(ctx,"lanterns",55);
        server.runCommand("time set 11500");
        fixedFrame(ctx,"backlight",35);
    }

    private static void oceanStudy(ClientGameTestContext ctx, TestServerContext server) {
        String face="tp @a 0.5 65.2 0.5 32 27";
        String top="tp @a 0.5 70.5 0.5 32 82";
        String low="tp @a 0.5 62.2 0.5 32 6";
        server.runCommand(face);
        ctx.waitTicks(60);
        ready(ctx,0,0);
        server.runCommand("weather clear");
        fixedTarget(ctx);
        server.runCommand("time set 4400");
        oceanFrame(ctx,"ocean",120);
        timeView(ctx,"ocean");
        server.runCommand(top);
        oceanFrame(ctx,"oceanTop",25);
        server.runCommand(low);
        oceanFrame(ctx,"oceanLow",25);
        server.runCommand("time set 11100");
        server.runCommand("tp @a 0.5 63.6 0.5 90 11");
        oceanFrame(ctx,"oceanSunset",38);

        server.runCommand("weather rain");
        server.runCommand("time set 4400");
        server.runCommand(face);
        oceanFrame(ctx,"storm",120);
        oceanFrame(ctx,"stormNext",15);
        server.runCommand(low);
        oceanFrame(ctx,"stormLow",25);
        server.runCommand(top);
        oceanFrame(ctx,"stormTop",25);

        // Introduce blockers only after the open-water passes. Cross both
        // coordinate axes and include a submerged shelf alongside the rocks.
        server.runCommand("fill -4 58 1 -2 63 4 stone");
        server.runCommand("fill -4 64 2 -3 64 3 andesite");
        server.runCommand("fill -6 59 4 -4 61 6 sandstone");
        server.runCommand("fill 1 59 -2 2 62 0 stone");
        server.runCommand("fill 2 63 -1 2 63 0 andesite");
        server.runCommand("tp @a 0.5 68.5 -2.5 20 66");
        oceanFrame(ctx,"rocks",55);
        server.runCommand("weather clear");
        server.runCommand("time set 6000");
        server.runCommand("tp @a -0.5 58.6 -2.5 24 -40");
        oceanFrame(ctx,"oceanDive",115);

        // Match the original shallow-water and submerged controls.
        server.runCommand("tp @a 0.5 139 0.5 0 16");
        ctx.waitTicks(15);
        buildPond(server);
        ctx.waitTicks(125);
        server.runCommand("tp @a -6.5 137.5 1.0 15 34");
        oceanFrame(ctx,"shallows",25);
        server.runCommand("tp @a 2 134 10.5 0 0");
        oceanFrame(ctx,"dive",55);
    }

    private static void caveStudy(ClientGameTestContext ctx, TestServerContext server) {
        server.runCommand("tp @a 0.5 139 0.5 0 16");
        ctx.waitTicks(55);
        ready(ctx,0,0);
        server.runCommand("weather clear");
        server.runCommand("time set 6000");
        buildPond(server);
        server.runCommand("tp @a 0.5 114 1.5 0 15");
        // Let lava settle, then keep the target size fixed across all samples.
        ctx.runOnClient(mc -> {
            var win=mc.method_22683();
            win.method_35642(1600);
            win.method_35643(900);
            mc.method_1522().method_1234(1600,900);
        });
        ctx.waitTicks(235);
        for(String name : new String[]{"cave","caveB","caveC","caveD"}) {
            ctx.waitTicks(5);
            System.out.println("NATIVE_FRAME " + ctx.takeScreenshot(TestScreenshotOptions.of(name)
                    .withDestinationDir(Path.of("frames")).disableCounterPrefix()));
        }
        timeView(ctx,"cave");
    }

    // The land study uses one fixed framebuffer, including after a world change.
    // Verify the actual spectator after each command and record the client biome.
    private static void landFrame(ClientGameTestContext ctx, TestServerContext server, String name,
                                  int ticks, double x, double y, double z, double yaw, double pitch) {
        server.runCommand("execute as @a at @s run tp @s "+x+" "+y+" "+z+" "+yaw+" "+pitch);
        ctx.waitTicks(ticks);
        double[] pose={x,y,z,yaw,pitch};
        ctx.runOnClient(mc -> {
            checkCamera(mc,pose);
            var fb=mc.method_1522();
            if(fb.field_1482!=1600 || fb.field_1481!=900) throw new AssertionError("Land target resized");
            var block=new net.minecraft.class_2338((int)Math.floor(x),(int)Math.floor(y+1.62),(int)Math.floor(z));
            var biome=mc.field_1687.method_23753(block).method_40230().orElseThrow().method_29177();
            System.out.println("NATIVE_LAND "+name+" "+biome+" "+Arrays.toString(pose));
        });
        if(Boolean.getBoolean("hn.netherStudy")) System.out.println("NATIVE_SAMPLE "+name+" "+System.nanoTime());
        fixedFrame(ctx,name,1);
    }

    private static void landEvents(ClientGameTestContext ctx, TestServerContext server) {
        server.runCommand("tp @a 0.5 88 0.5 90 -85");
        ctx.waitTicks(55);
        ready(ctx,0,0);
        fixedTarget(ctx);
        server.runCommand("gamerule minecraft:advance_time false");
        server.runCommand("gamerule minecraft:advance_weather false");
        server.runCommand("weather clear");
        // Day 4. The 25 degree inclination falls along the wide axis.
        String[] phases={"sunlit","ingress","totality","egress"};
        int[] ticks={101090,101708,102000,102292};
        for(int k=0;k<ticks.length;k++) {
            server.runCommand("time set "+ticks[k]);
            landFrame(ctx,server,phases[k],k==0 ? 70 : 26,0.5,88,0.5,90,-85);
        }
        for(String cmd:new String[]{
             "time set 6000","fillbiome -8 60 -8 8 74 12 minecraft:desert",
             "fill -32 64 -7 32 64 103 sandstone","fill -32 65 -7 32 65 103 sand",
             "fill -30 66 77 -7 74 88 sandstone",
             "fill -26 75 80 -13 79 85 red_sandstone","fill 9 66 84 27 80 96 sandstone",
             "fill -6 66 72 -2 78 77 chiseled_sandstone",
             "fill 3 66 19 4 70 20 sandstone","fill -7 66 12 -6 68 13 cut_sandstone"
        }) server.runCommand(cmd);
        landFrame(ctx,server,"dunes",155,0.5,66.1,0.5,0,3);

        for(String cmd:new String[]{
             "time set 22880","fillbiome -8 184 -8 12 210 12 minecraft:jagged_peaks",
             "fill -16 188 -12 16 191 19 stone","fill -8 192 4 -3 202 8 stone",
             "fill -8 203 4 -3 203 8 snow_block","fill 3 192 6 5 195 9 andesite",
             "fill 1 192 3 2 192 4 tuff","fill 1 193 4 2 193 4 snow",
             "fill -2 192 3 -1 192 3 spruce_log[axis=x]"
        }) server.runCommand(cmd);
        landFrame(ctx,server,"dawnFrost",103,0.3,192.08,0.4,0,23);

        // Keep the inventory and game mode changes inside the disposable world.
        for(String cmd:new String[]{
             "fill -8 13 -5 8 25 13 deepslate","fill -7 15 -4 7 23 12 air",
             "fill -4 15 3 -2 19 4 andesite","fill 2 15 4 4 19 4 stone_bricks",
             "fill -1 15 6 1 16 7 stone","fill 0 15 3 0 17 3 polished_basalt",
             "fill -2 15 0 -2 15 2 amethyst_block","fill 1 15 1 1 15 3 sculk",
             "tp @a 0.5 15 0.0 0 9","gamemode creative @a","clear @a"
        }) server.runCommand(cmd);
        landFrame(ctx,server,"emptyHand",68,0.5,15,0.0,0,9);
        server.runCommand("item replace entity @a weapon.mainhand with minecraft:torch");
        landFrame(ctx,server,"firelight",28,0.5,15,0.0,0,9);
        server.runCommand("item replace entity @a weapon.mainhand with minecraft:air");
        server.runCommand("item replace entity @a weapon.offhand with minecraft:soul_torch");
        landFrame(ctx,server,"soulLight",28,0.5,15,0.0,0,9);
        server.runCommand("item replace entity @a weapon.mainhand with minecraft:torch");
        landFrame(ctx,server,"bothHands",28,0.5,15,0.0,0,9);
        timeView(ctx,"bothHands");
    }

    private static void caldera(ClientGameTestContext ctx, TestServerContext server) {
        String nether="execute in minecraft:the_nether run ";
        server.runCommand(nether+"tp @a 0.5 50.0 0.5 0 4");
        ctx.waitTicks(90);
        ready(ctx,0,0);
        fixedTarget(ctx);
        for(String cmd:new String[]{
            "fill -16 43 -5 16 61 34 blackstone hollow",
            "fill -15 44 -4 15 44 33 lava","fill -8 45 -4 10 46 2 basalt",
            "fill -5 45 3 5 45 4 magma_block","fill -4 46 3 2 46 3 blackstone",
            "fill -2 45 14 2 46 17 blackstone","fill -1 47 15 1 47 16 magma_block",
            "fill 8 45 24 14 60 29 netherrack","fill 8 46 23 10 60 23 lava",
            "fill -8 45 8 -5 47 10 netherrack","setblock -5 48 9 fire",
            "fillbiome -16 44 -4 15 59 31 minecraft:basalt_deltas"
        }) server.runCommand(nether+cmd);
        for(int[] spire:new int[][]{{6,6,51},{7,8,55},{9,9,56},{8,12,50},{-9,12,59},{-7,16,52},
                                    {-5,18,55},{-3,21,50},{2,26,57},{4,28,53},{-10,30,60}}) {
            int x=spire[0],z=spire[1];
            server.runCommand(nether+"fill "+x+" 45 "+z+" "+(x+1)+" "+spire[2]+" "+(z+1)+" basalt");
        }
        landFrame(ctx,server,"caldera",105,0.5,47.2,1.5,0,7);
        timeView(ctx,"caldera");
        landFrame(ctx,server,"crust",32,1.3,45.25,6.0,-5,19);
    }

    private static void netherStudy(ClientGameTestContext ctx, TestServerContext server) {
        server.runCommand("gamerule minecraft:advance_time false");
        server.runCommand("gamerule minecraft:advance_weather false");
        server.runCommand("weather clear");
        server.runCommand("time set 9300");
        ctx.waitTicks(30);
        caldera(ctx,server);
        // Revisit the same eye position. Screenshot encoding affects the elapsed
        // time, so keep a timestamp for every sample and avoid assuming 20 FPS.
        for(int i=1;i<=7;i++) landFrame(ctx,server,"crust"+i,4,1.3,45.25,6.0,-5,19);

        String nether="execute in minecraft:the_nether run ";
        // The rim is stepped so the same material receives light from the
        // side and below. The waterfall spills over a ledge into the basin.
        for(String cmd:new String[]{
            "fill -17 43 -6 17 63 34 blackstone hollow",
            "fill -16 44 -5 16 44 33 lava",
            "fill -16 45 -5 12 45 1 basalt","fill -16 46 -5 -5 46 3 blackstone",
            "fill -16 45 -5 -10 48 9 basalt","fill -13 46 9 -8 46 11 blackstone",
            "fill -12 47 8 -11 50 9 basalt","setblock -11 51 8 soul_fire",
            "fill 6 45 4 16 46 9 basalt","fill 8 47 6 16 48 8 blackstone",
            "fill 10 49 7 14 53 10 basalt","fill 7 47 8 9 47 10 magma_block",
            "fill -16 45 24 -8 62 33 netherrack","fill -13 45 19 -9 53 24 basalt",
            "fill -10 54 24 -8 55 27 glowstone","fill -11 45 23 -10 60 23 lava",
            "fill 2 45 24 16 62 33 netherrack","fill 4 45 20 8 48 24 blackstone",
            "fill 3 49 23 5 62 23 lava","fill 9 45 23 9 59 23 lava",
            "fill 2 45 19 7 48 19 lava",
            "fill -6 45 30 0 49 33 blackstone","fill -3 50 30 -2 51 31 shroomlight",
            "fillbiome -16 44 -4 15 59 31 minecraft:basalt_deltas"
        }) server.runCommand(nether+cmd);
        for(int[] spire:new int[][]{{-15,14,60},{-13,17,56},{-8,20,48},{-6,24,52},
                                    {-4,29,56},{-2,31,61},{1,27,53},{12,18,61},{14,16,58},
                                    {10,19,53},{8,21,50},{15,9,59},{-7,12,46},{-6,13,45}}) {
            int x=spire[0],z=spire[1];
            server.runCommand(nether+"fill "+x+" 45 "+z+" "+(x+1)+" "+spire[2]+" "+(z+1)+" basalt");
        }
        landFrame(ctx,server,"lake",75,-5.5,47.1,1.8,-16,6);
        timeView(ctx,"lake");
        landFrame(ctx,server,"falls",24,0.1,45.8,14.4,-31,-20);

        // Identical walled chamber with and without its two point sources.
        for(String cmd:new String[]{
            "fill -10 42 -32 10 54 -10 blackstone hollow",
            "fill -9 43 -31 9 43 -11 polished_basalt",
            "fill -9 44 -16 9 44 -11 polished_blackstone_bricks",
            "fill -8 45 -15 8 45 -11 polished_blackstone_bricks",
            "fill -7 46 -14 7 46 -11 polished_blackstone_bricks",
            "fill -6 47 -13 6 47 -11 chiseled_polished_blackstone",
            "fill 0 44 -19 0 53 -18 basalt",
            "fill -5 44 -21 -4 45 -20 basalt","fill 4 44 -21 5 45 -20 basalt",
            "setblock -4 46 -21 lantern","setblock 4 46 -21 soul_lantern"
        }) server.runCommand(nether+cmd);
        landFrame(ctx,server,"litVault",45,0.5,44.2,-26.3,0,1);
        server.runCommand(nether+"setblock -4 46 -21 air");
        server.runCommand(nether+"setblock 4 46 -21 air");
        landFrame(ctx,server,"darkVault",38,0.5,44.2,-26.3,0,1);
    }

    private static void landStudy(ClientGameTestContext ctx, TestServerContext server) {
        server.runCommand("tp @a 0.5 68.5 0.5 90 8");
        ctx.waitTicks(60);
        ready(ctx,0,0);
        fixedTarget(ctx);
        // Sample the open ocean before constructing the land fixtures.
        boolean quality=Boolean.getBoolean("hn.qualityStudy");
        if (quality) {
            server.runCommand("gamerule minecraft:advance_time false");
            server.runCommand("gamerule minecraft:advance_weather false");
            server.runCommand("weather clear");
            server.runCommand("time set 4400");
            landFrame(ctx,server,"ocean",100,0.5,65.2,0.5,32,27);
            timeView(ctx,"ocean");
        }
        // Two banks on the seed-1 ocean. Keep the west clear of the cliff so
        // angled afternoon light can reach its stone ledges and log retaining wall.
        for(String cmd : new String[]{
            "gamerule minecraft:advance_time false","gamerule minecraft:advance_weather false",
            "weather clear","time set 9150",
            "fill -24 59 -6 22 63 20 dirt","fill -24 64 -6 22 64 20 grass_block",
            "fill -18 63 -6 2 64 -4 gravel","fill -20 63 -6 -9 64 0 moss_block",
            "fill 2 63 -6 16 64 4 sand","fill 4 64 3 9 64 5 gravel",
            "fill 12 65 -5 22 70 6 stone","fill 10 65 -3 13 66 2 andesite",
            "fill 9 65 2 12 67 5 stone","fill 11 68 3 13 69 5 tuff",
            "fill 11 67 -2 14 67 1 snow_block","fill 9 68 3 10 68 5 snow_block",
            "fill 12 71 -5 21 71 6 snow_block","fill 11 65 -5 12 68 -3 tuff",
            "fill 9 65 -4 9 69 -4 spruce_log","fill 9 65 -2 9 67 -2 stripped_spruce_log",
            "fill 9 65 -3 9 66 -3 spruce_planks","fill 8 65 -4 8 65 -2 spruce_log[axis=z]",
            "setblock 8 66 -2 lantern","setblock 10 67 1 snow[layers=3]",
            "fillbiome -24 60 0 -1 79 19 minecraft:old_growth_pine_taiga",
            "fillbiome 0 60 -8 19 79 19 minecraft:meadow"
        }) server.runCommand(cmd);
        landFrame(ctx,server,"quarry",80,5.7,65.4,0.6,-96,13);
        landFrame(ctx,server,"ledge",25,7.1,66.7,-1.3,-54,24);

        // Leave a window between overlapping crowns towards the setting sun.
        for(int[] tree:new int[][]{{6,15,7},{0,6,7},{-2,16,9},{-6,12,8},{-8,5,9},
                                   {-12,16,8},{-14,8,7},{-17,3,8},{-20,14,10},{-21,7,9}}) {
            int x=tree[0],z=tree[1],top=64+tree[2];
            String wood=x<-4 ? "spruce" : x==0 ? "birch" : "oak";
            server.runCommand("fill "+x+" 65 "+z+" "+x+" "+top+" "+z+" "+wood+"_log");
            for(int i=0;i<4;i++) {
                int r=i==0 ? 1 : i==2 ? 3 : 2, h=top+1-i;
                server.runCommand("fill "+(x-r)+" "+h+" "+(z-r)+" "+(x+r)+" "+h+" "+(z+r)
                    +" "+wood+"_leaves[persistent=true] replace air");
            }
        }
        var random=new java.util.Random(43);
        String[] plants={"poppy","oxeye_daisy","cornflower","dandelion","short_grass","short_grass"};
        for(int i=0;i<100;i++) {
            int x=random.nextInt(26)-16,z=random.nextInt(13)+5;
            String plant=x<0 ? (i%3==0 ? "short_grass" : "fern") : plants[i%plants.length];
            server.runCommand("setblock "+x+" 65 "+z+" "+plant+" keep");
        }
        for(String cmd:new String[]{
            "fill -8 65 13 -4 65 14 moss_block","fill -10 65 6 -7 65 7 mossy_cobblestone",
            "fill -16 65 11 -13 65 12 oak_leaves[persistent=true]",
            "fill -11 65 14 -11 65 17 spruce_log[axis=z]",
            "setblock -5 66 13 fern","setblock -7 66 14 fern","setblock -9 65 10 fern",
            "setblock 5 65 9 poppy","setblock 4 65 11 cornflower","setblock 5 65 12 oxeye_daisy",
            "setblock 2 65 10 short_grass","setblock 1 65 8 dandelion","setblock 1 65 12 fern"
        }) server.runCommand(cmd);
        landFrame(ctx,server,"wildflowers",55,8.3,64.8,10.4,87,11);
        timeView(ctx,"wildflowers");
        server.runCommand("time set 10600");
        landFrame(ctx,server,"woodland",50,-3.1,64.65,9.5,92,-4);
        if (quality) return;
        server.runCommand("time set 12800");
        landFrame(ctx,server,"glade",45,-3.1,64.65,9.5,92,-4);
        server.runCommand("time set 9600");
        server.runCommand("weather rain");
        landFrame(ctx,server,"shower",125,8.3,64.8,10.4,87,11);

        // Level ground makes cracks and isolated grid outlines easy to see.
        // The paired trunks have identical lighting but only one has bark.
        for(String cmd:new String[]{
            "weather clear","time set 8150","fill 24 62 -10 42 63 10 dirt",
            "fill 24 64 -10 42 64 10 grass_block","fill 24 64 1 32 64 10 sand",
            "fill 33 64 1 42 64 10 stone","fill 32 64 2 33 64 3 grass_block",
            "fill 32 65 -2 32 70 -2 oak_log","fill 35 65 -2 35 70 -2 stripped_oak_log",
            "fill 30 70 -4 34 71 0 oak_leaves[persistent=true]",
            "setblock 31 65 0 short_grass","setblock 33 65 -1 poppy",
            "setblock 34 65 0 oxeye_daisy","setblock 30 65 0 dandelion",
            "fill 27 65 -5 40 68 -5 stone_bricks"
        }) server.runCommand(cmd);
        landFrame(ctx,server,"verge",100,32.75,65.55,3.7,176,39);
        landFrame(ctx,server,"roots",30,33.65,64.7,1.15,176,12);
        landFrame(ctx,server,"raking",30,29.8,63.96,1.62,-87,6);

        // Compare the same lighting across an ore vein, masonry, cloth,
        // a horizontal log, fired clay and polished dielectric surfaces.
        String[] panel={"polished_andesite","gold_ore","deepslate_diamond_ore","cut_sandstone",
                        "orange_terracotta","spruce_log[axis=x]","red_wool","smooth_quartz",
                        "gravel","moss_block","raw_copper_block","light_blue_concrete"};
        for (int i=0;i<panel.length;i++) {
            int x=30+i%4, y=67-i/4;
            server.runCommand("setblock "+x+" "+y+" 6 "+panel[i]);
        }
        landFrame(ctx,server,"samples",50,31.65,64.99,9.55,-180,2);
        landFrame(ctx,server,"collar",30,31.47,63.78,0.08,-149,5);
        server.runCommand("fill 34 64 3 42 64 9 grass_block");
        String[] flowers={"poppy","oxeye_daisy","cornflower","dandelion","allium",
                          "red_tulip","orange_tulip","pink_tulip","white_tulip","azure_bluet"};
        for(int i=0;i<flowers.length;i++)
            server.runCommand("setblock "+(35+i%5)+" 65 "+(7-i/5*2)+" "+flowers[i]);
        landFrame(ctx,server,"petals",36,37.3,64.53,9.55,179,15);
        landFrame(ctx,server,"tulips",28,37.35,65.52,6.93,179,47);
        String[] clusters={"blue_orchid","lily_of_the_valley","torchflower","wither_rose"};
        for(int i=0;i<clusters.length;i++)
            server.runCommand("setblock "+(36+i)+" 65 7 "+clusters[i]);
        landFrame(ctx,server,"clusters",32,37.96,64.56,9.53,179,14);
        String[] masonry={"stone_bricks","mossy_stone_bricks","cracked_stone_bricks","bricks","deepslate_bricks"};
        for(int i=0;i<masonry.length;i++)
            server.runCommand("fill "+(35+i)+" 65 6 "+(35+i)+" 68 6 "+masonry[i]);
        landFrame(ctx,server,"masonry",32,38.52,65.21,9.26,155,3);

        // A single wall makes the joints legible at both grazing and normal incidence.
        String[] courses={"cobblestone","mossy_cobblestone","cobbled_deepslate","oak_planks","spruce_planks"};
        for(int i=0;i<courses.length;i++)
            server.runCommand("fill "+(35+i)+" 65 6 "+(35+i)+" 68 6 "+courses[i]);
        landFrame(ctx,server,"courses",36,37.55,65.35,9.08,179,1);
        for(String cmd:new String[]{
            "fill 35 65 7 39 65 7 air",
            "fill 35 67 7 39 67 7 oak_log[axis=x]",
            "fill 35 67 8 35 67 11 birch_log[axis=z]",
            "setblock 36 65 7 fern","setblock 37 65 7 short_grass",
            "setblock 38 65 7 poppy","setblock 39 65 7 dandelion"})
            server.runCommand(cmd);
        landFrame(ctx,server,"underside",42,37.15,64.12,9.76,161,-25);

        // Side-lit gallery. Narrow stone piers separate three panes from one
        // another. The unbroken west wall below them provides a shadow control.
        for(String cmd:new String[]{
            "weather clear","time set 9300",
            "fill -6 65 -33 10 75 -17 stone_bricks hollow",
            "fill -5 65 -32 9 65 -18 smooth_quartz",
            "fill -6 67 -31 -6 72 -29 red_stained_glass",
            "fill -6 67 -27 -6 72 -25 yellow_stained_glass",
            "fill -6 67 -23 -6 72 -21 light_blue_stained_glass",
            "fill -5 73 -32 -5 73 -18 dark_oak_log[axis=z]",
            "fill -5 66 -28 -5 72 -28 polished_andesite",
            "fill -5 66 -24 -5 72 -24 polished_andesite"
        }) server.runCommand(cmd);
        landFrame(ctx,server,"glasshouse",120,6.2,68.8,-20.0,120,12);
        landFrame(ctx,server,"sunpatch",28,2.2,67.6,-30.7,42,31);

        // Sealed geode with a shallow pool. Remove the single torch without
        // changing the pose to expose leakage and residual mineral emission.
        for(String cmd:new String[]{
            "fill -11 17 -3 11 30 21 deepslate hollow","fill -10 18 -2 10 19 20 tuff",
            "fill -4 19 5 4 19 15 water","fill -2 19 4 3 19 4 water",
            "fill -10 20 8 -5 24 20 deepslate","fill -9 20 5 -6 21 7 andesite",
            "fill -6 20 9 -4 20 13 calcite","fill -5 21 10 -5 23 13 calcite",
            "fill -5 21 10 -4 22 12 amethyst_block","setblock -4 23 10 amethyst_cluster",
            "setblock -4 23 12 medium_amethyst_bud","setblock -4 21 9 amethyst_cluster[facing=north]",
            "fill 4 19 6 9 20 14 sculk","fill 6 21 8 9 22 13 sculk",
            "setblock 5 21 8 sculk_catalyst","setblock 6 23 10 sculk_sensor",
            "fill 3 20 15 6 27 17 deepslate","fill -5 26 16 7 29 20 deepslate",
            "fill -3 26 7 -1 29 9 dripstone_block","fill -1 20 16 2 21 20 gravel",
            "fill 2 20 4 3 20 5 stone","setblock 3 21 5 torch"
        }) server.runCommand(cmd);
        landFrame(ctx,server,"vault",65,0.5,20.8,0.3,0,7);
        timeView(ctx,"vault");
        server.runCommand("setblock 3 21 5 air");
        landFrame(ctx,server,"embers",45,0.5,20.8,0.3,0,7);

        caldera(ctx,server);

        // Face away from the central island. A low second island and chorus
        // stems break the outline of the sky without hiding the whole planet.
        String end="execute in minecraft:the_end run ";
        server.runCommand(end+"tp @a -168.5 82.0 0.5 104 -20");
        ctx.waitTicks(100);
        ready(ctx,-11,0);
        fixedTarget(ctx);
        for(String cmd:new String[]{
            "fill -174 77 -9 -159 79 8 end_stone","fill -177 77 -6 -174 78 4 end_stone",
            "fill -174 80 3 -171 81 6 end_stone","fill -174 82 4 -174 85 4 purpur_pillar",
            "setblock -174 86 4 end_rod","fill -176 79 -6 -174 80 -5 end_stone",
            "fill -175 81 -5 -175 86 -5 chorus_plant[down=true,up=true]",
            "setblock -175 87 -5 chorus_flower[age=5]",
            "fill -208 73 -20 -190 77 -4 end_stone","fill -205 70 -18 -194 72 -6 end_stone",
            "fill -202 68 -16 -198 69 -8 end_stone","fill -204 78 -16 -198 80 -6 end_stone",
            "fill -200 81 -10 -200 85 -10 purpur_pillar","setblock -200 86 -10 end_rod"
        }) server.runCommand(end+cmd);
        landFrame(ctx,server,"archipelago",70,-168.5,80.2,0.5,104,-17);
        landFrame(ctx,server,"eclipse",35,-168.5,80.2,0.5,-61.5,-26);
    }

    public void runTest(ClientGameTestContext ctx) {
        System.out.println("NATIVE starting isolated test");
        ctx.runOnClient(mc -> mc.field_1690.method_42503().method_41748(Integer.getInteger("hn.chunks",8)));
        try (TestSingleplayerContext world = ctx.worldBuilder().setUseConsistentSettings(false).adjustSettings(options -> options.method_48716("1")).create()) {
            TestServerContext server = world.getServer();
            ctx.runOnClient(mc -> mc.field_1690.field_1842 = true);
            server.runCommand("gamemode spectator @a");
            if (Boolean.getBoolean("hn.netherStudy")) {
                netherStudy(ctx,server);
            } else if (Boolean.getBoolean("hn.landEvents")) {
                landEvents(ctx,server);
            } else if (Boolean.getBoolean("hn.landStudy")) {
                landStudy(ctx,server);
            } else if (Boolean.getBoolean("hn.weatherStudy")) {
                weatherStudy(ctx,server);
            } else if (Boolean.getBoolean("hn.climateFlight")) {
                climateFlight(ctx,server);
            } else if (Boolean.getBoolean("hn.climateClimb")) {
                climateClimb(ctx,server);
            } else if (Boolean.getBoolean("hn.climateStudy")) {
                climateStudy(ctx,server);
            } else if (Boolean.getBoolean("hn.oceanStudy")) {
                oceanStudy(ctx,server);
            } else if (Boolean.getBoolean("hn.caveStudy")) {
                caveStudy(ctx,server);
            } else if (Boolean.getBoolean("hn.waterStudy")) {
                waterStudy(ctx,server);
            } else if (Boolean.getBoolean("hn.lightStudy")) {
                lightStudy(ctx,server);
            } else if (Boolean.getBoolean("hn.metalOnly")) {
                metal(ctx,server);
            } else {
            server.runCommand("time set 6000");
            server.runCommand("weather clear");
            server.runCommand("tp @a 166.5 82 157.5 125 14");
            ctx.waitTicks(60);
            ready(ctx,10,9);
            capture(ctx,"meadow",90);
            timeView(ctx,"meadow");
            server.runCommand("time set 11900");
            server.runCommand("tp @a 166.5 80 157.5 90 7");
            capture(ctx,"evening",30);
            server.runCommand("time set 6000");
            ctx.runOnClient(mc -> mc.field_1690.method_42503().method_41748(8));
            server.runCommand("tp @a 0.5 100 0.5 0 20");
            ctx.waitTicks(45);
            ready(ctx,0,0);
            capture(ctx,"start",50);
            server.runCommand("tp @a 0.5 78 0.5 -90 15");
            capture(ctx,"landscape",35);
            server.runCommand("tp @a 0.5 139 0.5 0 16");
            ctx.waitTicks(15);
            buildPond(server);
            capture(ctx,"pool",125);
            timeView(ctx,"pool");
            server.runCommand("time set 18000");
            server.runCommand("tp @a 6.5 136.8 12.5 0 14");
            capture(ctx,"nightSurf",45);
            server.runCommand("time set 6000");
            server.runCommand("tp @a -6.5 137.5 1.0 15 34");
            capture(ctx,"shallows",25);
            server.runCommand("tp @a 6.5 137 11.5 0 0");
            capture(ctx,"falls",35);
            server.runCommand("tp @a 2 134 10.5 0 0");
            capture(ctx,"dive",55);
            server.runCommand("tp @a 6.5 134 9.5 45 30");
            capture(ctx,"floor",30);
            server.runCommand("tp @a 0.5 114 1.5 0 15");
            capture(ctx,"cave",65);
            timeView(ctx,"cave");
            pier(ctx,server);
            if (Boolean.getBoolean("hn.motion")) motion(ctx,server);
            ice(ctx,server);
            channel(ctx,server);
            sunlight(ctx,server);
            lamplight(ctx,server);
            outlook(ctx,server);
            metal(ctx,server);
            server.runCommand("execute in minecraft:the_nether run tp @a 0 75 0 90 25");
            ctx.waitTicks(120);
            capture(ctx,"nether",30);
            server.runCommand("execute in minecraft:the_end run tp @a 0 115 0 104 -27");
            ctx.waitTicks(120);
            capture(ctx,"end",40);
            server.runCommand("execute in minecraft:the_end run tp @a 0 115 0 -61.5 -31");
            capture(ctx,"lens",35);
            }
        }
        System.out.println("NATIVE complete");
    }
}
