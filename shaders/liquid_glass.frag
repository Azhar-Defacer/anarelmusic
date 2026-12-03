#version 460 core
#include <flutter/runtime_effect.glsl>

// Ported from KernelSU-main (Kyant0/AndroidLiquidGlass Lens.kt — Apache 2.0)
// SDF Rounded-Rect Refraction with Depth Effect & 7-Band Chromatic Dispersion

uniform vec2 uSize;
uniform vec4 uCornerRadii;
uniform float uRefractionHeight;
uniform float uRefractionAmount;
uniform float uDepthEffect;
uniform float uChromaticAberration;
uniform sampler2D uTexture;

out vec4 fragColor;

float radiusAt(vec2 coord, vec4 radii) {
    if (coord.x >= 0.0) {
        if (coord.y <= 0.0) return radii.y;
        else return radii.z;
    } else {
        if (coord.y <= 0.0) return radii.x;
        else return radii.w;
    }
}

float sdRoundedRect(vec2 coord, vec2 halfSize, float radius) {
    vec2 cornerCoord = abs(coord) - (halfSize - vec2(radius));
    float outside = length(max(cornerCoord, 0.0)) - radius;
    float inside = min(max(cornerCoord.x, cornerCoord.y), 0.0);
    return outside + inside;
}

vec2 gradSdRoundedRect(vec2 coord, vec2 halfSize, float radius) {
    vec2 cornerCoord = abs(coord) - (halfSize - vec2(radius));
    if (cornerCoord.x >= 0.0 || cornerCoord.y >= 0.0) {
        vec2 m = max(cornerCoord, 0.0);
        float len = length(m);
        return len > 0.0001 ? sign(coord) * (m / len) : vec2(0.0);
    } else {
        float gradX = step(cornerCoord.y, cornerCoord.x);
        return sign(coord) * vec2(gradX, 1.0 - gradX);
    }
}

float circleMap(float x) {
    float cx = clamp(x, 0.0, 1.0);
    return 1.0 - sqrt(max(0.0, 1.0 - cx * cx));
}

vec4 sampleSafe(vec2 px) {
    vec2 uv = clamp(px / max(uSize, vec2(1.0)), vec2(0.001), vec2(0.999));
    return texture(uTexture, uv);
}

void main() {
    vec2 coord = FlutterFragCoord().xy;
    vec2 halfSize = uSize * 0.5;
    vec2 centeredCoord = coord - halfSize;
    float radius = min(radiusAt(centeredCoord, uCornerRadii), min(halfSize.x, halfSize.y));

    float sd = sdRoundedRect(centeredCoord, halfSize, radius);
    if (uRefractionHeight <= 0.01 || -sd >= uRefractionHeight) {
        fragColor = sampleSafe(coord);
        return;
    }
    sd = min(sd, 0.0);

    float d = circleMap(1.0 - (-sd / uRefractionHeight)) * (-uRefractionAmount);
    float gradRadius = min(radius * 1.5, min(halfSize.x, halfSize.y));
    vec2 centerDir = length(centeredCoord) > 0.0001 ? normalize(centeredCoord) : vec2(0.0);
    vec2 rawGrad = gradSdRoundedRect(centeredCoord, halfSize, gradRadius) + uDepthEffect * centerDir;
    vec2 grad = length(rawGrad) > 0.0001 ? normalize(rawGrad) : vec2(0.0);

    vec2 refractedCoord = coord + d * grad;

    if (uChromaticAberration <= 0.001) {
        fragColor = sampleSafe(refractedCoord);
        return;
    }

    float denom = max(halfSize.x * halfSize.y, 1.0);
    float dispersionIntensity = uChromaticAberration * ((centeredCoord.x * centeredCoord.y) / denom);
    vec2 dispersedCoord = d * grad * dispersionIntensity;

    vec4 color = vec4(0.0);

    vec4 red = sampleSafe(refractedCoord + dispersedCoord);
    color.r += red.r / 3.5;
    color.a += red.a / 7.0;

    vec4 orange = sampleSafe(refractedCoord + dispersedCoord * (2.0 / 3.0));
    color.r += orange.r / 3.5;
    color.g += orange.g / 7.0;
    color.a += orange.a / 7.0;

    vec4 yellow = sampleSafe(refractedCoord + dispersedCoord * (1.0 / 3.0));
    color.r += yellow.r / 3.5;
    color.g += yellow.g / 3.5;
    color.a += yellow.a / 7.0;

    vec4 green = sampleSafe(refractedCoord);
    color.g += green.g / 3.5;
    color.a += green.a / 7.0;

    vec4 cyan = sampleSafe(refractedCoord - dispersedCoord * (1.0 / 3.0));
    color.g += cyan.g / 3.5;
    color.b += cyan.b / 3.0;
    color.a += cyan.a / 7.0;

    vec4 blue = sampleSafe(refractedCoord - dispersedCoord * (2.0 / 3.0));
    color.b += blue.b / 3.0;
    color.a += blue.a / 7.0;

    vec4 purple = sampleSafe(refractedCoord - dispersedCoord);
    color.r += purple.r / 7.0;
    color.b += purple.b / 3.0;
    color.a += purple.a / 7.0;

    fragColor = color;
}
