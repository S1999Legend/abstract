#define PI 3.14159265359
#define TAU 6.28318530718
#define saturate(x) clamp(x, 0.0, 1.0)

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(443.897, 441.423, 437.195));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(443.897, 441.423, 437.195));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

vec3 hash33(vec3 p) {
    p = fract(p * vec3(443.897, 441.423, 437.195));
    p += dot(p, p.yzx + 19.19);
    return fract((p.xxx + p.yyy) * p.zzz);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
}

float fbm(vec2 p) {
    float f = 0.0;
    f += 0.5000 * noise(p); p *= 2.02;
    f += 0.2500 * noise(p); p *= 2.03;
    f += 0.1250 * noise(p); p *= 2.01;
    f += 0.0625 * noise(p);
    return f / 0.9375;
}

vec2 warp(vec2 p, float t) {
    vec2 q = p;
    float t1 = t * 0.2;
    float t2 = t * 0.31;
    q += vec2(fbm(q + t1), fbm(q + vec2(1.0, -1.0) + t1)) * 0.5;
    q += vec2(fbm(q * 2.0 + t2), fbm(q * 2.0 + vec2(1.0, -1.0) + t2)) * 0.25;
    return q;
}

float mandelbox(vec3 p) {
    float scale = 2.0;
    float r = 1.0;
    float dr = 1.0;
    vec3 c = p;
    
    for (int i = 0; i < 10; i++) {
        p = clamp(p, -1.0, 1.0) * 2.0 - p;
        float dp = dot(p, p);
        if (dp < r) {
            p *= r / dp;
            dr *= r / dp;
        } else if (dp < 0.25) {
            p *= 4.0;
            dr *= 4.0;
        }
        p = p * scale + c;
        dr = dr * abs(scale) + 1.0;
    }
    return length(p) / dr;
}

float map(vec3 p, float t) {
    vec3 offset = vec3(sin(t * 0.2) * 2.0, cos(t * 0.15) * 2.0, sin(t * 0.1) * 2.0);
    float d1 = mandelbox(p * 0.8 + offset * 0.5) * 0.8;
    float d2 = mandelbox(p * 1.2 + offset * 0.7 + vec3(1.0)) * 1.2;
    float d3 = mandelbox(p * 1.6 + offset * 0.9 + vec3(-1.0, 1.0, -1.0)) * 1.6;
    float blend = sin(t * 0.1) * 0.5 + 0.5;
    float d = mix(d1, d2, blend);
    d = mix(d, d3, blend * 0.5);
    d = min(d, p.y + 2.0);
    return d;
}

vec3 calcNormal(vec3 p, float t) {
    float e = 0.001;
    vec2 h = vec2(e, 0);
    return normalize(vec3(
        map(p + h.xyy, t) - map(p - h.xyy, t),
        map(p + h.yxy, t) - map(p - h.yxy, t),
        map(p + h.yyx, t) - map(p - h.yyx, t)
    ));
}

vec3 lighting(vec3 p, vec3 n, vec3 rd, float t) {
    vec3 color = vec3(0.0);
    vec3 lightPos = vec3(sin(t * 0.3) * 5.0, 3.0 + cos(t * 0.25) * 2.0, cos(t * 0.35) * 5.0);
    vec3 lightDir = normalize(lightPos - p);
    float diff = max(dot(n, lightDir), 0.0);
    vec3 reflectDir = reflect(-lightDir, n);
    float spec = pow(max(dot(rd, reflectDir), 0.0), 32.0);
    float hue = fract(t * 0.05 + p.x * 0.1);
    vec3 baseColor = 0.5 + 0.5 * cos(TAU * (vec3(hue, hue + 0.3, hue + 0.6) + vec3(0, 0.33, 0.67)));
    float glow = 1.0 / (1.0 + length(p) * 0.2);
    baseColor += vec3(0.2, 0.1, 0.3) * glow;
    color += baseColor * (diff * 0.8 + 0.2) + spec * vec3(1.0, 0.9, 1.2) * 0.5;
    
    for (int i = 0; i < 3; i++) {
        float angle = TAU * float(i) / 3.0 + t * 0.2;
        vec3 secLightPos = vec3(cos(angle) * 4.0, 1.0 + sin(t * 0.4 + float(i)) * 0.5, sin(angle) * 4.0);
        vec3 secLightDir = normalize(secLightPos - p);
        float secDiff = max(dot(n, secLightDir), 0.0);
        vec3 secColor = vec3(0.3, 0.2, 0.4) * (0.5 + 0.5 * sin(t * 0.7 + float(i)));
        color += secColor * secDiff * 0.3;
    }
    return color;
}

vec3 temporalFeedback(vec2 uv, float t) {
    vec2 feedbackUV = uv;
    feedbackUV += vec2(
        sin(t * 0.1 + uv.y * 3.0) * 0.02,
        cos(t * 0.15 + uv.x * 2.0) * 0.02
    );
    vec3 feedback = vec3(0.0);
    feedback.r = texture(iChannel0, feedbackUV + vec2(0.002, 0.0)).r;
    feedback.g = texture(iChannel0, feedbackUV).g;
    feedback.b = texture(iChannel0, feedbackUV - vec2(0.002, 0.0)).b;
    feedback *= 0.95;
    feedback += vec3(0.01, 0.005, 0.015) * sin(t * 0.5);
    return feedback;
}

vec3 raymarch(vec3 ro, vec3 rd, float t) {
    float dO = 0.0;
    vec3 p = ro;
    vec3 color = vec3(0.0);
    float glow = 0.0;
    
    for (int i = 0; i < 120; i++) {
        float dS = map(p, t);
        dO += dS;
        p = ro + rd * dO;
        
        if (dS < 0.001 || dO > 20.0) break;
        glow += exp(-dS * 50.0) * (1.0 - float(i) / 120.0);
    }
    
    if (dO < 20.0) {
        vec3 n = calcNormal(p, t);
        color = lighting(p, n, rd, t);
        color += vec3(0.3, 0.2, 0.4) * glow;
    }
    return color;
}

vec3 postProcess(vec3 color, vec2 uv, float t) {
    float vignette = 1.0 - dot(uv, uv) * 0.7;
    color *= vignette;
    vec2 offset = vec2(0.002, 0.0);
    vec3 ca = vec3(
        texture(iChannel0, uv + offset).r,
        texture(iChannel0, uv).g,
        texture(iChannel0, uv - offset).b
    );
    color = mix(color, ca, 0.3);
    float grain = hash12(uv * iResolution.xy + t) * 2.0 - 1.0;
    color += grain * 0.02;
    color = pow(color, vec3(0.85));
    color = mix(color, vec3(dot(color, vec3(0.3, 0.6, 0.1))), -0.2);
    return color;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;
    float t = iTime * 0.2;
    vec3 ro = vec3(0.0, 0.0, -5.0);
    ro.x += sin(t * 0.15) * 0.3;
    ro.y += cos(t * 0.1) * 0.2;
    ro.z += sin(t * 0.07) * 0.4;
    vec3 rd = normalize(vec3(uv, 1.5));
    vec2 warpedUV = warp(uv * 2.0, t) * 0.5;
    rd.xy += (warpedUV - uv) * 0.1;
    vec3 color = raymarch(ro, rd, t);
    vec2 starUV = uv * 5.0;
    float stars = 0.0;
    for (int i = 0; i < 5; i++) {
        vec2 p = floor(starUV);
        vec2 f = fract(starUV);
        float n = hash12(p);
        stars += 1.0 / (1.0 + length(f - 0.5) * 20.0) * n * 0.3;
        starUV *= 2.0;
    }
    color += vec3(0.8, 0.9, 1.0) * stars * 0.2;
    vec3 feedback = temporalFeedback(uv, t);
    color = mix(color, feedback, 0.4);
    color = postProcess(color, uv, t);
    fragColor = vec4(color, 1.0);
}
